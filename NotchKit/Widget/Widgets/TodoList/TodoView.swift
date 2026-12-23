import SwiftUI
import SwiftData

/// To-do list view with add, toggle, and delete functionality.
struct TodoView: View {

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TodoItem.createdAt, order: .reverse) private var items: [TodoItem]
    @State private var newTitle = ""

    var body: some View {
        VStack(spacing: 6) {
            // Add new item
            HStack(spacing: 6) {
                TextField("Add task...", text: $newTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11))
                    .foregroundStyle(.white)
                    .onSubmit { addItem() }

                Button(action: addItem) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.5))
                }
                .buttonStyle(.plain)
                .disabled(newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(.white.opacity(0.08))
            )
            .padding(.horizontal, 8)

            // Items list
            if items.isEmpty {
                emptyState
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 2) {
                        // Incomplete first, then completed
                        ForEach(sortedItems, id: \.id) { item in
                            todoRow(item)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 6)
    }

    private var sortedItems: [TodoItem] {
        items.sorted { a, b in
            if a.isCompleted != b.isCompleted { return !a.isCompleted }
            return a.createdAt > b.createdAt
        }
    }

    @ViewBuilder
    private func todoRow(_ item: TodoItem) -> some View {
        HStack(spacing: 8) {
            Button(action: { toggleItem(item) }) {
                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 14))
                    .foregroundStyle(item.isCompleted ? .green.opacity(0.6) : .white.opacity(0.4))
            }
            .buttonStyle(WidgetButtonStyle())

            Text(item.title)
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(item.isCompleted ? 0.35 : 0.8))
                .strikethrough(item.isCompleted, color: .white.opacity(0.35))
                .lineLimit(2)

            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.title), \(item.isCompleted ? "completed" : "pending")")
        .accessibilityAction(named: item.isCompleted ? "Mark incomplete" : "Mark complete") { toggleItem(item) }
        .contextMenu {
            Button("Delete", role: .destructive) { deleteItem(item) }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 20))
                .foregroundStyle(.white.opacity(0.3))
            Text("All clear")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Actions

    private func addItem() {
        let title = newTitle.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        let item = TodoItem(title: title)
        modelContext.insert(item)
        newTitle = ""
    }

    private func toggleItem(_ item: TodoItem) {
        item.isCompleted.toggle()
        item.completedAt = item.isCompleted ? Date() : nil
    }

    private func deleteItem(_ item: TodoItem) {
        modelContext.delete(item)
    }
}
