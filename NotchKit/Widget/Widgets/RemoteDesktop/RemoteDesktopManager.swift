import AppKit
import Foundation
import Observation
import os

/// Reads connections from Devolutions Remote Desktop Manager's SQLite database
/// and tracks active sessions via the ConnectionLog table.
@Observable
final class RemoteDesktopManager {

    // MARK: - Data Models

    struct RDConnection: Identifiable, Equatable {
        let id: String
        let name: String
        let connectionType: Int
        let typeName: String
        let groupName: String
        var isActive: Bool
    }

    struct RDSession: Identifiable, Equatable {
        let id: String
        let connectionID: String
        let connectionName: String
        let typeName: String
        let hostName: String
        let startTime: Date
    }

    // MARK: - State

    var connections: [RDConnection] = []
    var activeSessions: [RDSession] = []
    var isRDMInstalled = false
    var isLoading = true

    private var refreshTimer: Timer?

    // MARK: - Paths

    private static let dbDirectory = NSHomeDirectory() + "/Library/Application Support/com.devolutions.remotedesktopmanager"
    private static let dbPath = dbDirectory + "/Connections.db"
    private static let rdmBundleID = "com.devolutions.remotedesktopmanager"

    // MARK: - Lifecycle

    func start() {
        detectRDM()
        refresh()
        let interval = UserDefaults.standard.object(forKey: "rdmRefreshInterval") != nil
            ? Double(UserDefaults.standard.integer(forKey: "rdmRefreshInterval")) : 5
        refreshTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    // MARK: - Detection

    private func detectRDM() {
        isRDMInstalled = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.rdmBundleID) != nil
            && FileManager.default.fileExists(atPath: Self.dbPath)
    }

    // MARK: - Refresh

    func refresh() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let dbPath = Self.dbPath
            guard FileManager.default.fileExists(atPath: dbPath) else {
                DispatchQueue.main.async {
                    self.isRDMInstalled = false
                    self.isLoading = false
                }
                return
            }

            // Fetch connections (exclude folders=77 and root=92)
            let connResult = runShell(
                "sqlite3 -separator '|' '\(dbPath)' \"SELECT ID, Name, ConnectionType, GroupName FROM Connections WHERE ConnectionType NOT IN (77, 92) ORDER BY Name COLLATE NOCASE;\"",
                timeout: 5
            )

            // Fetch active sessions
            let sessionResult = runShell(
                "sqlite3 -separator '|' '\(dbPath)' \"SELECT ConnectionID, ConnectionName, ConnectionTypeName, COALESCE(HostName,''), StartDateTime FROM ConnectionLog WHERE EndDateTime IS NULL AND MessageType = 4 ORDER BY StartDateTime DESC;\"",
                timeout: 5
            )

            let activeIDs = Self.parseActiveSessions(sessionResult.output)
            let parsed = Self.parseConnections(connResult.output, activeIDs: Set(activeIDs.map(\.connectionID)))

            DispatchQueue.main.async {
                self.connections = parsed
                self.activeSessions = activeIDs
                self.isRDMInstalled = true
                self.isLoading = false
            }
        }
    }

    // MARK: - Launch

    func launch(_ connection: RDConnection) {
        // Try rdm:// URL scheme first
        if let url = URL(string: "rdm://open?ID=\(connection.id)") {
            NSWorkspace.shared.open(url)
        } else {
            // Fallback: just open RDM
            if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.rdmBundleID) {
                NSWorkspace.shared.openApplication(at: appURL, configuration: .init())
            }
        }
    }

    // MARK: - Parsing

    private static func parseConnections(_ output: String, activeIDs: Set<String>) -> [RDConnection] {
        output.split(separator: "\n", omittingEmptySubsequences: true).compactMap { line in
            let parts = line.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            guard parts.count >= 3 else { return nil }
            let id = parts[0]
            let name = parts[1]
            let type = Int(parts[2]) ?? 0
            let group = parts.count > 3 ? parts[3] : ""

            return RDConnection(
                id: id,
                name: name,
                connectionType: type,
                typeName: connectionTypeName(for: type),
                groupName: group,
                isActive: activeIDs.contains(id)
            )
        }
    }

    private static func parseActiveSessions(_ output: String) -> [RDSession] {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"

        return output.split(separator: "\n", omittingEmptySubsequences: true).compactMap { line in
            let parts = line.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            guard parts.count >= 4 else { return nil }

            return RDSession(
                id: UUID().uuidString,
                connectionID: parts[0],
                connectionName: parts[1],
                typeName: parts[2],
                hostName: parts[3],
                startTime: parts.count > 4 ? (formatter.date(from: parts[4]) ?? Date()) : Date()
            )
        }
    }

    // MARK: - Type Mapping

    static func connectionTypeName(for type: Int) -> String {
        switch type {
        case 1: "RDP"
        case 4: "VNC"
        case 25: "SSH"
        case 96: "SFTP"
        default: "Other"
        }
    }

    static func connectionTypeIcon(for type: Int) -> String {
        switch type {
        case 1: "desktopcomputer"
        case 4: "eye"
        case 25: "terminal"
        case 96: "externaldrive"
        default: "network"
        }
    }

    static func connectionTypeColor(for type: Int) -> String {
        switch type {
        case 1: "blue"
        case 4: "purple"
        case 25: "green"
        case 96: "orange"
        default: "gray"
        }
    }
}
