import SwiftUI

/// Scrollable clipboard history list with search.
struct ClipboardListView: View {

    @Environment(ClipboardManager.self) private var manager
    @State private var searchText = ""

    var body: some View {
        VStack(spacing: 6) {
            // Search bar
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.3))
                TextField("Search...", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 10))
                    .foregroundStyle(.white)

                if !searchText.isEmpty {
                    Button(action: { searchText = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.3))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(.white.opacity(0.08))
            )
            .padding(.horizontal, 8)

            // Items list
            if filteredItems.isEmpty {
                emptyState
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 1) {
                        ForEach(filteredItems, id: \.id) { item in
                            ClipboardItemRow(
                                item: item,
                                onCopy: { manager.copyToClipboard(item) },
                                onPin: { manager.togglePin(item) },
                                onDelete: { manager.delete(item) }
                            )
                        }
                    }
                }
            }
        }
        .padding(.vertical, 6)
    }

    // MARK: - Filtering

    private var filteredItems: [ClipboardItem] {
        guard !searchText.isEmpty else { return manager.items }
        let query = searchText.lowercased()
        return manager.items.filter { item in
            item.decryptedText?.lowercased().contains(query) ?? false
        }
    }

    // MARK: - Empty State

    @ViewBuilder
    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "doc.on.clipboard")
                .font(.system(size: 20))
                .foregroundStyle(.white.opacity(0.3))
            Text(searchText.isEmpty ? "Clipboard empty" : "No matches")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.4))
            if searchText.isEmpty {
                Text("Copy something to get started")
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.4))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
