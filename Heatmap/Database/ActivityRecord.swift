import Foundation

struct ActivityRecord: Sendable {
    var id: Int64?
    let timestamp: Date
    let appName: String
    let bundleID: String
    let isActive: Bool
    let appCategory: String
}
