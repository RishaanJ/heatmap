import SwiftUI

private let dayKeyFormatter: DateFormatter = {
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = .current; return f
}()
private let shortMonthFormatter: DateFormatter = {
    let f = DateFormatter(); f.dateFormat = "MMM"; return f
}()
private let tooltipDateFormatter: DateFormatter = {
    let f = DateFormatter(); f.dateFormat = "EEE, MMM d, yyyy"; return f
}()

struct HeatmapView: View {
    let dayStats:     [DayStats]
    let hourlyStats:  [(hour: Int, minutes: Int)]
    let todayMinutes: Int
    let weekMinutes:  Int

    private var map: [String: DayStats] {
        Dictionary(uniqueKeysWithValues: dayStats.map { (dayKeyFormatter.string(from: $0.date), $0) })
    }

    private var columns: [[Date]] {
        let cal   = Calendar.current
        let today = cal.startOfDay(for: Date())
        let wd    = cal.component(.weekday, from: today)
        let sun   = cal.date(byAdding: .day,        value: -(wd - 1), to: today)!
        let first = cal.date(byAdding: .weekOfYear, value: -51,       to: sun)!
        return (0..<52).map { w in
            let ws = cal.date(byAdding: .weekOfYear, value: w, to: first)!
            return (0..<7).map { cal.date(byAdding: .day, value: $0, to: ws)! }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Stat strip
            HStack(spacing: 0) {
                StatChip(label: "Today",     value: todayMinutes > 0 ? todayMinutes.formattedAsTime : "–", highlight: todayMinutes > 0)
                Spacer()
                StatChip(label: "This week", value: weekMinutes > 0  ? weekMinutes.formattedAsTime  : "–", highlight: false)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 14)

            // Grid
            HStack(alignment: .top, spacing: 6) {
                // Day labels
                VStack(alignment: .trailing, spacing: 2) {
                    ForEach(0..<7, id: \.self) { r in
                        Text(["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][r])
                            .font(.system(size: 9))
                            .foregroundStyle(Theme.labelTertiary)
                            .frame(height: 11)
                    }
                }
                .padding(.top, 14) // align with grid rows (below month labels)

                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 4) {
                            // Month labels
                            HStack(spacing: 2) {
                                ForEach(0..<52, id: \.self) { col in
                                    let d   = columns[col][0]
                                    let dom = Calendar.current.component(.day, from: d)
                                    Color.clear
                                        .frame(width: 13, height: 12)
                                        .overlay(alignment: .leading) {
                                            Text(dom <= 7 ? shortMonth(d) : "")
                                                .font(.system(size: 9))
                                                .foregroundStyle(Theme.labelTertiary)
                                                .fixedSize()
                                        }
                                }
                            }
                            // Cells
                            HStack(alignment: .top, spacing: 2) {
                                ForEach(0..<52, id: \.self) { col in
                                    VStack(spacing: 2) {
                                        ForEach(0..<7, id: \.self) { row in
                                            let date  = columns[col][row]
                                            let stats = map[dayKey(date)]
                                            let level = date > Date() ? -1 : (stats?.intensityLevel ?? 0)
                                            HeatCell(date: date, level: level,
                                                     minutes: stats?.activeMinutes ?? 0)
                                        }
                                    }
                                    .id(col == 51 ? "end" : "")
                                }
                            }
                        }
                        .padding(.horizontal, 2)
                    }
                    .onAppear { proxy.scrollTo("end", anchor: .trailing) }
                }
            }
            .padding(.horizontal, 14)

            // Legend
            HStack(spacing: 5) {
                Text("Less")
                    .font(.system(size: 9))
                    .foregroundStyle(Theme.labelTertiary)
                ForEach(0..<5, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Theme.heatmap[i])
                        .frame(width: 11, height: 11)
                }
                Text("More")
                    .font(.system(size: 9))
                    .foregroundStyle(Theme.labelTertiary)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 14)

            Divider().opacity(0.2)

            HourlyBarChart(stats: hourlyStats)
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
        }
    }

    private func dayKey(_ d: Date) -> String { dayKeyFormatter.string(from: d) }
    private func shortMonth(_ d: Date) -> String { shortMonthFormatter.string(from: d) }
}

private struct StatChip: View {
    let label: String
    let value: String
    let highlight: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(Theme.labelTertiary)
            Text(value)
                .font(.system(size: 20, weight: .semibold).monospacedDigit())
                .foregroundStyle(highlight ? Theme.accent : Theme.label)
        }
    }
}

private struct HeatCell: View {
    let date:    Date
    let level:   Int
    let minutes: Int

    @State private var appeared    = false
    @State private var hovered     = false
    @State private var tooltipTask: DispatchWorkItem?

    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(level < 0 ? Color(white: 0.13) : Theme.heatmap[min(level, 4)])
            .frame(width: 11, height: 11)
            .scaleEffect(hovered ? 1.3 : (appeared ? 1 : 0.3))
            .opacity(appeared ? 1 : 0)
            .overlay(RoundedRectangle(cornerRadius: 2).stroke(hovered ? Theme.accent.opacity(0.6) : .clear, lineWidth: 1))
            .animation(.spring(response: 0.3, dampingFraction: 0.7).delay(Double(Calendar.current.component(.weekOfYear, from: date) % 52) * 0.003), value: appeared)
            .animation(.easeOut(duration: 0.08), value: hovered)
            .onHover { isHovered in
                hovered = isHovered
                tooltipTask?.cancel()
                tooltipTask = nil
                if isHovered {
                    let work = DispatchWorkItem { [date, level, minutes] in
                        let mouse = NSEvent.mouseLocation
                        TooltipPanel.shared.show(
                            text: dayLine(date),
                            subtext: level >= 0 ? activityLine(minutes) : nil,
                            accent: minutes > 0,
                            near: mouse
                        )
                    }
                    tooltipTask = work
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
                } else {
                    TooltipPanel.shared.hide()
                }
            }
            .onAppear { appeared = true }
            .onDisappear { TooltipPanel.shared.hide() }
    }

    private func dayLine(_ d: Date) -> String { tooltipDateFormatter.string(from: d) }

    private func activityLine(_ mins: Int) -> String {
        guard mins > 0 else { return "No activity" }
        return mins >= 60 ? "\(mins/60)h \(mins%60)m active" : "\(mins)m active"
    }
}
