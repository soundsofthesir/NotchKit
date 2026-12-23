import SwiftUI

/// File tray widget view. Uses NativeDropWrapper (AppKit NSDraggingDestination)
/// instead of SwiftUI's .onDrop which doesn't work in borderless overlay windows.
struct TrayView: View {

    @Environment(TrayManager.self) private var manager
    @State private var isDropTargeted = false

    private let columns = [
        GridItem(.adaptive(minimum: 52, maximum: 60), spacing: 4)
    ]

    var body: some View {
        // NativeDropWrapper: an NSView that implements NSDraggingDestination,
        // with SwiftUI content hosted inside it. File drops go to the NSView,
        // bypassing SwiftUI's broken .onDrop in overlay windows.
        NativeDropWrapper(
            onDrop: { urls in manager.addFiles(urls: urls) },
            isTargeted: $isDropTargeted
        ) {
            ZStack {
                // Drop highlight
                if isDropTargeted {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(.blue.opacity(0.7), lineWidth: 2)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(.blue.opacity(0.1))
                        )
                }

                // Content
                if manager.isEmpty {
                    dropZone
                } else {
                    fileGrid
                }
            }
        }
    }

    // MARK: - File Grid

    @ViewBuilder
    private var fileGrid: some View {
        VStack(spacing: 3) {
            HStack {
                Text("\(manager.fileCount) file\(manager.fileCount == 1 ? "" : "s")")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
                Spacer()

                Button(action: pickFiles) {
                    Image(systemName: "plus")
                        .font(.system(size: 8, weight: .bold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white.opacity(0.5))

                Button("AirDrop") { manager.shareViaAirDrop(manager.files) }
                    .font(.system(size: 8))
                    .buttonStyle(.plain)
                    .foregroundStyle(.blue.opacity(0.6))

                Button("Clear") { manager.clearAll() }
                    .font(.system(size: 8))
                    .buttonStyle(.plain)
                    .foregroundStyle(.white.opacity(0.4))
            }
            .padding(.horizontal, 6)
            .padding(.top, 4)

            ScrollView(.vertical, showsIndicators: false) {
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(manager.files) { file in
                        DraggableFileCell(file: file, manager: manager)
                    }
                }
                .padding(.horizontal, 4)
                .padding(.bottom, 4)
            }
        }
    }

    // MARK: - Empty Drop Zone

    @ViewBuilder
    private var dropZone: some View {
        VStack(spacing: 8) {
            Image(systemName: "tray.and.arrow.down")
                .font(.system(size: 20))
                .foregroundStyle(.white.opacity(isDropTargeted ? 0.7 : 0.25))
                .scaleEffect(isDropTargeted ? 1.15 : 1.0)
                .animation(.easeOut(duration: 0.2), value: isDropTargeted)

            Text("Drop files here")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.4))

            Button(action: pickFiles) {
                HStack(spacing: 4) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 10))
                    Text("Add Files")
                        .font(.system(size: 10, weight: .medium))
                }
                .foregroundStyle(.blue.opacity(0.7))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(.blue.opacity(0.1)))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - File Picker

    private func pickFiles() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.title = "Add Files to Tray"
        panel.level = .floating
        panel.begin { response in
            if response == .OK {
                manager.addFiles(urls: panel.urls)
            }
        }
    }
}

// MARK: - Draggable File Cell

struct DraggableFileCell: View {

    let file: TrayFile
    let manager: TrayManager

    var body: some View {
        VStack(spacing: 1) {
            Image(nsImage: file.icon)
                .resizable()
                .frame(width: 26, height: 26)

            Text(file.name)
                .font(.system(size: 7))
                .foregroundStyle(.white.opacity(0.7))
                .lineLimit(1)
                .frame(width: 48)

            Text(file.fileSizeString)
                .font(.system(size: 6))
                .foregroundStyle(.white.opacity(0.3))
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(.white.opacity(0.04))
        )
        .draggable(file.url) {
            HStack(spacing: 6) {
                Image(nsImage: file.icon)
                    .resizable()
                    .frame(width: 20, height: 20)
                Text(file.name)
                    .font(.system(size: 10))
                    .lineLimit(1)
            }
            .padding(6)
            .background(RoundedRectangle(cornerRadius: 6).fill(.ultraThinMaterial))
        }
        .contextMenu {
            Button("Open") { manager.openFile(file) }
            Button("Reveal in Finder") { manager.revealInFinder(file) }
            Divider()
            Button("AirDrop") { manager.shareViaAirDrop([file]) }
            Divider()
            Button("Remove", role: .destructive) { manager.removeFile(file) }
        }
        .onTapGesture(count: 2) { manager.openFile(file) }
        .accessibilityLabel("\(file.name), \(file.fileSizeString)")
    }
}
