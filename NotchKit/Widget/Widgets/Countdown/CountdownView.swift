import SwiftUI

struct CountdownView: View {

    @Environment(CountdownManager.self) private var manager
    @State private var showAdd = false
    @State private var newName = ""
    @State private var newDate = Date().addingTimeInterval(86400)

    var body: some View {
        VStack(spacing: 4) {
            if manager.events.isEmpty && !showAdd {
                VStack(spacing: 6) {
                    Image(systemName: "hourglass")
                        .font(.system(size: 20))
                        .foregroundStyle(.white.opacity(0.3))
                    Text("No countdowns")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.4))
                    Button("Add One") { showAdd = true }
                        .font(.system(size: 10))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 4) {
                        ForEach(manager.events) { event in
                            HStack(spacing: 6) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(event.name)
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(.white.opacity(0.9))
                                        .lineLimit(1)
                                    Text(event.targetDate, style: .date)
                                        .font(.system(size: 8))
                                        .foregroundStyle(.white.opacity(0.3))
                                }

                                Spacer()

                                Text(event.remaining)
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(event.isPast ? .red.opacity(0.7) : .green.opacity(0.7))

                                Button { manager.removeEvent(event.id) } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 7))
                                        .foregroundStyle(.white.opacity(0.2))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 4).fill(.white.opacity(0.04)))
                        }

                        if showAdd {
                            addForm
                        } else {
                            Button { showAdd = true } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 9))
                                    .foregroundStyle(.white.opacity(0.3))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(6)
                }
            }
        }
    }

    private var addForm: some View {
        VStack(spacing: 4) {
            TextField("Event name", text: $newName)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 10))
            DatePicker("", selection: $newDate, displayedComponents: .date)
                .labelsHidden()
                .scaleEffect(0.8)
            HStack {
                Button("Cancel") { showAdd = false; newName = "" }
                    .font(.system(size: 9))
                Button("Add") {
                    guard !newName.isEmpty else { return }
                    manager.addEvent(name: newName, date: newDate)
                    newName = ""
                    showAdd = false
                }
                .font(.system(size: 9, weight: .medium))
            }
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 6).fill(.white.opacity(0.06)))
    }
}
