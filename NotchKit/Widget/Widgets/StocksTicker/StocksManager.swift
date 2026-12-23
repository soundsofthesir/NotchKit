import Foundation
import Observation

@Observable
final class StocksManager {

    struct StockQuote: Identifiable {
        let id: String  // symbol
        let symbol: String
        var price: Double = 0
        var change: Double = 0
        var changePercent: Double = 0
    }

    var quotes: [StockQuote] = []
    var lastUpdated: Date?
    var isLoading = false
    private var refreshTimer: Timer?

    func start() {
        loadSymbols()
        refresh()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func loadSymbols() {
        let raw = UserDefaults.standard.string(forKey: "stockSymbols") ?? "AAPL,GOOGL,MSFT"
        quotes = raw.components(separatedBy: ",")
            .map { $0.trimmingCharacters(in: .whitespaces).uppercased() }
            .filter { !$0.isEmpty }
            .map { StockQuote(id: $0, symbol: $0) }
    }

    func refresh() {
        guard !isLoading, !quotes.isEmpty else { return }
        isLoading = true

        let symbols = quotes.map(\.symbol)
        DispatchQueue.global(qos: .utility).async { [weak self] in
            var updated: [StockQuote] = []
            for symbol in symbols {
                var quote = StockQuote(id: symbol, symbol: symbol)
                // Use Yahoo Finance API (no key required for basic quotes)
                let encoded = symbol.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? symbol
                let url = "https://query1.finance.yahoo.com/v8/finance/chart/\(encoded)?interval=1d&range=1d"
                let result = runShell(
                    "curl -s --connect-timeout 5 \(shellEscape(url)) 2>/dev/null",
                    timeout: 10
                )
                if let data = result.output.data(using: .utf8),
                   let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let chart = (json["chart"] as? [String: Any])?["result"] as? [[String: Any]],
                   let meta = chart.first?["meta"] as? [String: Any] {
                    quote.price = meta["regularMarketPrice"] as? Double ?? 0
                    let prev = meta["previousClose"] as? Double ?? quote.price
                    if prev > 0 {
                        quote.change = quote.price - prev
                        quote.changePercent = (quote.change / prev) * 100
                    }
                }
                updated.append(quote)
            }

            DispatchQueue.main.async {
                self?.quotes = updated
                self?.lastUpdated = Date()
                self?.isLoading = false
            }
        }
    }
}
