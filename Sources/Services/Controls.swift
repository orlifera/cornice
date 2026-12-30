import AppKit
import AudioToolbox
import IOKit.pwr_mgt
import Observation

@_silgen_name("IOBluetoothPreferenceGetControllerPowerState") private func bluetoothPower() -> Int32
@_silgen_name("IOBluetoothPreferenceSetControllerPowerState") private func setBluetoothPower(_ on: Int32)

@MainActor @Observable final class Controls {
    static let shared = Controls()
    private(set) var awake = false
    private(set) var bluetooth = false
    private(set) var dark = false
    private(set) var volume: Double?
    private(set) var brightness: Double?
    @ObservationIgnored private var hold: IOPMAssertionID = 0

    #if DEBUG
    func sample() { bluetooth = true; dark = false; volume = 0.55; brightness = 0.8 }
    #endif
    func read() {
        guard !sampling else { return }
        bluetooth = bluetoothPower() == 1; dark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        volume = Volume.get(); brightness = Brightness.get()
    }
    func setAwake(_ on: Bool) {
        guard on != awake else { return }
        if on { awake = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), "Cornice: keep the Mac awake" as CFString, &hold) == kIOReturnSuccess }
        else { IOPMAssertionRelease(hold); awake = false }
    }
    func toggleBluetooth() { setBluetoothPower(bluetooth ? 0 : 1); again() }
    func toggleDark() { SkyLight.setDark(!dark); again() }
    func setVolume(_ v: Double) { Volume.set(v); volume = v }
    func setBrightness(_ v: Double) { let v = min(1, max(0, v)); Brightness.set(v); brightness = v }
    private func again() { Task { for _ in 0..<3 { try? await Task.sleep(for: .seconds(0.4)); read() } } }
}

/// The built-in display's brightness, 0 to 1. Nil when there is none that can be set.
enum Brightness {
    private typealias Get = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Set = @convention(c) (CGDirectDisplayID, Float) -> Int32
    private static let library = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY)
    private static func symbol<T>(_ name: String, _: T.Type) -> T? { dlsym(library, name).map { unsafeBitCast($0, to: T.self) } }
    static func get() -> Double? { var v: Float = 0; return symbol("DisplayServicesGetBrightness", Get.self)?(CGMainDisplayID(), &v) == 0 ? Double(v) : nil }
    static func set(_ v: Double) { _ = symbol("DisplayServicesSetBrightness", Set.self)?(CGMainDisplayID(), Float(v)) }
}

/// The volume of the current output, 0 to 1. Nil when the device has none, as with many HDMI screens.
enum Volume {
    private static func address(_ s: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope) -> AudioObjectPropertyAddress { AudioObjectPropertyAddress(mSelector: s, mScope: scope, mElement: kAudioObjectPropertyElementMain) }
    private static var device: AudioDeviceID? {
        var a = address(kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal), d = AudioDeviceID(0), n = UInt32(MemoryLayout<AudioDeviceID>.size)
        return AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &n, &d) == noErr && d != 0 ? d : nil
    }
    static func get() -> Double? {
        guard let d = device else { return nil }
        var a = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyScopeOutput), v = Float32(0), n = UInt32(MemoryLayout<Float32>.size), can = DarwinBoolean(false)
        guard AudioObjectHasProperty(d, &a), AudioObjectIsPropertySettable(d, &a, &can) == noErr, can.boolValue, AudioObjectGetPropertyData(d, &a, 0, nil, &n, &v) == noErr else { return nil }
        return Double(v)
    }
    static func set(_ to: Double) {
        guard let d = device else { return }
        var a = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyScopeOutput), v = Float32(min(1, max(0, to)))
        AudioObjectSetPropertyData(d, &a, 0, nil, UInt32(MemoryLayout<Float32>.size), &v)
        var m = address(kAudioDevicePropertyMute, kAudioDevicePropertyScopeOutput), off = UInt32(0); if AudioObjectHasProperty(d, &m) { AudioObjectSetPropertyData(d, &m, 0, nil, UInt32(MemoryLayout<UInt32>.size), &off) }
    }
}
