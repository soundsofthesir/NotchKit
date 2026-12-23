import SwiftUI
import SwiftData

/// To-Do List widget -- simple task checklist with add, check, delete.
struct TodoWidget: NookWidget {

    let modelContainer: ModelContainer

    var identifier: WidgetIdentifier { .todoList }
    var size: WidgetSize { .small }

    func body(context: WidgetContext) -> some View {
        TodoView()
            .modelContainer(modelContainer)
    }
}
