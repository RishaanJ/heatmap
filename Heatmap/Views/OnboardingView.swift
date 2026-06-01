import SwiftUI
import AppKit
import AVFoundation

// MARK: – Window controller

class OnboardingWindowController: NSWindowController {
    init() {
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let frame  = screen.frame

        let w = NSWindow(
            contentRect: frame,
            styleMask:   [.borderless, .fullSizeContentView],
            backing:     .buffered,
            defer:       false
        )
        // Must be set before super.init
        w.backgroundColor = .clear
        w.isOpaque        = false
        w.hasShadow       = false
        // Use floating+100 instead of .screenSaver — avoids policy conflicts with MenuBarExtra
        w.level           = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 100)
        w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]

        super.init(window: w)

        // Build the view with a dismiss closure that directly references this window
        let view = OnboardingFullscreenView { [weak self] in
            self?.window?.close()
        }
        let hosting = NSHostingController(rootView: view)
        hosting.sizingOptions = []          // ← critical: prevents host from resizing window to 0
        w.contentViewController = hosting
        w.setFrame(frame, display: false)   // restore after contentViewController may have changed it
    }
    required init?(coder: NSCoder) { fatalError() }
}

// MARK: – Phase

private enum Phase: Int, Comparable {
    case blank = 0, dim, blobs, orb, text, converge, card
    static func < (l: Phase, r: Phase) -> Bool { l.rawValue < r.rawValue }
}

// MARK: – Root view

struct OnboardingFullscreenView: View {
    /// Called to close the window after fade-out completes.
    var dismiss: () -> Void = {}

    @State private var phase:      Phase = .blank
    @State private var converged:  Bool  = false
    @State private var dismissing: Bool  = false
    @State private var isTrusted               = AXIsProcessTrusted()
    @State private var player:           AVAudioPlayer? = nil

    // MARK: – Body

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // 1. Dim overlay — fades in on .dim, fades out on dismissing
                Color.black
                    .ignoresSafeArea()
                    .opacity(dismissing ? 0 : phase >= .dim ? 0.85 : 0)
                    .animation(.easeIn(duration: 0.55),  value: phase == .dim)
                    .animation(.easeOut(duration: 0.45), value: dismissing)

                // 2. Blob layer — CoreAnimation backed, zero CPU in steady state
                if phase >= .blobs {
                    BlobLayer(converged: converged, visible: !dismissing)
                        .ignoresSafeArea()
                }

