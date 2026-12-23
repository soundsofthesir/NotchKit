import SwiftUI

/// The expanded nook dashboard. Contains the top bar and a horizontally
/// scrollable grid of enabled widgets with minimum cell sizing.
struct NookView: View {

    @Environment(WidgetRegistry.self) private var registry
    @Environment(NowPlayingController.self) private var nowPlaying
    @Environment(NotchViewModel.self) private var viewModel
    @Environment(ScrollSyncManager.self) private var scrollSync
    @AppStorage("hideMediaWhenIdle") private var hideMediaWhenIdle: Bool = true
    @AppStorage("widgetSpacing") private var widgetSpacing: Double = 8
    @AppStorage("nookPadding") private var nookPadding: Double = 10
    @AppStorage("widgetCornerRadius") private var widgetCornerRadius: Double = 12

    // Scroll position memory
    @AppStorage("rememberScrollPosition") private var rememberScrollPosition = true
    @AppStorage("scrollPositionTimeout") private var scrollPositionTimeout: Double = 0
    @State private var resetTimer: Timer?

    // Cmd+drag reorder state
    @State private var draggedWidget: WidgetIdentifier?
    @State private var dragOffset: CGFloat = 0
    @State private var proposedIndex: Int?

    // Cmd-held resize mode — tracks modifier key state
    @State private var resizeMode = false
    @State private var modifierMonitor: Any?

    // First-use hint
    @AppStorage("cmdDragHintDismissed") private var hintDismissed = false
    @State private var showHint = false

