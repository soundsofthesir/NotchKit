import SwiftUI

struct ColorPickerWidgetView: View {

    @Environment(ColorPickerManager.self) private var manager

    var body: some View {
        VStack(spacing: 4) {
            Button {
                manager.pickColor()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: manager.isPicking ? "target" : "eyedropper")
                        .font(.system(size: 11))
                    Text(manager.isPicking ? "Click anywhere..." : "Pick Color")
                        .font(.system(size: 10, weight: .medium))
                }
                .foregroundStyle(.white.opacity(0.6))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 6).fill(.white.opacity(0.06)))
            }
            .buttonStyle(.plain)

            if manager.history.isEmpty {
                Spacer()
                Text("Colors appear here")
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.25))
                Spacer()
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 3) {
                        ForEach(manager.history) { entry in
                            HStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(Color(red: Double(entry.r)/255, green: Double(entry.g)/255, blue: Double(entry.b)/255))
                                    .frame(width: 16, height: 16)
                                    .overlay(RoundedRectangle(cornerRadius: 3).stroke(.white.opacity(0.2), lineWidth: 0.5))

                                Text(entry.hex)
                                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.8))

                                Text("rgb(\(entry.r),\(entry.g),\(entry.b))")
                                    .font(.system(size: 8, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.3))

                                Spacer()

                                Button {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(entry.hex, forType: .string)
                                } label: {
                                    Image(systemName: "doc.on.doc")
                                        .font(.system(size: 8))
                                        .foregroundStyle(.white.opacity(0.3))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
        }
        .padding(6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
