import SwiftUI

struct StatsView: View {
    let todayMinutes:       Int
    let todayTopApp:        AppUsage?
    let mostProductiveHour: Int?
    let weekMinutes:        Int
    let bestDayThisWeek:    (date: Date, minutes: Int)?
    let streak:             Int
    let trackedDays:        Int
    let avgDailyMinutes:    Int
    let tracker:            ActivityTracker

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                section("Today") {
                    row("Active time",  todayMinutes > 0 ? todayMinutes.formattedAsTime : "–", todayMinutes > 0)
                    row("Peak hour",    mostProductiveHour.map(hourLabel) ?? "–")
                    row("Top app",      todayTopApp?.appName ?? "–")
                }

                section("This Week") {
                    row("Total active", weekMinutes > 0 ? weekMinutes.formattedAsTime : "–")
                    row("Best day",     bestDayThisWeek.map { weekday($0.date) } ?? "–")
                    row("Streak",       streak > 0 ? "\(streak) day\(streak == 1 ? "" : "s")" : "–", streak >= 3)
                }

                section("All Time") {
                    row("Days tracked",   "\(trackedDays)")
                    row("Daily average",  avgDailyMinutes > 0 ? avgDailyMinutes.formattedAsTime : "–")
                }
            }
            .padding(.vertical, 8)
        }
        .frame(maxHeight: 360)
    }

    // MARK: – Builders

    @ViewBuilder
    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.labelTertiary)
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 6)
            content()
            Divider().opacity(0.15).padding(.top, 4)
        }
    }

    @ViewBuilder
    private func row(_ label: String, _ value: String, _ accent: Bool = false) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 13))
                .foregroundStyle(Theme.labelSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .medium).monospacedDigit())
                .foregroundStyle(accent ? Theme.accent : Theme.label)
                .lineLimit(1)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    // MARK: – Helpers

    private func hourLabel(_ h: Int) -> String {
        h < 12 ? "\(h == 0 ? 12 : h) AM" : "\(h == 12 ? 12 : h - 12) PM"
    }

    private func weekday(_ d: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "EEEE"; return f.string(from: d)
    }
}
