import SwiftUI

struct CurrencyView: View {

    @Environment(CurrencyManager.self) private var manager

    var body: some View {
        VStack(spacing: 4) {
            if manager.rates.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "dollarsign.arrow.circlepath")
                        .font(.system(size: 20))
                        .foregroundStyle(.white.opacity(0.3))
                    Text("No pairs configured")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.4))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ForEach(Array(manager.rates.enumerated()), id: \.element.id) { index, rate in
                    Button {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            manager.swapPair(at: index)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            HStack(spacing: 2) {
                                Text(rate.from)
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.6))
                                Image(systemName: "arrow.right.arrow.left")
                                    .font(.system(size: 6))
                                    .foregroundStyle(.white.opacity(0.2))
                                Text(rate.to)
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.4))
                            }

                            Spacer()

                            if rate.rate > 0 {
                                Text(String(format: "%.4f", rate.rate))
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.9))
                            } else {
                                Text("--")
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.3))
                            }
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                if let updated = manager.lastUpdated {
                    Text(updated, style: .relative)
                        .font(.system(size: 7))
                        .foregroundStyle(.white.opacity(0.2))
                }
            }
        }
        .padding(6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
