import Cocoa
import SwiftUI

// MARK: - Window that can take key events even though it's borderless

final class BorderlessKeyWindow: NSWindow {
    var onEscape: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func keyDown(with event: NSEvent) {
        // keyCode 53 = Escape
        if event.keyCode == 53 {
            onEscape?()
            return
        }
        super.keyDown(with: event)
    }
}

// MARK: - Controller

final class FullScreenWindowController {
    private var window: BorderlessKeyWindow?
    private let timerModel: TimerModel

    init(timerModel: TimerModel) {
        self.timerModel = timerModel
    }

    var isVisible: Bool { window?.isVisible ?? false }

    func toggle() {
        if isVisible { hide() } else { show() }
    }

    func show() {
        if window == nil { build() }
        guard let window else { return }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func hide() {
        window?.orderOut(nil)
    }

    private func build() {
        guard let screen = NSScreen.main else { return }

        let w = BorderlessKeyWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        w.isOpaque = false
        w.backgroundColor = .clear
        w.hasShadow = false
        w.level = .screenSaver
        w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        w.isMovable = false
        w.onEscape = { [weak self] in self?.hide() }

        // Strong blur behind the content
        let effect = NSVisualEffectView(frame: screen.frame)
        effect.material = .fullScreenUI
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.autoresizingMask = [.width, .height]

        let host = NSHostingView(rootView:
            FullScreenView(model: timerModel) { [weak self] in self?.hide() }
        )
        host.frame = screen.frame
        host.autoresizingMask = [.width, .height]

        let container = NSView(frame: screen.frame)
        container.autoresizesSubviews = true
        container.addSubview(effect)
        container.addSubview(host)

        w.contentView = container
        self.window = w
    }
}

// MARK: - Full-screen view

private enum FSBauhaus {
    static let red    = Color(red: 0.87, green: 0.18, blue: 0.16)
    static let yellow = Color(red: 0.98, green: 0.80, blue: 0.08)
    static let blue   = Color(red: 0.10, green: 0.30, blue: 0.75)
    static let ink    = Color.black
}

struct FullScreenView: View {
    @ObservedObject var model: TimerModel
    let onExit: () -> Void

    private var accent: Color {
        model.phase == .focus ? FSBauhaus.red : FSBauhaus.blue
    }

    var body: some View {
        ZStack {
            // Translucent wash on top of the blur so text reads crisply
            Color.white.opacity(0.12).ignoresSafeArea()

            VStack(spacing: 36) {
                // Icon + title
                HStack(spacing: 28) {
                    Image(systemName: IconLibrary.icon(for: model.sessionTitle))
                        .font(.system(size: 56, weight: .regular))
                        .foregroundColor(FSBauhaus.ink)
                    Text(model.sessionTitle.isEmpty ? "—" : model.sessionTitle)
                        .font(.system(size: 40, weight: .regular))
                        .foregroundColor(FSBauhaus.ink)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }

                // Phase label
                HStack(spacing: 20) {
                    Rectangle()
                        .fill(accent)
                        .frame(width: 28, height: 28)
                    Text(model.phase.label.uppercased())
                        .font(.system(size: 32, weight: .heavy))
                        .tracking(16)
                        .foregroundColor(FSBauhaus.ink)
                }

                // Huge clock
                Text(timeString)
                    .font(.system(size: 320, weight: .ultraLight, design: .monospaced))
                    .monospacedDigit()
                    .foregroundColor(FSBauhaus.ink)
                    .minimumScaleFactor(0.4)
                    .lineLimit(1)
                    .padding(.horizontal, 60)

                // Controls
                HStack(spacing: 20) {
                    FSButton(label: model.isRunning ? "PAUSE" : "START",
                             fill: FSBauhaus.yellow) { model.toggle() }
                    FSButton(label: "RESET", fill: .white) { model.reset() }
                    FSButton(label: "SKIP",  fill: .white) { model.skip() }
                    FSButton(label: "EXIT",  fill: .white) { onExit() }
                }

                Text("PRESS  ESC  TO  EXIT")
                    .font(.system(size: 11, weight: .heavy))
                    .tracking(4)
                    .foregroundColor(FSBauhaus.ink.opacity(0.45))
            }
            .padding(60)
        }
    }

    private var timeString: String {
        let m = model.secondsRemaining / 60
        let s = model.secondsRemaining % 60
        return String(format: "%02d:%02d", m, s)
    }
}

private struct FSButton: View {
    let label: String
    let fill: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 16, weight: .black))
                .tracking(4)
                .foregroundColor(FSBauhaus.ink)
                .frame(minWidth: 130)
                .frame(height: 56)
                .background(fill)
                .overlay(Rectangle().stroke(FSBauhaus.ink, lineWidth: 3))
        }
        .buttonStyle(.plain)
    }
}
