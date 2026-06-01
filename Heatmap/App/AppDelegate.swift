import AppKit

class AppDelegate: NSObject, NSApplicationDelegate {
    private var onboardingController: OnboardingWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Always stay in accessory mode — MenuBarExtra manages this, don't fight it.
        NSApp.setActivationPolicy(.accessory)

        if !UserDefaults.standard.bool(forKey: "onboardingComplete") {
            // Small delay lets MenuBarExtra fully init before we show the overlay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                self.showOnboarding()
            }
        } else {
            ActivityTracker.shared.startTracking()
        }
    }

    private func showOnboarding() {
        let controller = OnboardingWindowController()
        // orderFrontRegardless works even in .accessory mode; makeKeyAndOrderFront can fail
        controller.window?.orderFrontRegardless()
        onboardingController = controller

        NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: controller.window,
            queue: .main
        ) { [weak self] _ in
            self?.onboardingController = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                MenuBarCalloutController.show()
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
