import SwiftUI

struct CountdownSettings: View {

    let manager: CountdownManager

    var body: some View {
        Form {
            Section("Events") {
                if manager.events.isEmpty {
                    Text("No countdown events. Add events in the widget.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(manager.events) { event in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(event.name)
                                    .font(.system(size: 12))
                                Text(event.targetDate, style: .date)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(event.remaining)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(event.isPast ? .red : .green)
                            Button {
                                manager.removeEvent(event.id)
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(.red.opacity(0.5))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Text("Add and remove countdown events from the widget in the nook.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
