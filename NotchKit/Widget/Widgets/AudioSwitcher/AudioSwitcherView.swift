import SwiftUI

struct AudioSwitcherView: View {

    @Environment(AudioSwitcherManager.self) private var manager

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 2) {
                let outputs = manager.devices.filter(\.isOutput)
                let inputs = manager.devices.filter { $0.isInput && !$0.isOutput }

                if !outputs.isEmpty {
                    sectionLabel("Output")
                    ForEach(outputs) { device in
                        deviceRow(device, isOutput: true)
                    }
                }

                if !inputs.isEmpty {
                    sectionLabel("Input")
                        .padding(.top, 4)
                    ForEach(inputs) { device in
                        deviceRow(device, isOutput: false)
                    }
                }
            }
            .padding(6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 8, weight: .medium))
            .foregroundStyle(.white.opacity(0.3))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 6)
    }

    private func deviceRow(_ device: AudioSwitcherManager.AudioDevice, isOutput: Bool) -> some View {
        Button {
            if isOutput { manager.setDefaultOutput(device.id) }
            else { manager.setDefaultInput(device.id) }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: device.isDefault ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 9))
                    .foregroundStyle(device.isDefault ? .green : .white.opacity(0.2))

                Text(device.name)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(device.isDefault ? 0.9 : 0.6))
                    .lineLimit(1)

                Spacer()
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(device.isDefault ? .white.opacity(0.06) : .clear)
            )
        }
        .buttonStyle(.plain)
    }
}
