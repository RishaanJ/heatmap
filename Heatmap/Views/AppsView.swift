import SwiftUI
import AppKit

struct AppsView: View {
    let todayApps:    [AppUsage]
    let weekApps:     [AppUsage]
    let todayMinutes: Int
    let weekMinutes:  Int

    @State private var scope: Scope = .today

    enum Scope: String, CaseIterable { case today = "Today"; case week = "This Week" }

    private var apps:  [AppUsage] { scope == .today ? todayApps : weekApps }
    private var total: Int        { scope == .today ? todayMinutes : weekMinutes }

    var body: some View {
        VStack(spacing: 0) {
            // Header row
            HStack(alignment: .firstTextBaseline) {
                Text(total > 0 ? total.formattedAsTime : "–")
                    .font(.system(size: 28, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Theme.label)

                Text(scope == .today ? "today" : "this week")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.labelTertiary)
                    .padding(.leading, 2)

                Spacer()

                // Scope picker
                HStack(spacing: 0) {
                    ForEach(Scope.allCases, id: \.self) { s in
                        Button(s.rawValue) {
                            withAnimation(.easeInOut(duration: 0.12)) { scope = s }
                        }
                        .buttonStyle(ScopeStyle(selected: scope == s))
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 12)

            Divider().opacity(0.2)

            if apps.isEmpty {
                VStack(spacing: 8) {
                    Text("Nothing tracked yet")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.labelSecondary)
                    Text("Heatmap checks every 30 s while you work.")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.labelTertiary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 0) {
                        ForEach(apps) { app in
                            AppRow(app: app)
                            Divider().opacity(0.15).padding(.leading, 54)
                        }
                    }
                }
                .frame(maxHeight: 300)
            }
        }
    }
}

private struct AppRow: View {
    let app: AppUsage
    @State private var icon:    NSImage?
    @State private var hovered: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let icon {
                    Image(nsImage: icon).resizable().scaledToFit()
                } else {
                    RoundedRectangle(cornerRadius: 8).fill(Theme.bg2)
                }
            }
            .frame(width: 30, height: 30)

            Text(app.appName)
                .font(.system(size: 13))
                .foregroundStyle(Theme.label)
                .lineLimit(1)

            Spacer()

            let cat = AppCategory.from(bundleID: app.bundleID)
            if cat != .other {
                Text(cat.displayName)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Theme.categoryColor(cat.rawValue))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Theme.categoryColor(cat.rawValue).opacity(0.15))
                    .clipShape(Capsule())
            }

            Text(app.formattedTime)
                .font(.system(size: 13).monospacedDigit())
                .foregroundStyle(Theme.labelSecondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(hovered ? Theme.bg1 : Color.clear)
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .onAppear {
            guard icon == nil else { return }
            let bid = app.bundleID
            DispatchQueue.global(qos: .utility).async {
                let img = NSWorkspace.shared
                    .urlForApplication(withBundleIdentifier: bid)
                    .map { NSWorkspace.shared.icon(forFile: $0.path) }
                DispatchQueue.main.async { icon = img }
            }
        }
    }
}

private struct ScopeStyle: ButtonStyle {
    let selected: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: selected ? .medium : .regular))
            .foregroundStyle(selected ? Theme.label : Theme.labelTertiary)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(selected ? Theme.bg2 : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 5))
    }
}
