import SwiftUI

struct HabitView: View {

    @Environment(HabitManager.self) private var manager
    @State private var showAdd = false
    @State private var newName = ""

    var body: some View {
        VStack(spacing: 4) {
            if manager.habits.isEmpty && !showAdd {
                VStack(spacing: 6) {
                    Image(systemName: "flame")
                        .font(.system(size: 20))
                        .foregroundStyle(.white.opacity(0.3))
                    Text("No habits")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.4))
                    Button("Add Habit") { showAdd = true }
                        .font(.system(size: 10))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 3) {
                        ForEach(manager.habits) { habit in
                            HStack(spacing: 8) {
                                Button { manager.toggle(habit.id) } label: {
                                    Image(systemName: habit.isCompletedToday ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 14))
                                        .foregroundStyle(habit.isCompletedToday ? .green : .white.opacity(0.3))
                                }
                                .buttonStyle(.plain)

                                Text(habit.name)
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.white.opacity(habit.isCompletedToday ? 0.5 : 0.9))
                                    .strikethrough(habit.isCompletedToday)
                                    .lineLimit(1)

                                Spacer()

                                if habit.streak > 0 {
                                    HStack(spacing: 2) {
                                        Image(systemName: "flame.fill")
                                            .font(.system(size: 7))
                                            .foregroundStyle(.orange.opacity(0.7))
                                        Text("\(habit.streak)")
                                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                                            .foregroundStyle(.orange.opacity(0.7))
                                    }
                                }

                                Button { manager.removeHabit(habit.id) } label: {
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
                            HStack {
                                TextField("Habit name", text: $newName)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 10))
                                    .onSubmit {
                                        guard !newName.isEmpty else { return }
                                        manager.addHabit(newName)
                                        newName = ""
                                        showAdd = false
                                    }
                                Button {
                                    guard !newName.isEmpty else { return }
                                    manager.addHabit(newName)
                                    newName = ""
                                    showAdd = false
                                } label: {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 9))
                                }
                                .buttonStyle(.plain)
                                .disabled(newName.isEmpty)
                            }
                            .padding(.horizontal, 4)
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
}
