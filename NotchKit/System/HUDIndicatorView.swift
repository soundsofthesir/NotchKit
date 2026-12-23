import SwiftUI

/// Custom volume/brightness indicator that shows briefly in the notch area
/// as a replacement for the macOS system OSD.
struct HUDIndicatorView: View {

    enum IndicatorType {
        case volume(Float, Bool) // value, isMuted
        case brightness(Float)
    }

    let type: IndicatorType

    @AppStorage("nookCornerRadius") private var nookCornerRadius: Double = 20
    @AppStorage("oledMode") private var oledMode: Bool = false
    @AppStorage("shadowEnabled") private var shadowEnabled: Bool = true

    var body: some View {
        let bgOpacity = oledMode ? 1.0 : 0.85
        let radius = min(nookCornerRadius, 20)

        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 18)

            // Progress bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(.white.opacity(0.15))

                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(.white.opacity(0.8))
                        .frame(width: geo.size.width * CGFloat(value))
                }
            }
            .frame(height: 4)

            Text("\(Int(value * 100))%")
                .font(.system(size: 10).monospacedDigit())
                .foregroundStyle(.white.opacity(0.6))
                .frame(width: 32, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(.black.opacity(bgOpacity))
                .shadow(color: .black.opacity(shadowEnabled ? 0.3 : 0), radius: 8)
        )
        .frame(width: 200)
    }

    private var icon: String {
        switch type {
        case .volume(let vol, let muted):
            if muted { return "speaker.slash.fill" }
            switch vol {
            case 0: return "speaker.fill"
            case 0.01..<0.33: return "speaker.wave.1.fill"
            case 0.33..<0.66: return "speaker.wave.2.fill"
            default: return "speaker.wave.3.fill"
            }
        case .brightness(let val):
            return val < 0.5 ? "sun.min" : "sun.max.fill"
        }
    }

    private var value: Float {
        switch type {
        case .volume(let vol, _): return vol
        case .brightness(let val): return val
        }
    }
}
