import Foundation
import Observation

@Observable
final class CurrencyManager {

    struct Rate: Identifiable {
        var id: String { "\(from)\(to)" }
        var from: String
        var to: String
        var rate: Double = 0
    }

    var rates: [Rate] = []
    var lastUpdated: Date?
    var isLoading = false
    private var refreshTimer: Timer?

    func start() {
        loadPairs()
        refresh()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func swapPair(at index: Int) {
        guard rates.indices.contains(index) else { return }
        let old = rates[index]
        rates[index].from = old.to
        rates[index].to = old.from
        // Invert rate immediately for instant feedback
        if old.rate > 0 { rates[index].rate = 1.0 / old.rate }
        persistPairs()
        refresh()
    }

    private func persistPairs() {
        let raw = rates.map { "\($0.from)/\($0.to)" }.joined(separator: ",")
        UserDefaults.standard.set(raw, forKey: "currencyPairs")
    }

    func loadPairs() {
        let raw = UserDefaults.standard.string(forKey: "currencyPairs") ?? "USD/GBP,EUR/GBP,USD/EUR"
        rates = raw.components(separatedBy: ",").compactMap { pair in
            let parts = pair.trimmingCharacters(in: .whitespaces).split(separator: "/")
            guard parts.count == 2 else { return nil }
            return Rate(from: String(parts[0]).uppercased(), to: String(parts[1]).uppercased())
        }
    }

    func refresh() {
        guard !isLoading, !rates.isEmpty else { return }
        isLoading = true

        // Collect unique base currencies to minimize API calls
        let bases = Set(rates.map(\.from))

        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self else { return }
            var rateMap: [String: [String: Double]] = [:]

            for base in bases {
                // frankfurter.app is free, no API key required
                let targets = self.rates.filter { $0.from == base }.map(\.to).joined(separator: ",")
                let safeBase = base.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? base
                let safeTargets = targets.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? targets
                let result = runShell(
                    "curl -s --connect-timeout 5 \(shellEscape("https://api.frankfurter.dev/v1/latest?from=\(safeBase)&to=\(safeTargets)")) 2>/dev/null",
                    timeout: 10
                )
                if let data = result.output.data(using: .utf8),
                   let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let rates = json["rates"] as? [String: Double] {
                    rateMap[base] = rates
                }
            }

            var updated = self.rates
            for i in updated.indices {
                if let rate = rateMap[updated[i].from]?[updated[i].to] {
                    updated[i].rate = rate
                }
            }

            DispatchQueue.main.async {
                self.rates = updated
                self.lastUpdated = Date()
                self.isLoading = false
            }
        }
    }
}
