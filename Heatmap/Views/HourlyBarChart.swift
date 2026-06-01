import SwiftUI

struct HourlyBarChart: View {
    let stats: [(hour: Int, minutes: Int)]

    private var peak: Int { max(stats.map(\.minutes).max() ?? 0, 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("By hour this week")
                .font(.system(size: 11))
                .foregroundStyle(Theme.labelTertiary)

            HStack(alignment: .bottom, spacing: 3) {
                ForEach(stats, id: \.hour) { e in
                    Bar(entry: e, peak: peak)
                }
            }
            .frame(height: 36)

            HStack(spacing: 0) {
                ForEach(stats, id: \.hour) { e in
                    Text(label(e.hour))
                        .font(.system(size: 9))
                        .foregroundStyle(Theme.labelTertiary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func label(_ h: Int) -> String {
        switch h {
        case 9: return "9a"; case 12: return "12p"
        case 15: return "3p"; case 18: return "6p"; case 21: return "9p"
        default: return ""
        }
    }
}

private struct Bar: View {
    let entry: (hour: Int, minutes: Int)
    let peak:  Int
    @State private var up = false

    private var frac: CGFloat { entry.minutes > 0 ? CGFloat(entry.minutes) / CGFloat(peak) : 0 }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            RoundedRectangle(cornerRadius: 2)
                .fill(frac > 0.7 ? Theme.accent : Theme.accent.opacity(max(0.2, frac * 0.8)))
                .frame(maxWidth: .infinity)
                .frame(height: up ? max(frac * 32, frac > 0 ? 3 : 1) : 1)
                .animation(.spring(response: 0.45, dampingFraction: 0.75)
                    .delay(Double(entry.hour - 9) * 0.02), value: up)
        }
        .help(entry.minutes > 0 ? "\(hourLabel(entry.hour)): \(entry.minutes)m" : "")
        .onAppear { up = true }
    }

    private func hourLabel(_ h: Int) -> String {
        h < 12 ? "\(h)am" : h == 12 ? "12pm" : "\(h-12)pm"
    }
}
