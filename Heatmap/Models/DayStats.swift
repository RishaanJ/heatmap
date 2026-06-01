import Foundation

struct DayStats: Sendable {
    let date: Date
    let activeMinutes: Int

    var activeHours: Double { Double(activeMinutes) / 60.0 }

    var intensityLevel: Int {
        switch activeMinutes {
        case 0: return 0
        case 1..<60: return 1
        case 60..<120: return 2
        case 120..<240: return 3
        default: return 4
        }
    }
}
