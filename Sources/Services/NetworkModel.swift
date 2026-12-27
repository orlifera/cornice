import CoreWLAN
import Network
import Observation
import SystemConfiguration

@MainActor @Observable final class NetworkModel {
    static let shared = NetworkModel()
    struct Wifi: Equatable { var on = false, name: String?, address: String? }
    struct Details: Equatable { var address = "none", router = "none", dns = "none" }
    private(set) var wifi = Wifi()
    private(set) var details = Details()
    /// Counts network changes, for whoever needs to look again.
    @ObservationIgnored var onChange: [() -> Void] = []
    @ObservationIgnored private let monitor = NWPathMonitor()
    @ObservationIgnored private var device: CWInterface? { CWWiFiClient.shared().interface() }

    func start() {
        read(); every(30) { [weak self] in self?.read() }; onWake { [weak self] in self?.read() }
        monitor.pathUpdateHandler = { _ in MainActor.assumeIsolated { let m = NetworkModel.shared; m.read(); m.onChange.forEach { $0() } } }
        monitor.start(queue: .main)
    }
    #if DEBUG
    func sample() { wifi = Wifi(on: true, name: "Studio", address: "10.0.0.12"); details = Details(address: "10.0.0.12", router: "10.0.0.1", dns: "10.0.0.1") }
    #endif
    func read() {
        guard !sampling else { return }
        let d = device
        // The name stays empty unless the app has Location access, so the address is shown instead.
        let w = Wifi(on: d?.powerOn() ?? false, name: d?.ssid(), address: d?.interfaceName.flatMap(Self.address)); if w != wifi { wifi = w }
        func value(_ key: String) -> [String: Any]? { SCDynamicStoreCopyValue(nil, key as CFString) as? [String: Any] }
        let x = Details(address: w.address ?? "none", router: value("State:/Network/Global/IPv4")?["Router"] as? String ?? "none", dns: (value("State:/Network/Global/DNS")?["ServerAddresses"] as? [String])?.first ?? "none")
        if x != details { details = x }
    }
    func toggle() {
        try? device?.setPower(!wifi.on)
        Task { for _ in 0..<4 { try? await Task.sleep(for: .seconds(0.5)); read() } }
    }
    private static func address(_ name: String) -> String? {
        var first: UnsafeMutablePointer<ifaddrs>?; guard getifaddrs(&first) == 0 else { return nil }; defer { freeifaddrs(first) }
        for p in sequence(first: first, next: { $0?.pointee.ifa_next }) {
            guard let i = p?.pointee, let a = i.ifa_addr, a.pointee.sa_family == UInt8(AF_INET), String(cString: i.ifa_name) == name else { continue }
            var b = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(a, socklen_t(a.pointee.sa_len), &b, socklen_t(b.count), nil, 0, NI_NUMERICHOST) == 0 { return String(cString: b) }
        }
        return nil
    }
}
