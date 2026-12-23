import SwiftUI

/// Root SwiftUI view hosted inside the NotchWindow.
/// The window is always at full nook size. This view animates the visible
/// notch shape from small (closed) to hover (medium) to open (full width).
/// All animation is pure SwiftUI -- no NSWindow frame animation.
struct NotchView: View {

    @Environment(NotchViewModel.self) private var viewModel
    @Environment(AppState.self) private var appState
    @Environment(NookScreenContext.self) private var screenContext

    // Fine-tuning adjustments from Settings → Notch Fine Tuning
    @AppStorage("notchWidthAdjust") private var widthAdjust: Double = 0
    @AppStorage("notchHeightAdjust") private var heightAdjust: Double = 0

    // Ripple indicator settings
    @AppStorage("internetRippleEnabled") private var internetRippleEnabled: Bool = true
    @AppStorage("nosleepRippleEnabled") private var nosleepRippleEnabled: Bool = true
    @AppStorage("chargingIndicatorEnabled") private var chargingIndicatorEnabled: Bool = true

    // Claude usage line + priority against the charging line
    @AppStorage("claudeUsageIndicatorEnabled") private var claudeUsageIndicatorEnabled: Bool = true
    @AppStorage("claudeUsageRedThreshold") private var claudeUsageRedThreshold: Double = 85
    @AppStorage("notchLinePriority") private var notchLinePriority: String = "battery"
    @AppStorage("claudeUsageCriticalOverride") private var claudeUsageCriticalOverride: Bool = true

    // Customizable appearance
    @AppStorage("nookCornerRadius") private var nookCornerRadius: Double = 20
    @AppStorage("shadowEnabled") private var shadowEnabled: Bool = true
    @AppStorage("shadowIntensity") private var shadowIntensity: Double = 1.0
    @AppStorage("showLiveActivity") private var showLiveActivity: Bool = true
    @AppStorage("nookPadding") private var nookPaddingSetting: Double = 10
    @AppStorage("widgetSpacing") private var widgetSpacing: Double = 8
    @AppStorage("nookShrinkToFit") private var nookShrinkToFit: Bool = true
    @AppStorage("nookWidth") private var configuredNookWidth: Double = 600

    /// This window's display, not the preferred one -- mirrored nooks differ.
    private var geo: NotchGeometry { screenContext.geometry }
    private var style: AnimationStyle { AnimationStyle.current }

    /// Hardware notch width corrected by the user's fine-tuning slider.
    private var notchWidth: CGFloat { geo.width + CGFloat(widthAdjust) }
    /// Hardware notch height corrected by the user's fine-tuning slider.
    private var notchHeight: CGFloat { geo.height + CGFloat(heightAdjust) }

