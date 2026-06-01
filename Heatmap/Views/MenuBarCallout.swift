import SwiftUI
import AppKit

// MARK: – Controller

class MenuBarCalloutController: NSWindowController {
    static func show() {
        let ctrl = MenuBarCalloutController()
        ctrl.window?.alphaValue = 0
        ctrl.window?.makeKeyAndOrderFront(nil)
        // Fade in
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.35
            ctrl.window?.animator().alphaValue = 1
        }
        // Hold then fade out
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.5) {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.5
                ctrl.window?.animator().alphaValue = 0
            } completionHandler: {
                ctrl.window?.close()
            }
        }
    }

    init() {
        let view = MenuBarCalloutView()
        let hosting = NSHostingController(rootView: view)
        hosting.sizingOptions = []

        // Position just below the menu bar, right-aligned on screen
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let width: CGFloat  = 310
        let height: CGFloat = 52
        let margin: CGFloat = 12
        let menuBarH: CGFloat = NSStatusBar.system.thickness + 4

        let x = screen.frame.maxX - width - margin
        let y = screen.frame.maxY - menuBarH - height - 6

        let w = NSWindow(
            contentRect: CGRect(x: x, y: y, width: width, height: height),
            styleMask:   [.borderless, .fullSizeContentView],
            backing:     .buffered,
            defer:       false
        )
        w.contentViewController = hosting
        w.backgroundColor = .clear
        w.isOpaque        = false
        w.hasShadow       = true
        w.level           = .floating
        w.collectionBehavior = [.canJoinAllSpaces, .transient]
        w.ignoresMouseEvents = true
        super.init(window: w)
    }

    required init?(coder: NSCoder) { fatalError() }
}

// MARK: – Callout view

private struct MenuBarCalloutView: View {
    var body: some View {
        VStack(spacing: 0) {
            // Upward arrow tip
            TriangleTip()
                .fill(Color(hex: "#1e1e1e"))
                .frame(width: 14, height: 8)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 24)

            // Bubble
            HStack(spacing: 10) {
                Image(systemName: "square.grid.3x3.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.accent)

                Text("Click the grid icon to see your heatmap")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(hex: "#1e1e1e"))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .shadow(color: .black.opacity(0.35), radius: 12, x: 0, y: 4)
        }
        .padding(.horizontal, 4)
    }
}

// MARK: – Arrow tip shape

private struct TriangleTip: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to:    CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
