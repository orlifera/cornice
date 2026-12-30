import Foundation
import IOKit.ps
import Observation

@MainActor @Observable final class SystemStats {
    static let shared = SystemStats()
    private(set) var cpu: Int?
    private(set) var memory: (percent: Int, gigabytes: Double)?
    private(set) var temperature: Int?
    private(set) var battery: Battery?
    @ObservationIgnored private var last: (busy: UInt64, all: UInt64)?
    @ObservationIgnored private let host = mach_host_self()

    func start() {
        readCPU(); readMemory(); readTemperature(); readBattery()
        every(2) { [weak self] in self?.readCPU() }; every(5) { [weak self] in self?.readMemory() }; every(10) { [weak self] in self?.readTemperature() }; every(60) { [weak self] in self?.readBattery() }
        if let s = IOPSNotificationCreateRunLoopSource({ _ in MainActor.assumeIsolated { SystemStats.shared.readBattery() } }, nil)?.takeRetainedValue() { CFRunLoopAddSource(CFRunLoopGetMain(), s, .commonModes) }
    }
    #if DEBUG
    func sample() { cpu = 23; memory = (61, 9.8); temperature = 78; battery = Battery(percent: 64, plugged: false, minutes: 312) }
    #endif
    private func readCPU() {
        var i = host_cpu_load_info(), n = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let ok = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { host_statistics(host, HOST_CPU_LOAD_INFO, $0, &n) } }
        guard ok == KERN_SUCCESS else { return }
        let busy = UInt64(i.cpu_ticks.0) + UInt64(i.cpu_ticks.1) + UInt64(i.cpu_ticks.3), all = busy + UInt64(i.cpu_ticks.2)
        defer { last = (busy, all) }
        // The counters are 32 bit and start over at some point.
        if let last, all > last.all, busy >= last.busy { let v = Int(100 * Double(busy - last.busy) / Double(all - last.all)); if v != cpu { cpu = v } }
    }
    /// Counted like Activity Monitor: app memory, wired and compressed.
    private func readMemory() {
        var s = vm_statistics64(), n = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let ok = withUnsafeMutablePointer(to: &s) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { host_statistics64(host, HOST_VM_INFO64, $0, &n) } }
        guard ok == KERN_SUCCESS else { return }
        var pageable: UInt32 = 0, size = MemoryLayout<UInt32>.size
        if sysctlbyname("vm.page_pageable_internal_count", &pageable, &size, nil, 0) != 0 { pageable = s.internal_page_count }
        let app = max(0, Double(pageable) - Double(s.purgeable_count)), used = (app + Double(s.wire_count) + Double(s.compressor_page_count)) * Double(vm_kernel_page_size)
        let v = (percent: Int(used * 100 / Double(ProcessInfo.processInfo.physicalMemory)), gigabytes: (used / 1_073_741_824 * 10).rounded() / 10)
        if memory == nil || v != memory! { memory = v }
    }
    private func readTemperature() {
        Task { let t = await Task.detached(priority: .utility) { Thermometer.shared.read() }.value.map { Int($0.rounded()) }; if t != temperature { temperature = t } }
    }
    func readBattery() {
        guard !sampling else { return }
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(), let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return }
        let b = list.lazy.compactMap { s -> Battery? in
            guard let d = IOPSGetPowerSourceDescription(blob, s)?.takeUnretainedValue() as? [String: Any], d[kIOPSTypeKey] as? String == kIOPSInternalBatteryType, let c = d[kIOPSCurrentCapacityKey] as? Int, let m = d[kIOPSMaxCapacityKey] as? Int, m > 0 else { return nil }
            let plugged = d[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue, left = d[plugged ? kIOPSTimeToFullChargeKey : kIOPSTimeToEmptyKey] as? Int
            return Battery(percent: 100 * c / m, plugged: plugged, minutes: left.flatMap { $0 > 0 ? $0 : nil })
        }.first
        if b != battery { battery = b }
    }
}

// The temperature sensors of Apple silicon, through IOKit's private event system.
@_silgen_name("IOHIDEventSystemClientCreate") private func hidClient(_ a: CFAllocator?) -> Unmanaged<CFTypeRef>?
@_silgen_name("IOHIDEventSystemClientSetMatching") private func hidMatch(_ c: CFTypeRef, _ m: CFDictionary) -> Int32
@_silgen_name("IOHIDEventSystemClientCopyServices") private func hidServices(_ c: CFTypeRef) -> Unmanaged<CFArray>?
@_silgen_name("IOHIDServiceClientCopyProperty") private func hidProperty(_ s: CFTypeRef, _ k: CFString) -> Unmanaged<CFTypeRef>?
@_silgen_name("IOHIDServiceClientCopyEvent") private func hidEvent(_ s: CFTypeRef, _ type: Int64, _ options: Int32, _ at: Int64) -> Unmanaged<CFTypeRef>?
@_silgen_name("IOHIDEventGetFloatValue") private func hidValue(_ e: CFTypeRef, _ field: Int32) -> Double

/// The average of the processor's own sensors, in degrees Celsius. Nil on a Mac without them.
final class Thermometer: @unchecked Sendable {
    static let shared = Thermometer()
    private let lock = NSLock()
    private var client: CFTypeRef?, sensors: [CFTypeRef] = []
    static func names() -> [(String, Double)] { shared.all().map { ((hidProperty($0, "Product" as CFString)?.takeRetainedValue() as? String) ?? "?", value($0) ?? .nan) } }
    private func all() -> [CFTypeRef] {
        client = hidClient(kCFAllocatorDefault)?.takeRetainedValue(); guard let client else { return [] }
        _ = hidMatch(client, ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary)
        return hidServices(client)?.takeRetainedValue() as? [CFTypeRef] ?? []
    }
    private static func value(_ s: CFTypeRef) -> Double? { hidEvent(s, 15, 0, 0).map { hidValue($0.takeRetainedValue(), 15 << 16) } }
    func read() -> Double? {
        lock.lock(); defer { lock.unlock() }
        if sensors.isEmpty {
            let named = all().map { ($0, hidProperty($0, "Product" as CFString)?.takeRetainedValue() as? String ?? "") }
            let cores = named.filter { $0.1.contains("ACC MTR Temp") }
            sensors = (cores.isEmpty ? named.filter { $0.1.hasPrefix("PMU tdie") } : cores).map(\.0)
        }
        let v = sensors.compactMap(Self.value).filter { $0 > 5 && $0 < 130 }
        return v.isEmpty ? nil : v.reduce(0, +) / Double(v.count)
    }
}
