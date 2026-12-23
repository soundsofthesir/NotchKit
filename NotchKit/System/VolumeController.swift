import CoreAudio
import Observation
import os

/// Monitors and controls system volume via CoreAudio.
@Observable
final class VolumeController {

    var volume: Float = 0  // 0.0 to 1.0
    var isMuted: Bool = false

    private var defaultDeviceID: AudioDeviceID = kAudioObjectUnknown
    private var listenerBlock: AudioObjectPropertyListenerBlock?

    // MARK: - Lifecycle

    func start() {
        defaultDeviceID = getDefaultOutputDevice()
        guard defaultDeviceID != kAudioObjectUnknown else {
            Logger.app.warning("No default audio output device")
            return
        }

        volume = getVolume()
        isMuted = getMute()

        // Listen for volume changes
        var volumeAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )

        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            DispatchQueue.main.async {
                self?.volume = self?.getVolume() ?? 0
                self?.isMuted = self?.getMute() ?? false
            }
        }
        self.listenerBlock = block

        AudioObjectAddPropertyListenerBlock(defaultDeviceID, &volumeAddress, .main, block)
        Logger.app.info("VolumeController started (volume: \(self.volume))")
    }

    func stop() {
        guard defaultDeviceID != kAudioObjectUnknown, let block = listenerBlock else { return }
        var volumeAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectRemovePropertyListenerBlock(defaultDeviceID, &volumeAddress, .main, block)
    }

    // MARK: - Read

    private func getVolume() -> Float {
        var volume: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectGetPropertyData(defaultDeviceID, &address, 0, nil, &size, &volume)
        return volume
    }

    private func getMute() -> Bool {
        var mute: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectGetPropertyData(defaultDeviceID, &address, 0, nil, &size, &mute)
        return mute != 0
    }

    private func getDefaultOutputDevice() -> AudioDeviceID {
        var deviceID: AudioDeviceID = kAudioObjectUnknown
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &deviceID)
        return deviceID
    }

    // MARK: - Display

    var volumePercent: Int { Int(volume * 100) }

    var volumeIcon: String {
        if isMuted { return "speaker.slash.fill" }
        switch volume {
        case 0: return "speaker.fill"
        case 0.01..<0.33: return "speaker.wave.1.fill"
        case 0.33..<0.66: return "speaker.wave.2.fill"
        default: return "speaker.wave.3.fill"
        }
    }
}