    var body: some View {
        // The window is full nook size. We draw the notch shape at the top-center
        // and animate its width/height based on state.
        GeometryReader { proxy in
            let windowWidth = proxy.size.width
            let windowHeight = proxy.size.height
            let cw = contentWidth(windowWidth: windowWidth)
            let ch = contentHeight(windowHeight: windowHeight)
            let cr = cornerRadius
            let reveal = NotchRevealShape(revealWidth: cw, revealHeight: ch, bottomRadius: cr)

            ZStack(alignment: .top) {
                // The nook surface. Its layout never depends on state: the open
                // content is always laid out at its final size, and the animated
                // reveal shape decides how much of the surface shows.
                notchContent(
                    closedSize: CGSize(width: cw, height: ch),
                    openWidth: openNookWidth(windowWidth: windowWidth),
                    windowHeight: windowHeight
                )
                .frame(width: windowWidth, height: windowHeight, alignment: .top)
                .clipShape(reveal)
                .contentShape(reveal)
                // The shadow is cast by the background shape alone, so widget
                // content updating doesn't force the shadow to re-render.
                .background {
                    reveal
                        .fill(backgroundColor)
                        .opacity(backgroundOpacity)
                        .shadow(color: .black.opacity(shadowOpacity), radius: shadowRadius)
                }

                // Notch-sized anchor: the outline indicators and the side label
                // are positioned relative to the visible shape, not the window.
                Color.clear
                    .frame(width: cw, height: ch)
                    .overlay {
                        AnimatedNotchGeometry(width: cw, height: ch, radius: cr) { width, height, radius in
                            outlineIndicators(width: width, height: height, radius: radius)
                        }
                    }
                    .overlay(alignment: notchLabelAnchor.overlayAlignment) {
                        notchLabelOverlay()
                    }
                    .allowsHitTesting(false)
            }
            .frame(width: windowWidth, height: windowHeight, alignment: .top)
            // Must sit inside `.animation` so the transaction already
            // carries the state animation when we hook its completion.
            .transaction(value: viewModel.state) { transaction in
                let token = NotchSignposts.currentGeneration
                transaction.addAnimationCompletion {
                    NotchSignposts.endTransition(token)
                }
            }
            .animation(animation, value: viewModel.state)
            .animation(DesignTokens.springSlow, value: appState.widgetRegistry.changeCounter)
        }
        // Click/swipe handling: tap opens the nook, drag detects swipe gestures.
        .onTapGesture { handleTap() }
        .gesture(
            DragGesture(minimumDistance: 10)
                .onEnded { value in
                    guard UserSettings.allowGestures else { return }
                    let dx = value.translation.width
                    let dy = value.translation.height
                    if abs(dy) > abs(dx) {
                        // Vertical swipe — blocked when locked
                        guard !viewModel.isLocked else { return }
                        if dy > 0 {
                            if !viewModel.shouldShowNook { viewModel.open() }
                        } else {
                            viewModel.close()
                        }
                    } else {
                        // Horizontal swipe — media control
                        if UserSettings.swipeMediaControl {
                            let invert = UserSettings.invertMediaSwipe
                            if dx > 0 {
                                invert ? appState.nowPlayingController.previousTrack() : appState.nowPlayingController.nextTrack()
                            } else {
                                invert ? appState.nowPlayingController.nextTrack() : appState.nowPlayingController.previousTrack()
                            }
                        }
                    }
                }
        )
    }

    // MARK: - Outline Indicators

    /// Ripples and the notch outline line, drawn around a notch of the given
    /// (per-frame interpolated) size. See `AnimatedNotchGeometry`.
    @ViewBuilder
    private func outlineIndicators(width: CGFloat, height: CGFloat, radius: CGFloat) -> some View {
        // Red ripple rings when internet is down
        if internetRippleEnabled && !appState.networkMonitor.isConnected && !viewModel.shouldShowNook {
            let rp = WindowConstants.rippleFramePadding
            InternetRippleView(
                notchWidth: width, notchHeight: height, cornerRadius: radius
            )
            .frame(width: width + rp.width, height: height + rp.height)
            .transition(.opacity.animation(.easeOut(duration: 0.5)))
        }

        // Blue ripple burst when nosleep is active
        if nosleepRippleEnabled && appState.quickTogglesManager.isNosleep && !viewModel.shouldShowNook {
            let rp = WindowConstants.rippleFramePadding
            NoSleepRippleView(
                notchWidth: width, notchHeight: height, cornerRadius: radius
            )
            .frame(width: width + rp.width, height: height + rp.height)
        }

        // The notch outline is a single slot shared by the
        // battery charging line and the Claude usage line.
        // When both are eligible the user's priority setting
        // picks the winner — except a critical (red) usage
        // state, which can override battery so the warning is
        // never invisible.
        let chargingEligible = chargingIndicatorEnabled
            && appState.powerMonitor.isCharging
        let usageFraction = appState.claudeUsageManager.usageFraction
        let usageCritical = usageFraction >= claudeUsageRedThreshold / 100
        let usageEligible = claudeUsageIndicatorEnabled
            && appState.claudeUsageManager.isAvailable
        let usageWins = usageEligible && (
            !chargingEligible
            || notchLinePriority == "claude"
            || (usageCritical && claudeUsageCriticalOverride)
        )

        // Green charging indicator when plugged in
        if chargingEligible && !usageWins && !viewModel.shouldShowNook {
            let rp = WindowConstants.rippleFramePadding
            ChargingIndicatorView(
                notchWidth: width, notchHeight: height, cornerRadius: radius,
                batteryLevel: Double(appState.powerMonitor.batteryLevel) / 100.0
            )
            .frame(width: width + rp.width, height: height + rp.height)
        }

        // Claude usage line: full at 0% usage, drains as the
        // rolling window fills, red past the threshold.
        if usageWins && !viewModel.shouldShowNook {
            let rp = WindowConstants.rippleFramePadding
            ClaudeUsageIndicatorView(
                notchWidth: width, notchHeight: height, cornerRadius: radius,
                usageFraction: usageFraction,
                redThreshold: claudeUsageRedThreshold / 100
            )
            .frame(width: width + rp.width, height: height + rp.height)
        }
    }

