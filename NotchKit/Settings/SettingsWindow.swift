import AppKit
import SwiftUI
import os

/// Manages the standalone settings window.
///
/// `@MainActor`-isolated: it builds `NSWindow`/`NSHostingView` and reads
/// AppState's main-actor subsystems, all of which must happen on the main thread.
@MainActor
final class SettingsWindowController {

    private var window: NSWindow?
    private let appState: AppState

    init(appState: AppState) {
        self.appState = appState
    }

    func show() {
        if let existing = window, existing.isVisible {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let onClose: () -> Void = { [weak self] in
            self?.window?.close()
        }

        let settingsView = SettingsRootView(onClose: onClose)
            .environment(appState)
            .environment(appState.widgetRegistry)
            .environment(appState.nowPlayingController)
            .environment(appState.calendarManager)
            .environment(appState.clipboardManager)
            .environment(appState.toolboxManager)
            .environment(appState.hotkeyManager)
            .environment(appState.notchLabelManager)

        let hostingView = NSHostingView(rootView: settingsView)
        hostingView.sizingOptions = []

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 840, height: 640),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        win.title = "NotchKit Settings"
        win.contentView = hostingView
        win.contentMinSize = NSSize(width: 480, height: 360)
        win.center()
        win.isReleasedWhenClosed = false
        // A titled window gets AppKit's open/close animations, which run as an
        // NSAnimation and can deadlock the app if a monitor is unplugged
        // mid-animation (see `NSWindow.fadeContent`).
        win.animationBehavior = .none
        win.makeKeyAndOrderFront(nil)

        NSApp.activate(ignoringOtherApps: true)
        win.makeKey()

        self.window = win

        Logger.app.info("Settings window opened")
    }
}

// MARK: - Settings Tab

enum SettingsTab: Int, CaseIterable, Identifiable {
    case general, appearance, indicators, widgets, gestures, plugins

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .general: "General"
        case .appearance: "Appearance"
        case .indicators: "Indicators"
        case .widgets: "Widgets"
        case .gestures: "Behavior"
        case .plugins: "Plugins"
        }
    }

    var icon: String {
        switch self {
        case .general: "gearshape"
        case .appearance: "paintbrush"
        case .indicators: "rays"
        case .widgets: "square.grid.2x2"
        case .gestures: "hand.draw"
        case .plugins: "puzzlepiece.extension"
        }
    }

}

// MARK: - Settings Root View

struct SettingsRootView: View {

    var onClose: () -> Void = {}
    @State private var selectedTab = SettingsTab.general

    var body: some View {
        VStack(spacing: 0) {
            tabBar
                .padding(.top, 8)
                .padding(.bottom, 4)

            Divider()

            Group {
                switch selectedTab {
                case .general:    GeneralSettingsView()
                case .appearance: AppearanceSettingsView()
                case .indicators: IndicatorSettingsView()
                case .widgets:    WidgetSettingsView()
                case .gestures:   GestureSettingsView()
                case .plugins:    PluginGalleryView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 480, minHeight: 360)
    }

    // MARK: - Tab Bar

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(SettingsTab.allCases) { tab in
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 16))
                            .frame(height: 18)
                        Text(tab.label)
                            .font(.system(size: 10))
                    }
                    .foregroundStyle(selectedTab == tab ? .primary : .secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(selectedTab == tab ? Color.accentColor.opacity(0.1) : .clear)
                            .padding(.horizontal, 2)
                    )
                }
                .buttonStyle(.plain)
                .keyboardShortcut(KeyEquivalent(Character("\(tab.rawValue + 1)")), modifiers: .command)
            }
        }
        .padding(.horizontal, 8)
    }
}

