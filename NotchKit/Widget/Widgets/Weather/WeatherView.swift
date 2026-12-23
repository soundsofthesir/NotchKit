import SwiftUI

struct WeatherView: View {

    @Environment(WeatherManager.self) private var manager

    var body: some View {
        Group {
            if let weather = manager.current {
                weatherContent(weather)
            } else if manager.isLoading {
                loadingView
            } else if let error = manager.error {
                errorView(error)
            } else {
                loadingView
            }
        }
        .padding(8)
    }

    @ViewBuilder
    private func weatherContent(_ weather: WeatherManager.WeatherData) -> some View {
        VStack(spacing: 6) {
            // Location
            if !manager.locationName.isEmpty {
                Text(manager.locationName)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
            }

            // Icon + temperature
            HStack(spacing: 8) {
                Image(systemName: weather.conditionIcon)
                    .font(.system(size: 28))
                    .foregroundStyle(.white.opacity(0.8))
                    .symbolRenderingMode(.multicolor)

                VStack(alignment: .leading, spacing: 1) {
                    Text("\(Int(weather.temperature))°")
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)

                    Text("Feels \(Int(weather.apparentTemperature))°")
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.4))
                }
            }

            // Condition
            Text(weather.conditionText)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.6))

            // Details row
            HStack(spacing: 12) {
                Label("\(Int(weather.windSpeed)) km/h", systemImage: "wind")
                Label("\(weather.humidity)%", systemImage: "humidity")
            }
            .font(.system(size: 8))
            .foregroundStyle(.white.opacity(0.35))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var loadingView: some View {
        SkeletonView(rows: 3)
    }

    @ViewBuilder
    private func errorView(_ error: String) -> some View {
        WidgetErrorView(message: error, systemImage: "exclamationmark.icloud", onRetry: { manager.fetchWeather() })
    }
}
