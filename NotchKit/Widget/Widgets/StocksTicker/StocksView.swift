import SwiftUI

struct StocksView: View {

    @Environment(StocksManager.self) private var manager

    var body: some View {
        if manager.quotes.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 20))
                    .foregroundStyle(.white.opacity(0.3))
                Text("No symbols")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.4))
                Text("Add tickers in widget settings")
                    .font(.system(size: 8))
                    .foregroundStyle(.white.opacity(0.25))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 3) {
                    ForEach(manager.quotes) { quote in
                        HStack(spacing: 4) {
                            Text(quote.symbol)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white.opacity(0.8))
                                .frame(width: 45, alignment: .leading)

                            Spacer()

                            if quote.price > 0 {
                                Text(String(format: "%.2f", quote.price))
                                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.9))

                                HStack(spacing: 2) {
                                    Image(systemName: quote.change >= 0 ? "arrow.up" : "arrow.down")
                                        .font(.system(size: 6))
                                    Text(String(format: "%.1f%%", abs(quote.changePercent)))
                                        .font(.system(size: 8, weight: .medium, design: .monospaced))
                                }
                                .foregroundStyle(quote.change >= 0 ? .green.opacity(0.7) : .red.opacity(0.7))
                                .frame(width: 50, alignment: .trailing)
                            } else {
                                Text("--")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.3))
                            }
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                    }
                }
                .padding(6)
            }
        }
    }
}