    // MARK: - Notch Label

    @AppStorage("notchLabelEnabled") private var notchLabelEnabled: Bool = false
    @AppStorage("notchLabelAnchor") private var notchLabelAnchorRaw: String = NotchLabelAnchor.fallback.rawValue
    @AppStorage("notchLabelOffsetX") private var notchLabelOffsetX: Double = 0
    @AppStorage("notchLabelOffsetY") private var notchLabelOffsetY: Double = 0

    private var notchLabelAnchor: NotchLabelAnchor { NotchLabelAnchor.from(notchLabelAnchorRaw) }

    /// The floating value parked beside (or under) the notch.
    ///
    /// Attached to an edge of the notch shape via `overlayAlignment`, then shoved
    /// fully clear of it by `baseOffset`. The label is aligned to the *opposite*
    /// edge of its own box, so a longer template grows away from the notch rather
    /// than into it. The box is bounded by the window, so an over-long template
    /// truncates rather than overflowing -- see NotchLabelLayout.
    ///
    /// Visible only in `.closed`, not the `!shouldShowNook` test the other
    /// indicators use. `shouldShowNook` excludes `.hovering`, which is fine for
    /// outline strokes that scale with the shape but not for a side label: on
    /// hover the notch grows by `style.hoverExtraWidth` and would run straight
    /// over it. Fading out is the honest answer.
    @ViewBuilder
    private func notchLabelOverlay() -> some View {
        if notchLabelEnabled && viewModel.state == .closed {
            let anchor = notchLabelAnchor
            NotchLabelView()
                .frame(
                    width: anchor.boxWidth,
                    height: anchor.boxHeight,
                    alignment: anchor.contentAlignment
                )
                .offset(
                    x: anchor.baseOffset.x + notchLabelOffsetX,
                    y: anchor.baseOffset.y + notchLabelOffsetY
                )
                .transition(.opacity)
        }
    }

    // MARK: - Content

    @AppStorage("nookOpacity") private var nookOpacity: Double = 1.0
    @AppStorage("oledMode") private var oledMode: Bool = false

    /// OLED mode: explicit sRGB #000000 with no opacity compositing.
    /// Color.black can drift from true black through macOS color space conversion.
    private var backgroundColor: Color {
        oledMode ? Color(.sRGB, red: 0, green: 0, blue: 0, opacity: 1) : .black
    }

    private var backgroundOpacity: Double {
        !oledMode && viewModel.shouldShowNook ? nookOpacity : 1.0
    }

