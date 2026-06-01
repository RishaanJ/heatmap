import SwiftUI

struct MenuBarView: View {
    var tracker: ActivityTracker

    @State private var tab: Tab = .heatmap
    @State private var dayStats:           [DayStats] = []
    @State private var hourlyStats:        [(hour: Int, minutes: Int)] = []
    @State private var todayApps:          [AppUsage] = []
    @State private var weekApps:           [AppUsage] = []
    @State private var todayMinutes:       Int = 0
    @State private var weekMinutes:        Int = 0
    @State private var mostProductiveHour: Int? = nil
    @State private var bestDay:            (date: Date, minutes: Int)? = nil
    @State private var streak:             Int = 0
    @State private var trackedDays:        Int = 0
    @State private var avgDailyMinutes:    Int = 0
    @State private var todayTopApp:        AppUsage? = nil

    enum Tab: String, CaseIterable { case heatmap = "Heatmap"; case apps = "Apps"; case stats = "Stats" }

    var body: some View {
        VStack(spacing: 0) {
            // Tab bar
            HStack(spacing: 2) {
                ForEach(Tab.allCases, id: \.self) { t in
                    Button(t.rawValue) {
                        withAnimation(.easeInOut(duration: 0.15)) { tab = t }
                    }
                    .buttonStyle(TabStyle(selected: tab == t))
                }
                Spacer()
                if tracker.isTracking {
                    Circle().fill(Theme.accent).frame(width: 6, height: 6)
                }
                Button {
                    SettingsWindowController.open(tracker: tracker) {
                        Task { await reload() }
                    }
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.labelSecondary)
                        .frame(width: 28, height: 28)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .padding(.trailing, 6)
            }
            .padding(.horizontal, 10)
            .padding(.top, 10)
            .padding(.bottom, 6)

            Divider().opacity(0.25)

            switch tab {
            case .heatmap:
                HeatmapView(dayStats: dayStats, hourlyStats: hourlyStats,
                            todayMinutes: todayMinutes, weekMinutes: weekMinutes)
            case .apps:
                AppsView(todayApps: todayApps, weekApps: weekApps,
                         todayMinutes: todayMinutes, weekMinutes: weekMinutes)
            case .stats:
                StatsView(todayMinutes: todayMinutes, todayTopApp: todayTopApp,
                          mostProductiveHour: mostProductiveHour, weekMinutes: weekMinutes,
                          bestDayThisWeek: bestDay, streak: streak,
                          trackedDays: trackedDays, avgDailyMinutes: avgDailyMinutes,
                          tracker: tracker)
            }
        }
        .frame(width: 420)
        .background(Theme.bg0)
        .overlay(alignment: .topTrailing) {
            RadialGradient(
                colors: [Theme.accent.opacity(0.12), .clear],
                center: .topTrailing,
                startRadius: 0,
                endRadius: 160
            )
            .frame(width: 200, height: 160)
            .allowsHitTesting(false)
        }
        .task { await reload() }
    }

    private func reload() async {
        let db  = DatabaseManager.shared
        let cal = Calendar.current
        let now = Date()
        let ts  = cal.startOfDay(for: now)
        let te  = cal.date(byAdding: .day, value: 1, to: ts)!
        let ws  = cal.date(from: cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now))!

        async let d   = db.dayStats(forLastDays: 365)
        async let h   = db.hourlyStats(weekContaining: now)
        async let ta  = db.topApps(from: ts, to: te)
        async let wa  = db.topApps(from: ws, to: te)
        async let tm  = db.totalActiveMinutes(from: ts, to: te)
        async let wm  = db.totalActiveMinutes(from: ws, to: te)
        async let ph  = db.mostProductiveHour(on: now)
        async let bd  = db.bestDayThisWeek()
        async let st  = db.currentStreak()
        async let tr  = db.trackedDaysCount()
        async let avg = db.averageDailyActiveMinutes()

        let (days, hrly, tA, wA, tM, wM, peak, best, stk, trD, avgM) =
            await (d, h, ta, wa, tm, wm, ph, bd, st, tr, avg)

        dayStats = days; hourlyStats = hrly; todayApps = tA; weekApps = wA
        todayMinutes = tM; weekMinutes = wM; mostProductiveHour = peak
        bestDay = best; streak = stk; trackedDays = trD
        avgDailyMinutes = avgM; todayTopApp = tA.first
    }
}

private struct TabStyle: ButtonStyle {
    let selected: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: selected ? .semibold : .regular))
            .foregroundStyle(selected ? Theme.label : Theme.labelSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(selected ? Theme.bg1 : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
