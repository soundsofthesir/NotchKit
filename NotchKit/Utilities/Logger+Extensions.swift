import Foundation
import os

extension Logger {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.notchkit"

    static let app = Logger(subsystem: subsystem, category: "App")
    static let window = Logger(subsystem: subsystem, category: "Window")
    static let notch = Logger(subsystem: subsystem, category: "Notch")
    static let gesture = Logger(subsystem: subsystem, category: "Gesture")
    static let widget = Logger(subsystem: subsystem, category: "Widget")
    static let media = Logger(subsystem: subsystem, category: "MediaRemote")
    static let calendar = Logger(subsystem: subsystem, category: "Calendar")
    static let clipboard = Logger(subsystem: subsystem, category: "Clipboard")
    static let network = Logger(subsystem: subsystem, category: "Network")
}