                // 3. Central content stack
                VStack(spacing: 0) {
                    Spacer()
                    orbSection
                    Spacer().frame(height: 36)
                    textSection
                    Spacer()
                    cardSection
                    Spacer().frame(height: 48)
                }
                .opacity(dismissing ? 0 : 1)
                .animation(.easeOut(duration: 0.3), value: dismissing)
            }
        }
        .ignoresSafeArea()
        .onAppear { runSequence() }
    }

    // MARK: – Orb

    private var orbSection: some View {
        ZStack {
            // Subtle outer halos — single ring, low opacity
            Circle()
                .fill(RadialGradient(
                    colors: [Theme.accent.opacity(0.08), .clear],
                    center: .center, startRadius: 0, endRadius: 110
                ))
                .frame(width: 220, height: 220)
                .scaleEffect(phase >= .orb ? 1 : 0.3)
                .opacity(phase >= .orb ? 1 : 0)
                .animation(.spring(response: 1.6, dampingFraction: 0.65), value: phase >= .orb)

            Circle()
                .fill(RadialGradient(
                    colors: [Theme.accent.opacity(0.12), .clear],
                    center: .center, startRadius: 0, endRadius: 55
                ))
                .frame(width: 110, height: 110)
                .scaleEffect(phase >= .orb ? 1 : 0.3)
                .opacity(phase >= .orb ? 1 : 0)
                .animation(.spring(response: 1.3, dampingFraction: 0.62).delay(0.05), value: phase >= .orb)

            // Core orb — small, clean, not over-glowed
            Circle()
                .fill(RadialGradient(
                    colors: [Color.white.opacity(0.95), Theme.accent.opacity(0.7), .clear],
                    center: .center, startRadius: 0, endRadius: 22
                ))
                .frame(width: 44, height: 44)
                .shadow(color: Theme.accent.opacity(0.60), radius: 16)
                .shadow(color: Theme.accent.opacity(0.20), radius: 40)
                .modifier(PulseModifier(running: phase >= .orb))
                .scaleEffect(phase >= .orb ? 1 : 0)
                .opacity(phase >= .orb ? 1 : 0)
                .animation(.spring(response: 0.6, dampingFraction: 0.60), value: phase >= .orb)
        }
    }

    // MARK: – Text

    private var textSection: some View {
        VStack(spacing: 14) {
            Text("Every hour tells a story.")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .tracking(-1.4)
                .multilineTextAlignment(.center)
                .modifier(ForwardReveal(show: phase >= .text, delay: 0.00))

            Text("Heatmap silently tracks which app you're in\nand maps your focus — no setup, no input.")
                .font(.system(size: 16))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .modifier(ForwardReveal(show: phase >= .text, delay: 0.10))

            HStack(spacing: 14) {
                PillBullet(icon: "app.badge.checkmark", label: "App name only")
                PillBullet(icon: "hand.raised",         label: "No keylogging")
                PillBullet(icon: "lock.fill",            label: "Stored locally")
            }
            .padding(.top, 4)
            .modifier(ForwardReveal(show: phase >= .text, delay: 0.20))
        }
        .padding(.horizontal, 60)
    }

    // MARK: – Permission card

    @ViewBuilder
    private var cardSection: some View {
        if phase >= .card {
            VStack(spacing: 0) {
                VStack(spacing: 6) {
                    Text("One last thing.")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Grant Accessibility so Heatmap detects when you step away (optional).")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 24)
                .padding(.horizontal, 28)
                .padding(.bottom, 18)

                Divider().overlay(Theme.border)

                HStack(spacing: 12) {
                    Image(systemName: isTrusted ? "checkmark.shield.fill" : "lock.open")
                        .font(.system(size: 20))
                        .foregroundStyle(isTrusted ? Theme.accent : Theme.textSecondary)
                        .frame(width: 28)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(isTrusted ? "Accessibility granted" : "Accessibility access")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(isTrusted ? Theme.accent : Theme.textPrimary)
                        Text(isTrusted ? "Idle detection active." : "Detects inactivity after 60 s.")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.textSecondary)
                    }

                    Spacer()

                    if !isTrusted {
                        Button("Open Settings") {
                            NSWorkspace.shared.open(
                                URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
                            )
                        }
                        .buttonStyle(GhostButtonStyle(small: true))

                        Button("Check") { isTrusted = AXIsProcessTrusted() }
                            .buttonStyle(.plain)
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.textSecondary.opacity(0.5))
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)

                Divider().overlay(Theme.border)

                Button("Start tracking  →") { beginDismiss() }
                    .buttonStyle(GlowButtonStyle())
                    .padding(.vertical, 20)
            }
            .frame(width: 460)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 20).fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: 20).fill(Theme.surface.opacity(0.55))
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20).stroke(
                    LinearGradient(
                        colors: [Theme.accent.opacity(0.4), Color(hex: "#6d28d9").opacity(0.3)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ), lineWidth: 1
                )
            )
            .shadow(color: Theme.accent.opacity(0.18), radius: 40, x: 0, y: 8)
            .shadow(color: .black.opacity(0.5),        radius: 24, x: 0, y: 4)
            .transition(.asymmetric(
                insertion: .scale(scale: 0.86, anchor: .center).combined(with: .opacity),
                removal:   .opacity
            ))
        }
    }

    // MARK: – Actions

    private func beginDismiss() {
        UserDefaults.standard.set(true, forKey: "onboardingComplete")
        ActivityTracker.shared.startTracking()
        // Fade everything out, then close
        withAnimation(.easeOut(duration: 0.4)) { dismissing = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { dismiss() }
    }

    // MARK: – Sequence

    private func runSequence() {
        at(0.05) { withAnimation(.easeIn(duration: 0.55))   { phase = .dim   } }
        at(0.32) { phase = .blobs }
        at(0.80) { withAnimation(.spring(response: 0.65, dampingFraction: 0.58)) { phase = .orb }; playSound() }
        at(1.30) { withAnimation(.spring(response: 0.80, dampingFraction: 0.76)) { phase = .text } }
        at(2.30) {
            phase = .converge
            withAnimation(.spring(response: 1.8, dampingFraction: 0.72)) { converged = true }
        }
        at(2.75) { withAnimation(.spring(response: 0.7, dampingFraction: 0.82)) { phase = .card } }
    }

    private func at(_ t: Double, _ f: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + t, execute: f)
    }

    private func playSound() {
        guard let url = Bundle.main.url(forResource: "startup", withExtension: "mp3") else { return }
        player = try? AVAudioPlayer(contentsOf: url)
        player?.play()
    }
}

// MARK: – Blob layer
// Pure CoreAnimation-backed animations — zero CPU after the first frame.
// Each blob uses SwiftUI's .animation(.easeInOut.repeatForever) on an .offset(),
// and a one-shot .spring() on .position() when converging.
// No TimelineView / Canvas redraw loops.

private struct BlobLayer: View {
    let converged: Bool
    let visible:   Bool

