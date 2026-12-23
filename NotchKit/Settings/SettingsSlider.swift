import SwiftUI

/// Standardized slider row used across all settings tabs.
/// Ensures consistent label/value alignment.
struct SettingsSlider: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 1
    var unit: String = ""
    var displayValue: String? = nil
    var onEditingChanged: ((Bool) -> Void)? = nil

    var body: some View {
        HStack {
            Text(label)
                .frame(width: 120, alignment: .leading)
            Slider(value: $value, in: range, step: step,
                   onEditingChanged: onEditingChanged ?? { _ in })
            Text(verbatim: "\(displayValue ?? "\(Int(value))")\(unit)")
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 55, alignment: .trailing)
        }
    }
}
