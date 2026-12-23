import AppKit
import SwiftUI

/// A transparent, click-through overlay window that shows the nook outline
/// on the actual screen while dimension sliders are being edited in Settings.
final class NookPreviewOverlay {

    private var window: NSWindow?

    /// Show (or update) the preview at the nook's real position.
    func show(width: CGFloat, height: CGFloat) {
        guard let screen = NSScreen.preferred else { return }
        let sf = screen.frame
        let frame = NSRect(
            x: sf.midX - width / 2,
            y: sf.maxY - height,
            width: width,
            height: height
        )

        if let window {
            // Update existing window. The frame is set directly: an animated
            // window frame is an NSAnimation, which can deadlock on a display
            // change (see `NSWindow.fadeContent`).
            window.setFrame(frame, display: true)
            window.fadeContent(to: 1, duration: 0.15, timing: .easeInEaseOut)
        } else {
            // Create new overlay window
            let win = NSWindow(
                contentRect: frame,
                styleMask: .borderless,
                backing: .buffered,
                defer: false
            )
            win.isOpaque = false
            win.backgroundColor = .clear
            win.hasShadow = false
            win.ignoresMouseEvents = true
            win.level = .statusBar
            win.collectionBehavior = [.canJoinAllSpaces, .stationary]
            win.animationBehavior = .none

            let hostView = NSHostingView(rootView: PreviewOutlineView())
            hostView.wantsLayer = true
            hostView.alphaValue = 0
            win.contentView = hostView
            win.orderFrontRegardless()

            win.fadeContent(to: 1, duration: 0.25, timing: .easeOut)

            self.window = win
        }
    }

    /// Fade out and remove the preview window.
    func hide() {
        guard let window else { return }
        window.fadeContent(to: 0, duration: 0.4, timing: .easeIn, completion: { [weak self] in
            self?.window?.orderOut(nil)
            self?.window = nil
        })
    }
}

// MARK: - Outline View

/// A SwiftUI view that draws a dashed nook outline with a notch indicator.
private struct PreviewOutlineView: View {
    var body: some View {
        ZStack {
            // Dashed outline
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [8, 4]))
                .foregroundStyle(Color.accentColor.opacity(0.7))

            // Notch indicator at top center
            VStack {
                UnevenRoundedRectangle(
                    bottomLeadingRadius: 6, bottomTrailingRadius: 6
                )
                .fill(Color.accentColor.opacity(0.25))
                .frame(width: 180, height: 32)

                Spacer()
            }

            // Dimension label
            Text("Nook Area")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.accentColor.opacity(0.6))
        }
        .padding(1)
    }
}
