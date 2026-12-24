import AudioToolbox
import CoreAudio
import CoreGraphics
import Foundation

/// Volume de la sortie audio actuelle (API publique CoreAudio).
enum Volume {
    private static func outputDevice() -> AudioObjectID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var device = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device)
        return status == noErr && device != kAudioObjectUnknown ? device : nil
    }

    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain)
    }

    static func get() -> Float? {
        guard let device = outputDevice() else { return nil }
        var property = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
        var value: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectHasProperty(device, &property),
              AudioObjectGetPropertyData(device, &property, 0, nil, &size, &value) == noErr
        else { return nil }
        return value
    }

    static func set(_ newValue: Float) {
        guard let device = outputDevice() else { return }
        var property = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
        var value: Float32 = newValue
        AudioObjectSetPropertyData(
            device, &property, 0, nil, UInt32(MemoryLayout<Float32>.size), &value)

        // Coupe le son à 0, le rétablit dès qu'on remonte.
        var muteProperty = address(kAudioDevicePropertyMute)
        if AudioObjectHasProperty(device, &muteProperty) {
            var mute: UInt32 = newValue <= 0.001 ? 1 : 0
            AudioObjectSetPropertyData(
                device, &muteProperty, 0, nil, UInt32(MemoryLayout<UInt32>.size), &mute)
        }
    }
}

/// Luminosité de l'écran intégré (framework privé DisplayServices).
enum Brightness {
    private typealias Getter = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Setter = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private static let library = dlopen(
        "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)

    private static let getter: Getter? = {
        guard let library = library,
              let pointer = dlsym(library, "DisplayServicesGetBrightness") else { return nil }
        return unsafeBitCast(pointer, to: Getter.self)
    }()

    private static let setter: Setter? = {
        guard let library = library,
              let pointer = dlsym(library, "DisplayServicesSetBrightness") else { return nil }
        return unsafeBitCast(pointer, to: Setter.self)
    }()

    private static func display() -> CGDirectDisplayID {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        CGGetOnlineDisplayList(16, &ids, &count)
        return ids.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 } ?? CGMainDisplayID()
    }

    static func get() -> Float? {
        guard let getter = getter else { return nil }
        var value: Float = 0
        return getter(display(), &value) == 0 ? value : nil
    }

    static func set(_ value: Float) {
        _ = setter?(display(), value)
    }
}
