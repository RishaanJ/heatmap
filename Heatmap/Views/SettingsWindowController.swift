import AppKit
import SwiftUI

class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private static var shared: SettingsWindowController?

    static func open(tracker: ActivityTracker, onDataDeleted: @escaping () -> Void) {
        if let existing = shared {
            existing.window?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let ctrl = SettingsWindowController(tracker: tracker, onDataDeleted: onDataDeleted)
        ctrl.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        shared = ctrl
    }

    init(tracker: ActivityTracker, onDataDeleted: @escaping () -> Void) {
        let view = SettingsRootView(tracker: tracker, onDataDeleted: onDataDeleted)
        let hosting = NSHostingController(rootView: view)
        hosting.sizingOptions = []

        let window = NSWindow(contentViewController: hosting)
        window.title = "Settings"
        window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = false
        window.setContentSize(NSSize(width: 640, height: 480))
        window.minSize = NSSize(width: 560, height: 400)
        window.center()
        window.isReleasedWhenClosed = false

        super.init(window: window)
        window.delegate = self
    }

    required init?(coder: NSCoder) { fatalError() }

    func windowWillClose(_ notification: Notification) {
        SettingsWindowController.shared = nil
    }
}
