import Foundation
import AppKit
import CoreGraphics
import ServiceManagement

@Observable
class ActivityTracker {
    static let shared = ActivityTracker()
    private(set) var isTracking = false
    private var timer: Timer?

    var trackingInterval: TrackingInterval {
        get { TrackingInterval(rawValue: UserDefaults.standard.integer(forKey: "trackingInterval")) ?? .thirtySeconds }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: "trackingInterval")
            if isTracking { restartTimer() }
        }
    }

    enum TrackingInterval: Int, CaseIterable {
        case thirtySeconds = 30
        case oneMinute     = 60
        case fiveMinutes   = 300

        var label: String {
            switch self {
            case .thirtySeconds: return "30 seconds"
            case .oneMinute:     return "1 minute"
            case .fiveMinutes:   return "5 minutes"
            }
        }
    }

    // MARK: – Lifecycle

    func startTracking() {
        guard !isTracking else { return }
        isTracking = true
        scheduleTimer()
        observeSleepWake()
    }

    func stopTracking() {
        timer?.invalidate()
        timer = nil
        isTracking = false
    }

    // MARK: – Timer

    private func scheduleTimer() {
        let t = Timer(timeInterval: Double(trackingInterval.rawValue), repeats: true) { [weak self] _ in
            self?.poll()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        poll()
    }

    private func restartTimer() {
        timer?.invalidate()
        timer = nil
        scheduleTimer()
    }

    private func poll() {
        let workspace = NSWorkspace.shared
        guard let app = workspace.frontmostApplication,
              let appName = app.localizedName,
              let bundleID = app.bundleIdentifier else { return }

        let isActive = userIsActive()
        let category = AppCategory.from(bundleID: bundleID).rawValue
        let record = ActivityRecord(
            timestamp: Date(),
            appName: appName,
            bundleID: bundleID,
            isActive: isActive,
            appCategory: category
        )

        Task {
            await DatabaseManager.shared.insert(record)
        }
    }

    // MARK: – Idle detection
    // CGEventSource doesn't need Accessibility permission — works in sandbox.

    private func userIsActive() -> Bool {
        let mouseIdle = CGEventSource.secondsSinceLastEventType(
            .combinedSessionState, eventType: .mouseMoved)
        let keyIdle = CGEventSource.secondsSinceLastEventType(
            .combinedSessionState, eventType: .keyDown)
        return min(mouseIdle, keyIdle) < 60.0
    }

    // MARK: – Sleep / Wake

    private func observeSleepWake() {
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.handleWake()
        }
        nc.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            self?.handleSleep()
        }
    }

    private func handleSleep() {
        timer?.invalidate()
        timer = nil
    }

    private func handleWake() {
        guard isTracking else { return }
        scheduleTimer()
    }

    // MARK: – Login item

    var launchAtLoginEnabled: Bool {
        if #available(macOS 13, *) {
            return SMAppService.mainApp.status == .enabled
        }
        return false
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        guard #available(macOS 13, *) else { return }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // Silently ignore; not critical
        }
    }
}
