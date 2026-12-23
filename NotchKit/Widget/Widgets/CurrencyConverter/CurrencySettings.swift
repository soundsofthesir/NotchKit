import SwiftUI

struct CurrencySettings: View {

    let manager: CurrencyManager
    @AppStorage("currencyPairs") private var pairs: String = "USD/GBP,EUR/GBP,USD/EUR"
    @State private var fromSearch: String = ""
    @State private var toSearch: String = ""
    @State private var selectedFrom: String = ""

    private var pairList: [String] {
        pairs.components(separatedBy: ",").filter { !$0.isEmpty }
    }

    var body: some View {
        Form {
            Section("Active Pairs") {
                if pairList.isEmpty {
                    Text("No currency pairs added yet.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                ForEach(pairList, id: \.self) { pair in
                    HStack {
                        Text(pair)
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                        if let info = describePair(pair) {
                            Text(info)
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            removePair(pair)
                        } label: {
                            Image(systemName: "minus.circle")
                                .foregroundStyle(.red.opacity(0.6))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Section("Add Pair") {
                if selectedFrom.isEmpty {
                    // Step 1: pick FROM currency
                    TextField("Search FROM currency...", text: $fromSearch)
                        .textFieldStyle(.roundedBorder)

                    let filtered = filteredCurrencies(fromSearch)
                    if !filtered.isEmpty {
                        ScrollView {
                            VStack(spacing: 0) {
                                ForEach(filtered.prefix(10), id: \.code) { c in
                                    Button {
                                        selectedFrom = c.code
                                        fromSearch = ""
                                    } label: {
                                        currencyRow(c, trailing: "arrow.right")
                                    }
                                    .buttonStyle(.plain)
                                    Divider()
                                }
                            }
                        }
                        .frame(maxHeight: 180)
                    } else if !fromSearch.isEmpty {
                        Text("No matching currencies")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    // Step 2: pick TO currency
                    HStack {
                        Text("From: \(selectedFrom)")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                        Spacer()
                        Button("Change") { selectedFrom = "" }
                            .font(.system(size: 10))
                    }

                    TextField("Search TO currency...", text: $toSearch)
                        .textFieldStyle(.roundedBorder)

                    let filtered = filteredCurrencies(toSearch).filter { $0.code != selectedFrom }
                    if !filtered.isEmpty {
                        ScrollView {
                            VStack(spacing: 0) {
                                ForEach(filtered.prefix(10), id: \.code) { c in
                                    Button {
                                        addPair("\(selectedFrom)/\(c.code)")
                                    } label: {
                                        currencyRow(c, trailing: "plus.circle")
                                    }
                                    .buttonStyle(.plain)
                                    Divider()
                                }
                            }
                        }
                        .frame(maxHeight: 180)
                    } else if !toSearch.isEmpty {
                        Text("No matching currencies")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Text("Rates update every 5 minutes via frankfurter.app.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Currency Row

    private func currencyRow(_ c: CurrencyInfo, trailing: String) -> some View {
        HStack {
            Text(c.code)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(.primary)
                .frame(width: 36, alignment: .leading)
            Text(c.name)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Spacer()
            Image(systemName: trailing)
                .foregroundStyle(Color.accentColor)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 2)
        .contentShape(Rectangle())
    }

    // MARK: - Helpers

    private func filteredCurrencies(_ query: String) -> [CurrencyInfo] {
        guard !query.isEmpty else { return Self.currencies }
        let q = query.lowercased()
        return Self.currencies.filter {
            $0.code.lowercased().contains(q) || $0.name.lowercased().contains(q)
        }
    }

    private func describePair(_ pair: String) -> String? {
        let parts = pair.split(separator: "/")
        guard parts.count == 2 else { return nil }
        let from = Self.currencies.first { $0.code == String(parts[0]) }?.name ?? ""
        let to = Self.currencies.first { $0.code == String(parts[1]) }?.name ?? ""
        guard !from.isEmpty || !to.isEmpty else { return nil }
        return "\(from) → \(to)"
    }

    private func addPair(_ pair: String) {
        var list = pairList
        guard !list.contains(pair) else { return }
        list.append(pair)
        pairs = list.joined(separator: ",")
        selectedFrom = ""
        toSearch = ""
        manager.loadPairs()
        manager.refresh()
    }

    private func removePair(_ pair: String) {
        var list = pairList
        list.removeAll { $0 == pair }
        pairs = list.joined(separator: ",")
        manager.loadPairs()
    }

    // MARK: - Currency Data

    struct CurrencyInfo {
        let code: String
        let name: String
    }

    // Matches frankfurter.dev/v1/currencies exactly
    static let currencies: [CurrencyInfo] = [
        CurrencyInfo(code: "AUD", name: "Australian Dollar"),
        CurrencyInfo(code: "BRL", name: "Brazilian Real"),
        CurrencyInfo(code: "CAD", name: "Canadian Dollar"),
        CurrencyInfo(code: "CHF", name: "Swiss Franc"),
        CurrencyInfo(code: "CNY", name: "Chinese Renminbi Yuan"),
        CurrencyInfo(code: "CZK", name: "Czech Koruna"),
        CurrencyInfo(code: "DKK", name: "Danish Krone"),
        CurrencyInfo(code: "EUR", name: "Euro"),
        CurrencyInfo(code: "GBP", name: "British Pound"),
        CurrencyInfo(code: "HKD", name: "Hong Kong Dollar"),
        CurrencyInfo(code: "HUF", name: "Hungarian Forint"),
        CurrencyInfo(code: "IDR", name: "Indonesian Rupiah"),
        CurrencyInfo(code: "ILS", name: "Israeli New Shekel"),
        CurrencyInfo(code: "INR", name: "Indian Rupee"),
        CurrencyInfo(code: "ISK", name: "Icelandic Krona"),
        CurrencyInfo(code: "JPY", name: "Japanese Yen"),
        CurrencyInfo(code: "KRW", name: "South Korean Won"),
        CurrencyInfo(code: "MXN", name: "Mexican Peso"),
        CurrencyInfo(code: "MYR", name: "Malaysian Ringgit"),
        CurrencyInfo(code: "NOK", name: "Norwegian Krone"),
        CurrencyInfo(code: "NZD", name: "New Zealand Dollar"),
        CurrencyInfo(code: "PHP", name: "Philippine Peso"),
        CurrencyInfo(code: "PLN", name: "Polish Zloty"),
        CurrencyInfo(code: "RON", name: "Romanian Leu"),
        CurrencyInfo(code: "SEK", name: "Swedish Krona"),
        CurrencyInfo(code: "SGD", name: "Singapore Dollar"),
        CurrencyInfo(code: "THB", name: "Thai Baht"),
        CurrencyInfo(code: "TRY", name: "Turkish Lira"),
        CurrencyInfo(code: "USD", name: "United States Dollar"),
        CurrencyInfo(code: "ZAR", name: "South African Rand"),
    ]
}
