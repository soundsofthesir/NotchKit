import Foundation

// The hotspot daemon runs this binary with a flag to wake the iPhone's
// hotspot. Any other launch starts the app.
let arguments = CommandLine.arguments
if arguments.count == 3, arguments[1] == HotspotWaker.flag {
    HotspotWaker.run(deviceName: arguments[2])
}

NotchKitApp.main()
