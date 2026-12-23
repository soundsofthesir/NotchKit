import SwiftUI

struct StocksSettings: View {

    let manager: StocksManager
    @AppStorage("stockSymbols") private var symbols: String = "AAPL,GOOGL,MSFT"
    @State private var newSymbol: String = ""

    private var symbolList: [String] {
        symbols.components(separatedBy: ",").filter { !$0.isEmpty }
    }

    var body: some View {
        Form {
            Section("Tickers") {
                ForEach(symbolList, id: \.self) { sym in
                    HStack {
                        Text(sym)
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                        Spacer()
                        Button {
                            var list = symbolList
                            list.removeAll { $0 == sym }
                            symbols = list.joined(separator: ",")
                            manager.loadSymbols()
                        } label: {
                            Image(systemName: "minus.circle")
                                .foregroundStyle(.red.opacity(0.6))
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack {
                    TextField("e.g. TSLA", text: $newSymbol)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11, design: .monospaced))
                    Button("Add") {
                        guard !newSymbol.isEmpty else { return }
                        var list = symbolList
                        list.append(newSymbol.uppercased())
                        symbols = list.joined(separator: ",")
                        newSymbol = ""
                        manager.loadSymbols()
                        manager.refresh()
                    }
                    .disabled(newSymbol.isEmpty)
                }

                Text("Use stock ticker symbols (e.g. AAPL, GOOGL, BTC-USD for crypto).\nPrices update every 60 seconds during market hours.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
