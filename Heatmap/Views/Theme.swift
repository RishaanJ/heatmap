import SwiftUI

// Apple dark-mode semantic palette
enum Theme {
    // Backgrounds — iOS/macOS dark grouped style
    static let bg0 = Color(red: 0.11, green: 0.11, blue: 0.12)   // #1c1c1e
    static let bg1 = Color(red: 0.17, green: 0.17, blue: 0.18)   // #2c2c2e
    static let bg2 = Color(red: 0.23, green: 0.23, blue: 0.25)   // #3a3a40

    // Aliases used across the app
    static var background    = bg0
    static var surface       = bg1
    static var surfaceHover  = bg2
    static var border        = Color(white: 0.25, opacity: 0.55)

    // Labels — Apple semantic label scale
    static let label          = Color.white
    static let labelSecondary = Color(red: 0.92, green: 0.92, blue: 0.96, opacity: 0.60)
    static let labelTertiary  = Color(red: 0.92, green: 0.92, blue: 0.96, opacity: 0.30)

    // Aliases
    static var textPrimary   = label
    static var textSecondary = labelSecondary

    // Brand accent
    static let accent = Color(hex: "#00ff88")

    // Heatmap intensity scale (empty → max)
    static let heatmap: [Color] = [
        Color(white: 0.18),           // 0 – no data
        Color(hex: "#1e3a2f"),        // 1 – < 1 h
        Color(hex: "#1a6b42"),        // 2 – 1–2 h
        Color(hex: "#0da060"),        // 3 – 2–4 h
        Color(hex: "#00ff88"),        // 4 – 4 h+
    ]

    // Category colours
    static func categoryColor(_ cat: String) -> Color {
        switch cat {
        case "coding":  return Color(hex: "#60a5fa")   // blue
        case "writing": return Color(hex: "#fbbf24")   // amber
        case "comms":   return Color(hex: "#f87171")   // red
        case "browser": return Color(hex: "#a78bfa")   // violet
        case "design":  return Color(hex: "#fb923c")   // orange
        default:        return Color(white: 0.45)
        }
    }
}

// MARK: – Helpers

extension Color {
    init(hex: String) {
        let h = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var v: UInt64 = 0
        Scanner(string: h).scanHexInt64(&v)
        self.init(
            red:   Double((v >> 16) & 0xFF) / 255,
            green: Double((v >>  8) & 0xFF) / 255,
            blue:  Double( v        & 0xFF) / 255
        )
    }
}

extension Int {
    var formattedAsTime: String {
        let h = self / 60, m = self % 60
        return h > 0 ? "\(h)h \(m)m" : "\(m)m"
    }
}
