import Foundation

struct AppUsage: Identifiable, Sendable {
    var id: String { bundleID }
    let bundleID: String
    let appName: String
    let activeMinutes: Int
    let category: String

    var formattedTime: String {
        let h = activeMinutes / 60
        let m = activeMinutes % 60
        return h > 0 ? "\(h)h \(m)m" : "\(m)m"
    }
}
