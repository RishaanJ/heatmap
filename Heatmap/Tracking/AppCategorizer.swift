import Foundation

enum AppCategory: String, CaseIterable {
    case coding, writing, comms, browser, design, other

    var displayName: String {
        switch self {
        case .coding:  return "Coding"
        case .writing: return "Writing"
        case .comms:   return "Comms"
        case .browser: return "Browser"
        case .design:  return "Design"
        case .other:   return "Other"
        }
    }

    var icon: String {
        switch self {
        case .coding:  return "chevron.left.forwardslash.chevron.right"
        case .writing: return "doc.text"
        case .comms:   return "bubble.left.and.bubble.right"
        case .browser: return "globe"
        case .design:  return "paintbrush"
        case .other:   return "square.grid.2x2"
        }
    }

    static func from(bundleID: String) -> AppCategory {
        if let override = AppCategoryOverrides.shared.category(for: bundleID) {
            return override
        }
        let id = bundleID.lowercased()

        if id == "com.apple.dt.xcode" ||
           id == "com.microsoft.vscode" ||
           id == "io.cursor.ide" ||
           id == "com.sublimetext.4" ||
           id == "com.github.atom" ||
           id.hasPrefix("com.jetbrains.") {
            return .coding
        }

        if id == "com.apple.iwork.pages" ||
           id == "md.obsidian" ||
           id == "com.ulysses.mac" ||
           id == "net.shinyfrog.bear" ||
           id == "com.ia.writer" ||
           id.hasPrefix("notion.") {
            return .writing
        }

        if id == "com.tinyspeck.slackmacgap" ||
           id == "com.apple.mail" ||
           id == "com.apple.messages" ||
           id == "ru.keepcoder.telegram" ||
           id.hasPrefix("com.microsoft.teams") ||
           id.hasPrefix("com.discord") {
            return .comms
        }

        if id == "com.google.chrome" ||
           id == "org.mozilla.firefox" ||
           id == "com.apple.safari" ||
           id == "com.microsoft.edgemac" ||
           id == "com.brave.browser" ||
           id == "com.operasoftware.opera" {
            return .browser
        }

        if id == "com.bohemiancoding.sketch3" ||
           id == "com.affinity.designer2" ||
           id == "com.affinity.photo2" ||
           id.hasPrefix("com.figma.") ||
           id.hasPrefix("com.adobe.") {
            return .design
        }

        return .other
    }
}