    @ViewBuilder
    private func notchContent(closedSize: CGSize, openWidth: CGFloat, windowHeight: CGFloat) -> some View {
        ZStack(alignment: .top) {
            // Closed/hovering: live activities
            if !viewModel.shouldShowNook {
                closedOverlay
                    .frame(width: closedSize.width, height: closedSize.height)
            }

            // Open: top bar + widgets. Mounted permanently and hidden rather
            // than inserted on open: building every widget (each in its own
            // NSHostingView) as the open animation started was what stuttered.
            // Views that animate on their own pause via NookVisibility.
            let isOpen = viewModel.shouldShowNook
            openContent
                .frame(width: openWidth, height: windowHeight)
                .opacity(isOpen ? 1 : 0)
                .allowsHitTesting(isOpen)
                .accessibilityHidden(!isOpen)
        }
    }

    // MARK: - Closed Overlay

    @ViewBuilder
    private var closedOverlay: some View {
        VStack(spacing: 4) {
            Spacer()
            QuickPeekView()
                .environment(appState.quickPeekManager)
            if showLiveActivity {
                LiveActivityBar()
                    .environment(appState.widgetRegistry)
                    .environment(appState.liveActivityManager)
                    .padding(.bottom, 2)
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: - Open Content

    @ViewBuilder
    private var openContent: some View {
        VStack(spacing: 0) {
            topBarRow
                .frame(height: notchHeight)

            NookView()
                .environment(appState.widgetRegistry)
                .padding(.top, 4)
        }
    }

    // MARK: - Top Bar

    @ViewBuilder
    private var topBarRow: some View {
        HStack(spacing: 0) {
            // Widget visibility toggles — scrollable for many widgets
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    let _ = appState.widgetRegistry.changeCounter  // force re-eval on toggle
                    ForEach(appState.widgetRegistry.enabledOrder, id: \.self) { widgetId in
                        WidgetToggleIcon(
                            id: widgetId,
                            registry: appState.widgetRegistry
                        )
                    }
                }
                .fixedSize()
            }
            .padding(.leading, 14)
            .mask(
                HStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .white], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 6)
                    Color.white
                    LinearGradient(colors: [.white, .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 6)
                }
            )

            Spacer()
            Color.clear.frame(width: notchWidth + 20)
            Spacer()

            HStack(spacing: 6) {
                Button(action: openSettings) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 13, weight: .medium))
                }
                .buttonStyle(TopBarButtonStyle())
                .accessibilityLabel("Settings")

                Button(action: { viewModel.toggleLock() }) {
                    Image(systemName: viewModel.isLocked ? "lock.fill" : "lock.open")
                        .font(.system(size: 13, weight: .medium))
                }
                .buttonStyle(TopBarButtonStyle(isActive: viewModel.isLocked))
                .accessibilityLabel(viewModel.isLocked ? "Unlock nook" : "Lock nook open")

                Button(action: { viewModel.close() }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13, weight: .medium))
                }
                .buttonStyle(TopBarButtonStyle())
                .accessibilityLabel("Close nook")
            }
            .padding(.trailing, 14)
        }
    }

    // MARK: - Animated Dimensions

    private func contentWidth(windowWidth: CGFloat) -> CGFloat {
        switch viewModel.state {
        case .closed:
            return notchWidth
        case .hovering:
            return notchWidth + style.hoverExtraWidth
        case .open, .expanded:
            return openNookWidth(windowWidth: windowWidth)
        }
    }

    @AppStorage("hideMediaWhenIdle") private var hideMediaWhenIdle: Bool = true

    /// Width of the open nook. Computed in every state because the open
    /// content stays laid out at this width while closed.
    private func openNookWidth(windowWidth: CGFloat) -> CGFloat {
        let ideal = appState.widgetRegistry.idealNookWidth(
            // Must span the hardware notch gap + room for top-bar icons/buttons
            minWidth: notchWidth + 80,
            hidingMedia: hideMediaWhenIdle && !appState.nowPlayingController.hasMedia,
            spacing: CGFloat(widgetSpacing),
            padding: CGFloat(nookPaddingSetting)
        )
        if nookShrinkToFit {
            return min(windowWidth, ideal)
        }
        return min(windowWidth, max(ideal, CGFloat(configuredNookWidth)))
    }

    private func contentHeight(windowHeight: CGFloat) -> CGFloat {
        switch viewModel.state {
        case .closed:
            return notchHeight
        case .hovering:
            return notchHeight + style.hoverExtraHeight
        case .open, .expanded:
            return windowHeight
        }
    }

    private var cornerRadius: CGFloat {
        switch viewModel.state {
        case .closed: geo.cornerRadius
        case .hovering: geo.cornerRadius + (nookCornerRadius - geo.cornerRadius) * 0.5
        case .open, .expanded: nookCornerRadius
        }
    }

    private var shadowOpacity: Double {
        guard shadowEnabled else { return 0 }
        switch viewModel.state {
        case .closed: return 0
        case .hovering: return 0.3 * shadowIntensity
        case .open, .expanded: return 0.5 * shadowIntensity
        }
    }

    private var shadowRadius: CGFloat {
        guard shadowEnabled else { return 0 }
        switch viewModel.state {
        case .closed: return 0
        case .hovering: return 8 * shadowIntensity
        case .open, .expanded: return 20 * shadowIntensity
        }
    }

    // MARK: - Animation

    private var animation: Animation {
        let style = self.style
        switch viewModel.state {
        case .closed:
            return .easeInOut(duration: style.closeDuration)
        case .hovering:
            if style.usesBounce {
                return .spring(response: style.hoverDuration, dampingFraction: 0.6)
            }
            return .easeOut(duration: style.hoverDuration)
        case .open, .expanded:
            if style.usesBounce {
                return .spring(response: style.openDuration, dampingFraction: 0.65)
            }
            return .easeOut(duration: style.openDuration)
        }
    }

    // MARK: - Actions

    private func handleTap() {
        switch viewModel.state {
        case .closed, .hovering: viewModel.open()
        case .open, .expanded: break
        }
    }

    private func openSettings() {
        viewModel.close()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            NotificationCenter.default.post(name: .openSettings, object: nil)
        }
    }
}