    // Independent drift toggles — staggered so blobs don't move in sync
    @State private var d1 = false
    @State private var d2 = false
    @State private var d3 = false

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height

            ZStack {
                // ── Left blob: deep violet ──────────────────────────────────
                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [Color(hex: "#4f1d96").opacity(0.55), .clear],
                            center: .center, startRadius: 0, endRadius: W * 0.30
                        )
                    )
                    .frame(width: W * 0.60, height: W * 0.55)
                    .blur(radius: 64)
                    // drift: gentle vertical + slight horizontal float
                    .offset(x: d1 ? 18 : -18, y: d1 ? 52 : -52)
                    .animation(.easeInOut(duration: 7.0).repeatForever(autoreverses: true), value: d1)
                    // convergence: spring X from off-left into frame
                    .position(x: converged ? W * 0.26 : -W * 0.08, y: H * 0.50)
                    .animation(.spring(response: 1.9, dampingFraction: 0.72), value: converged)

                // ── Right blob: muted emerald ───────────────────────────────
                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [Color(hex: "#064e3b").opacity(0.70), .clear],
                            center: .center, startRadius: 0, endRadius: W * 0.28
                        )
                    )
                    .frame(width: W * 0.56, height: W * 0.50)
                    .blur(radius: 60)
                    .offset(x: d2 ? -16 : 16, y: d2 ? -44 : 44)
                    .animation(.easeInOut(duration: 6.4).repeatForever(autoreverses: true), value: d2)
                    .position(x: converged ? W * 0.74 : W * 1.08, y: H * 0.50)
                    .animation(.spring(response: 1.8, dampingFraction: 0.70), value: converged)

                // ── Top center: hairline accent ─────────────────────────────
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color(hex: "#00ff88").opacity(0.14), .clear],
                            center: .center, startRadius: 0, endRadius: W * 0.15
                        )
                    )
                    .frame(width: W * 0.30, height: W * 0.30)
                    .blur(radius: 50)
                    .offset(x: d3 ? 12 : -12, y: d3 ? 18 : -18)
                    .animation(.easeInOut(duration: 8.5).repeatForever(autoreverses: true), value: d3)
                    .position(x: W * 0.50, y: H * 0.08)
            }
            .opacity(visible ? 1 : 0)
            .animation(.easeOut(duration: 0.5), value: visible)
            .onAppear {
                d1 = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { d2 = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { d3 = true }
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: – Modifiers

private struct PulseModifier: ViewModifier {
    let running: Bool
    @State private var p = false
    func body(content: Content) -> some View {
        content
            .scaleEffect(p ? 1.15 : 0.90)
            .animation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true), value: p)
            .onAppear    { if running { p = true } }
            .onChange(of: running) { _, v in p = v }
    }
}

private struct ForwardReveal: ViewModifier {
    let show: Bool
    let delay: Double
    func body(content: Content) -> some View {
        content
            .scaleEffect(show ? 1.0 : 0.84, anchor: .bottom)
            .opacity(show ? 1.0 : 0)
            .blur(radius: show ? 0 : 8)
            .animation(.spring(response: 0.80, dampingFraction: 0.76).delay(delay), value: show)
    }
}

// MARK: – Pill bullet

private struct PillBullet: View {
    let icon: String; let label: String
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.accent)
            Text(label).font(.system(size: 12)).foregroundStyle(Theme.textSecondary)
        }
        .padding(.horizontal, 13).padding(.vertical, 7)
        .background(Theme.accent.opacity(0.07))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Theme.accent.opacity(0.18), lineWidth: 1))
    }
}

// MARK: – Shared button styles

struct GlowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Color.black)
            .padding(.horizontal, 28).padding(.vertical, 11)
            .background(Theme.accent.opacity(configuration.isPressed ? 0.8 : 1.0))
            .clipShape(Capsule())
            .shadow(color: Theme.accent.opacity(configuration.isPressed ? 0.25 : 0.55), radius: 20, x: 0, y: 6)
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct AccentButtonStyle: ButtonStyle {
    var small: Bool = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: small ? 12 : 13, weight: .medium))
            .foregroundStyle(Color.black)
            .padding(.horizontal, small ? 12 : 16).padding(.vertical, small ? 5 : 7)
            .background(Theme.accent.opacity(configuration.isPressed ? 0.75 : 1))
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

struct GhostButtonStyle: ButtonStyle {
    var small: Bool = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: small ? 12 : 13, weight: .medium))
            .foregroundStyle(Theme.textSecondary)
            .padding(.horizontal, small ? 12 : 16).padding(.vertical, small ? 5 : 7)
            .background(configuration.isPressed ? Theme.border : Color.clear)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.border))
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
