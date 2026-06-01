import AppKit
import SwiftUI

final class TooltipPanel {
    static let shared = TooltipPanel()

    private var panel: NSPanel?
    private var host:  NSHostingController<TooltipContent>?
    private init() {}

    func show(text: String, subtext: String?, accent: Bool, near point: NSPoint) {
        hide()

        let width: CGFloat  = 170
        let height: CGFloat = subtext != nil ? 48 : 30

        // Keep panel within the screen
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let x = min(max(point.x - width / 2, screen.visibleFrame.minX + 4),
                    screen.visibleFrame.maxX - width - 4)
        let y = point.y + 16

        let p = NSPanel(
            contentRect: NSRect(x: x, y: y, width: width, height: height),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue + 1)
        p.ignoresMouseEvents = true
        p.collectionBehavior = [.canJoinAllSpaces, .stationary]

        let content = TooltipContent(text: text, subtext: subtext, accent: accent)
        let h = NSHostingController(rootView: content)
        h.sizingOptions = []
        h.view.frame = p.contentRect(forFrameRect: p.frame)
        h.view.autoresizingMask = [.width, .height]
        h.view.wantsLayer = true
        p.contentView = h.view

        host  = h
        panel = p
        p.orderFrontRegardless()
    }

    func hide() {
        panel?.close()
        panel = nil
        host  = nil
    }
}

struct TooltipContent: View {
    let text:    String
    let subtext: String?
    let accent:  Bool

    var body: some View {
        VStack(spacing: 3) {
            Text(text)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color(nsColor: .labelColor))
                .lineLimit(1)
            if let sub = subtext {
                Text(sub)
                    .font(.system(size: 11))
                    .foregroundStyle(accent ? Color(hex: "#00ff88") : Color(nsColor: .secondaryLabelColor))
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(nsColor: .windowBackgroundColor))
        )
        .padding(4)
    }
}
