import Foundation

final class AppCategoryOverrides {
    static let shared = AppCategoryOverrides()
    private let key = "appCategoryOverrides"

    private init() {}

    private var overrides: [String: String] {
        get { UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    func category(for bundleID: String) -> AppCategory? {
        guard let raw = overrides[bundleID] else { return nil }
        return AppCategory(rawValue: raw)
    }

    func set(_ category: AppCategory, for bundleID: String) {
        var o = overrides
        o[bundleID] = category.rawValue
        overrides = o
    }

    func remove(for bundleID: String) {
        var o = overrides
        o.removeValue(forKey: bundleID)
        overrides = o
    }
}
