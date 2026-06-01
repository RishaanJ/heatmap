import SwiftUI

@main
struct HeatmapApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra("Heatmap", systemImage: "square.grid.3x3.fill") {
            MenuBarView(tracker: ActivityTracker.shared)
        }
        .menuBarExtraStyle(.window)
    }
}
