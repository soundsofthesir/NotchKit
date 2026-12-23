import Foundation
import CoreLocation
import Observation
import os

/// Fetches weather data from Open-Meteo (free, no API key needed).
/// Uses CoreLocation for the user's current coordinates.
@Observable
final class WeatherManager: NSObject, CLLocationManagerDelegate {

    struct WeatherData: Equatable {
        let temperature: Double       // Celsius
        let apparentTemperature: Double
        let weatherCode: Int          // WMO code
        let windSpeed: Double         // km/h
        let humidity: Int
        let isDay: Bool

        var conditionText: String {
            switch weatherCode {
            case 0: "Clear"
            case 1: "Mostly Clear"
            case 2: "Partly Cloudy"
            case 3: "Overcast"
            case 45, 48: "Foggy"
            case 51, 53, 55: "Drizzle"
            case 61, 63, 65: "Rain"
            case 66, 67: "Freezing Rain"
            case 71, 73, 75: "Snow"
            case 77: "Snow Grains"
            case 80, 81, 82: "Showers"
            case 85, 86: "Snow Showers"
            case 95: "Thunderstorm"
            case 96, 99: "Hail"
            default: "Unknown"
            }
        }

        var conditionIcon: String {
            switch weatherCode {
            case 0: isDay ? "sun.max.fill" : "moon.fill"
            case 1: isDay ? "sun.min.fill" : "moon.fill"
            case 2: isDay ? "cloud.sun.fill" : "cloud.moon.fill"
            case 3: "cloud.fill"
            case 45, 48: "cloud.fog.fill"
            case 51, 53, 55: "cloud.drizzle.fill"
            case 61, 63, 65: "cloud.rain.fill"
            case 66, 67: "cloud.sleet.fill"
            case 71, 73, 75, 77: "cloud.snow.fill"
            case 80, 81, 82: "cloud.heavyrain.fill"
            case 85, 86: "cloud.snow.fill"
            case 95, 96, 99: "cloud.bolt.rain.fill"
            default: "questionmark.circle"
            }
        }
    }

    var current: WeatherData?
    var locationName: String = ""
    var lastUpdated: Date?
    var isLoading: Bool = false
    var error: String?

    private let locationManager = CLLocationManager()
    private var lastLocation: CLLocation?
    private var refreshTimer: Timer?

    // MARK: - Lifecycle

    func start() {
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyKilometer

        // Request location permission if not yet determined
        if locationManager.authorizationStatus == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        }
        locationManager.startUpdatingLocation()

        // Refresh every 15 minutes
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 900, repeats: true) { [weak self] _ in
            self?.fetchWeather()
        }
    }

    func stop() {
        locationManager.stopUpdatingLocation()
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    // MARK: - CLLocationManagerDelegate

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        // Only refetch if moved significantly or first fetch
        if lastLocation == nil || location.distance(from: lastLocation!) > 5000 {
            lastLocation = location
            fetchWeather()
            reverseGeocode(location)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Logger.widget.error("Location error: \(error.localizedDescription)")
        self.error = "Location unavailable"
    }

    // MARK: - Fetch

    func fetchWeather() {
        guard let loc = lastLocation else { return }
        isLoading = true
        error = nil

        let lat = loc.coordinate.latitude
        let lon = loc.coordinate.longitude
        let urlString = "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)&current=temperature_2m,apparent_temperature,weather_code,wind_speed_10m,relative_humidity_2m,is_day"

        guard let url = URL(string: urlString) else { return }

        URLSession.shared.dataTask(with: url) { [weak self] data, _, err in
            DispatchQueue.main.async {
                self?.isLoading = false

                if let err {
                    self?.error = err.localizedDescription
                    Logger.widget.error("Weather fetch failed: \(err.localizedDescription)")
                    return
                }

                guard let data,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let current = json["current"] as? [String: Any] else {
                    self?.error = "Parse error"
                    return
                }

                self?.current = WeatherData(
                    temperature: current["temperature_2m"] as? Double ?? 0,
                    apparentTemperature: current["apparent_temperature"] as? Double ?? 0,
                    weatherCode: current["weather_code"] as? Int ?? 0,
                    windSpeed: current["wind_speed_10m"] as? Double ?? 0,
                    humidity: current["relative_humidity_2m"] as? Int ?? 0,
                    isDay: (current["is_day"] as? Int ?? 1) == 1
                )
                self?.lastUpdated = Date()
                Logger.widget.info("Weather updated: \(self?.current?.temperature ?? 0)°C")
            }
        }.resume()
    }

    private func reverseGeocode(_ location: CLLocation) {
        CLGeocoder().reverseGeocodeLocation(location) { [weak self] placemarks, _ in
            if let place = placemarks?.first {
                self?.locationName = place.locality ?? place.administrativeArea ?? ""
            }
        }
    }
}
