import Foundation
import os

/// Loads Apple's private MediaRemote.framework via dlopen and exposes
/// type-safe Swift function pointers to the now-playing C API.
///
/// This is our clean approach -- no Perl subprocess, no external process.
/// We load the framework directly into our process space.
final class MediaRemoteBridge {

    private static let frameworkPath =
        "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote"

    private var handle: UnsafeMutableRawPointer?

    // Resolved function pointers
    private(set) var getNowPlayingInfo: MRGetNowPlayingInfoFn?
    private(set) var registerForNotifications: MRRegisterNotificationsFn?
    private(set) var unregisterForNotifications: MRUnregisterNotificationsFn?
    private(set) var sendCommand: MRSendCommandFn?
    private(set) var getIsPlaying: MRGetIsPlayingFn?

    var isLoaded: Bool { handle != nil }

    // MARK: - Load / Unload

    enum BridgeError: Error, LocalizedError {
        case dlOpenFailed(String)
        case symbolNotFound(String)

        var errorDescription: String? {
            switch self {
            case .dlOpenFailed(let msg): "dlopen failed: \(msg)"
            case .symbolNotFound(let sym): "Symbol not found: \(sym)"
            }
        }
    }

    func load() throws {
        guard handle == nil else { return }

        guard let h = dlopen(Self.frameworkPath, RTLD_LAZY) else {
            let err = String(cString: dlerror())
            Logger.media.error("dlopen failed: \(err)")
            throw BridgeError.dlOpenFailed(err)
        }
        handle = h

        getNowPlayingInfo = try resolve("MRMediaRemoteGetNowPlayingInfo")
        registerForNotifications = try resolve("MRMediaRemoteRegisterForNowPlayingNotifications")
        unregisterForNotifications = try resolve("MRMediaRemoteUnregisterForNowPlayingNotifications")
        sendCommand = try resolve("MRMediaRemoteSendCommand")
        getIsPlaying = try resolve("MRMediaRemoteGetNowPlayingApplicationIsPlaying")

        Logger.media.info("MediaRemote.framework loaded successfully")
    }

    func unload() {
        if let h = handle {
            dlclose(h)
            handle = nil
        }
        getNowPlayingInfo = nil
        registerForNotifications = nil
        unregisterForNotifications = nil
        sendCommand = nil
        getIsPlaying = nil
    }

    deinit { unload() }

    // MARK: - Symbol Resolution

    private func resolve<T>(_ name: String) throws -> T {
        guard let h = handle else {
            throw BridgeError.dlOpenFailed("Framework not loaded")
        }
        guard let sym = dlsym(h, name) else {
            throw BridgeError.symbolNotFound(name)
        }
        return unsafeBitCast(sym, to: T.self)
    }
}