// MARK: - Top Bar Button Style

/// Provides hover and press feedback for top bar action buttons.
struct TopBarButtonStyle: ButtonStyle {

    var isActive: Bool = false
    @State private var isHovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white.opacity(
                configuration.isPressed ? 1.0 :
                isHovering ? 0.8 :
                isActive ? 1.0 : 0.5
            ))
            .scaleEffect(configuration.isPressed ? 0.9 : 1.0)
            .animation(DesignTokens.springFast, value: configuration.isPressed)
            .animation(DesignTokens.springFast, value: isHovering)
            .onHover { hovering in
                isHovering = hovering
            }
    }
}

// MARK: - Widget Toggle Icon

/// Separate view so it has its own @Observable tracking scope.
/// This ensures it re-renders when hiddenWidgets changes, regardless of
/// whether the parent ForEach data changed.
struct WidgetToggleIcon: View {

    let id: WidgetIdentifier
    let registry: WidgetRegistry

    var body: some View {
        let isHidden = registry.isHidden(id)
        let meta = registry.metadata(for: id)
        Button {
            withAnimation(DesignTokens.springFast) {
                registry.toggleHidden(id)
            }
        } label: {
            Image(systemName: meta?.systemImage ?? "puzzlepiece.extension")
                .font(.system(size: 12))
                .foregroundStyle(isHidden ? .white.opacity(0.12) : .white.opacity(0.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(meta?.displayName ?? id.rawValue), \(isHidden ? "hidden" : "visible")")
        .accessibilityAddTraits(.isButton)
        .help(isHidden ? "Show \(meta?.displayName ?? id.rawValue)" : "Hide \(meta?.displayName ?? id.rawValue)")
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                registry.highlightedWidget = hovering ? id : nil
            }
        }
    }
}
