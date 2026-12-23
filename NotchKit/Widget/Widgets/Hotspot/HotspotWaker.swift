import Foundation

/// Command-line mode of the app binary. It asks an iPhone to switch its
/// Personal Hotspot on over Continuity, as the Wi-Fi menu does, and prints the
/// hotspot password. The hotspot daemon runs it before each join, because an
/// idle iPhone does not broadcast its hotspot and a plain join cannot find it.
///
/// It talks to sharingd through the private Sharing framework. Every lookup is
/// optional, so a macOS release that changes the framework makes this exit 1
/// and the daemon falls back to the password it saved from the last join.
enum HotspotWaker {

    static let flag = "--wake-hotspot"

    private static let frameworkPath = "/System/Library/PrivateFrameworks/Sharing.framework/Sharing"
    private static let timeoutSeconds: TimeInterval = 20

    /// Exits 0 after printing the password, or 1 if the phone did not answer.
    static func run(deviceName: String) -> Never {
        guard dlopen(frameworkPath, RTLD_NOW) != nil,
              let sessionType = NSClassFromString("SFRemoteHotspotSession") as? NSObject.Type
        else { exit(1) }

        let session = sessionType.init()
        let listener = Listener(deviceName: deviceName)
        session.perform(NSSelectorFromString("setDelegate:"), with: listener)
        session.perform(NSSelectorFromString("startBrowsing"))

        // The listener exits the process when the phone answers.
        withExtendedLifetime(listener) {
            RunLoop.current.run(until: Date().addingTimeInterval(timeoutSeconds))
        }
        exit(1)
    }
}

/// The request sharingd accepts on its connection. The reply carries an
/// SFRemoteHotspotInfo with `name`, `password` and `channel`.
@objc private protocol RemoteHotspotConnection {
    @objc(enableHotspotForDevice:withCompletionHandler:)
    func enableHotspot(forDevice device: AnyObject, withCompletionHandler reply: @escaping (AnyObject?, NSError?) -> Void)
}

private final class Listener: NSObject {

    private let deviceName: String
    private var hasAsked = false

    init(deviceName: String) {
        self.deviceName = deviceName
    }

    /// SFRemoteHotspotSession calls this with the nearby devices signed in to
    /// the same Apple ID.
    @objc(session:updatedFoundDevices:)
    func session(_ session: NSObject, updatedFoundDevices devices: [NSObject]) {
        guard !hasAsked,
              let device = devices.first(where: { $0.value(forKey: "deviceName") as? String == deviceName }),
              let connection = session.value(forKey: "connectionProxy")
        else { return }
        hasAsked = true

        unsafeBitCast(connection as AnyObject, to: RemoteHotspotConnection.self)
            .enableHotspot(forDevice: device) { info, _ in
                guard let password = (info as? NSObject)?.value(forKey: "password") as? String,
                      !password.isEmpty
                else { exit(1) }
                print(password)
                exit(0)
            }
    }
}
