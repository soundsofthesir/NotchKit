import AppKit

extension NSWindow {

    /// Fade the window by animating its content view's opacity.
    ///
    /// Use this instead of `window.animator().alphaValue`. Window-level
    /// `animator()` runs as an `NSAnimation` on a background thread, ticked by
    /// AppKit's display link. If the display set changes mid-fade (a monitor
    /// unplugged), the main thread rebuilds that display link under a lock and
    /// waits for the in-flight frame, while the frame waits for the same lock:
    /// the app deadlocks. A layer-backed view's `animator()` is carried out by
    /// Core Animation in the render server and never takes that lock.
    ///
    /// Only suitable for windows with a clear background, where the content is
    /// everything that is visible.
    func fadeContent(
        to opacity: CGFloat,
        duration: TimeInterval,
        timing: CAMediaTimingFunctionName,
        completion: (() -> Void)? = nil
    ) {
        guard let contentView else {
            completion?()
            return
        }
        contentView.wantsLayer = true
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = duration
            ctx.timingFunction = CAMediaTimingFunction(name: timing)
            contentView.animator().alphaValue = opacity
        }, completionHandler: completion)
    }
}