    var body: some View {
        VStack(spacing: 0) {
            // Top bar is now in NotchView (at menu bar height, flanking the notch).
            // NookView only contains the widget grid.

            let widgets = registry.visibleWidgets
                .filter { widget in
                    if widget.identifier == .mediaPlayer && hideMediaWhenIdle && !nowPlaying.hasMedia {
                        return false
                    }
                    return true
                }

            if widgets.isEmpty {
                emptyState
            } else {
                widgetScroller(widgets: widgets)
            }

            if showHint {
                cmdDragHint
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            if !hintDismissed {
                withAnimation(DesignTokens.springDefault.delay(0.6)) {
                    showHint = true
                }
            }
        }
    }

    // MARK: - Scrollable Widget Strip

    // Resize drag state
    @State private var resizingWidget: WidgetIdentifier?
    @State private var resizeStartWidth: CGFloat = 0
    @State private var lastSnappedWidth: CGFloat = 0
    @State private var dragStartX: CGFloat = 0
    @AppStorage("widgetSnapToGrid") private var snapToGrid: Bool = true

    @ViewBuilder
    private func widgetScroller(widgets: [AnyNookWidget]) -> some View {
        let cellWidth = WindowConstants.minimumCellWidth
        let spacing = CGFloat(widgetSpacing)
        let padding = CGFloat(nookPadding)

        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: spacing) {
                    ForEach(Array(widgets.enumerated()), id: \.element.id) { index, widget in
                        let displayWidth = registry.effectiveWidth(for: widget.identifier)
                        let isDragged = draggedWidget == widget.identifier

                        let isHighlighted = registry.highlightedWidget == widget.identifier

                        WidgetContainerView(widget: widget, isInteractive: viewModel.shouldShowNook)
                            .id(widget.identifier)
                            .frame(width: displayWidth)
                            .frame(maxHeight: .infinity)
                            .overlay(
                                RoundedRectangle(cornerRadius: widgetCornerRadius, style: .continuous)
                                    .strokeBorder(.white.opacity(isHighlighted ? 0.25 : 0), lineWidth: 1.5)
                                    .animation(DesignTokens.springFast, value: isHighlighted)
                            )
                            .brightness(isHighlighted ? 0.06 : 0)
                            .animation(DesignTokens.springFast, value: isHighlighted)
                            .overlay(alignment: .bottomTrailing) {
                                if resizeMode {
                                    ResizeHandle()
                                        .gesture(resizeGesture(for: widget.identifier, baseWidth: displayWidth))
                                        .transition(.scale.combined(with: .opacity))
                                }
                            }
                            .zIndex(isDragged || resizingWidget == widget.identifier ? 1 : 0)
                            .scaleEffect(isDragged ? 1.05 : 1.0)
                            .shadow(color: .black.opacity(isDragged ? 0.35 : 0), radius: 16, y: 4)
                            .opacity(isDragged ? 0.85 : 1.0)
                            .offset(x: isDragged ? dragOffset : shiftOffset(for: index, in: widgets, cellWidth: cellWidth))
                            .gesture(reorderGesture(for: widget, at: index, in: widgets, cellWidth: cellWidth))
                    }
                }
                .padding(.horizontal, padding)
                .padding(.bottom, padding)
                .scrollTargetLayout()
            }
            .scrollPosition(id: Binding(
                get: { scrollSync.scrollTarget },
                set: { scrollSync.scrollTarget = $0 }
            ), anchor: .leading)
            .mask(
                HStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .white], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 12)
                    Color.white
                    LinearGradient(colors: [.white, .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 12)
                }
            )
            // This view stays mounted while the nook is closed, so open/close
            // is observed here rather than through onAppear/onDisappear.
            .onChange(of: viewModel.shouldShowNook) { _, isOpen in
                if isOpen {
                    restoreScrollPosition(widgets: widgets)
                    startModifierTracking()
                } else {
                    stopModifierTracking()
                    if rememberScrollPosition {
                        // Nook closed — save current position and start timeout
                        scrollSync.save()
                        startResetTimer()
                    }
                }
            }
        }
        .onAppear {
            if viewModel.shouldShowNook { startModifierTracking() }
        }
        .onDisappear { stopModifierTracking() }
    }

    /// Scroll position for an opening nook: the saved widget when position
    /// memory is on and hasn't timed out, otherwise the start of the strip.
    /// The scroller survives closing, so "start fresh" must now be explicit.
    /// Runs while the content is still fully transparent, so the jump is unseen.
    private func restoreScrollPosition(widgets: [AnyNookWidget]) {
        let target = rememberScrollPosition
            ? scrollSync.restore(from: widgets) ?? widgets.first?.identifier
            : widgets.first?.identifier
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            scrollSync.scrollTarget = target
        }
    }

    private func resizeGesture(for id: WidgetIdentifier, baseWidth: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .global)
            .onChanged { value in
                if resizingWidget == nil {
                    resizingWidget = id
                    resizeStartWidth = baseWidth
                    lastSnappedWidth = baseWidth
                    dragStartX = value.startLocation.x
                }
                // Global coordinate delta — unaffected by widget frame changes
                let screenDelta = value.location.x - dragStartX
                let grid = WidgetRegistry.gridUnit
                let minWidth = grid
                let maxWidth = WindowConstants.minimumCellWidth * 6

                if snapToGrid {
                    let steps = Int(screenDelta / (grid * 0.7))
                    let newWidth = max(minWidth, min(maxWidth, resizeStartWidth + CGFloat(steps) * grid))

                    if newWidth != lastSnappedWidth {
                        lastSnappedWidth = newWidth
                        withAnimation(DesignTokens.springFast) {
                            registry.setWidth(newWidth, for: id, silent: true)
                        }
                    }
                } else {
                    let raw = max(minWidth, min(maxWidth, resizeStartWidth + screenDelta))
                    if raw != lastSnappedWidth {
                        lastSnappedWidth = raw
                        registry.setWidth(raw, for: id, silent: true)
                    }
                }
            }
            .onEnded { _ in
                withAnimation(DesignTokens.springFast) {
                    registry.changeCounter += 1
                }
                resizingWidget = nil
            }
    }

    private func startModifierTracking() {
        guard modifierMonitor == nil else { return }
        modifierMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { event in
            let cmdHeld = event.modifierFlags.contains(.command)
            if cmdHeld != resizeMode {
                withAnimation(DesignTokens.springFast) {
                    resizeMode = cmdHeld
                }
            }
            return event
        }
    }

    private func stopModifierTracking() {
        if let monitor = modifierMonitor {
            NSEvent.removeMonitor(monitor)
            modifierMonitor = nil
        }
        resizeMode = false
    }

    // MARK: - Scroll Position Memory

    private func startResetTimer() {
        resetTimer?.invalidate()
        resetTimer = nil
        guard scrollPositionTimeout > 0 else { return }  // 0 = infinite, no reset
        resetTimer = Timer.scheduledTimer(withTimeInterval: scrollPositionTimeout, repeats: false) { [weak scrollSync] _ in
            DispatchQueue.main.async {
                scrollSync?.clear()
            }
        }
    }

    // MARK: - Cmd+Drag Reorder

    private func reorderGesture(for widget: AnyNookWidget, at index: Int, in widgets: [AnyNookWidget], cellWidth: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                // Require Cmd to initiate; once started, continue even if Cmd is released
                guard NSEvent.modifierFlags.contains(.command) || draggedWidget != nil else { return }

                if draggedWidget == nil {
                    withAnimation(DesignTokens.springFast) {
                        draggedWidget = widget.identifier
                    }
                }

                // Offset follows cursor directly — no animation
                dragOffset = value.translation.width

                let newProposed = computeProposedIndex(
                    originalIndex: index,
                    dragOffset: dragOffset,
                    widgets: widgets,
                    cellWidth: cellWidth
                )
                if newProposed != proposedIndex {
                    withAnimation(DesignTokens.springSlow) {
                        proposedIndex = newProposed
                    }
                }
            }
            .onEnded { _ in
                guard let draggedId = draggedWidget else { return }

                withAnimation(DesignTokens.springSlow) {
                    if let proposed = proposedIndex,
                       proposed >= 0, proposed < widgets.count,
                       let fromEnabled = registry.enabledOrder.firstIndex(of: draggedId) {
                        let targetId = widgets[proposed].identifier
                        if let toEnabled = registry.enabledOrder.firstIndex(of: targetId),
                           fromEnabled != toEnabled {
                            let destination = toEnabled > fromEnabled ? toEnabled + 1 : toEnabled
                            registry.move(from: IndexSet(integer: fromEnabled), to: destination)
                        }
                    }

                    draggedWidget = nil
                    dragOffset = 0
                    proposedIndex = nil
                }
            }
    }

    /// Offset applied to non-dragged widgets so they shift aside to reveal the drop gap.
    private func shiftOffset(for index: Int, in widgets: [AnyNookWidget], cellWidth: CGFloat) -> CGFloat {
        guard let draggedId = draggedWidget,
              let draggedIndex = widgets.firstIndex(where: { $0.identifier == draggedId }),
              let proposed = proposedIndex,
              index != draggedIndex else {
            return 0
        }

        let draggedWidth = registry.effectiveWidth(for: widgets[draggedIndex].identifier) + CGFloat(widgetSpacing)

        if proposed > draggedIndex {
            if index > draggedIndex && index <= proposed {
                return -draggedWidth
            }
        } else if proposed < draggedIndex {
            if index >= proposed && index < draggedIndex {
                return draggedWidth
            }
        }

        return 0
    }

    /// Determines which slot the dragged widget is closest to based on cursor offset.
    private func computeProposedIndex(originalIndex: Int, dragOffset: CGFloat, widgets: [AnyNookWidget], cellWidth: CGFloat) -> Int {
        var centers: [CGFloat] = []
        var x: CGFloat = 0
        for widget in widgets {
            let width = registry.effectiveWidth(for: widget.identifier)
            centers.append(x + width / 2)
            x += width + CGFloat(widgetSpacing)
        }

        let draggedCenter = centers[originalIndex] + dragOffset

        var closest = originalIndex
        var closestDist = CGFloat.greatestFiniteMagnitude
        for (i, center) in centers.enumerated() {
            let dist = abs(draggedCenter - center)
            if dist < closestDist {
                closestDist = dist
                closest = i
            }
        }

        return closest
    }

    // MARK: - First-Use Hint

    @ViewBuilder
    private var cmdDragHint: some View {
        HStack(spacing: 6) {
            Image(systemName: "command")
                .font(.system(size: 9, weight: .medium))
            Text("Hold \u{2318} to resize and drag widgets")
                .font(.system(size: 11))
            Button {
                withAnimation(DesignTokens.springFast) {
                    showHint = false
                    hintDismissed = true
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.white.opacity(0.4))
        }
        .foregroundStyle(.white.opacity(0.5))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(.white.opacity(DesignTokens.backgroundSubtle))
        )
        .padding(.bottom, 8)
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    // MARK: - Empty State

    @ViewBuilder
    private var emptyState: some View {
        EmptyStateView(
            systemImage: "square.grid.2x2",
            title: "No widgets enabled",
            subtitle: "Enable widgets in Settings"
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Resize Handle

/// Textured grip that appears on each widget's bottom-right corner when Cmd is held.
/// Drag horizontally to resize the widget.
struct ResizeHandle: View {

    var body: some View {
        VStack(spacing: 1.5) {
            ForEach(0..<3, id: \.self) { _ in
                HStack(spacing: 1.5) {
                    ForEach(0..<2, id: \.self) { _ in
                        Circle()
                            .fill(.white.opacity(0.5))
                            .frame(width: 2, height: 2)
                    }
                }
            }
        }
        .frame(width: 18, height: 18)
        .background(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(.white.opacity(0.1))
        )
        .padding(4)
        .contentShape(Rectangle().size(width: 28, height: 28))
    }
}
