import SwiftUI

/// Temperature, memory and processor in one pill.
@MainActor enum StatsWidget {
    static let info = WidgetInfo(id: "stats", name: "System", symbol: "cpu", right: true, click: { openTarget("/System/Applications/Utilities/Activity Monitor.app") }, face: { AnyView(Face()) })
    private struct Face: View {
        var body: some View {
            let s = SystemStats.shared
            Themed { look in
                HStack(spacing: 14) {
                    if let t = s.temperature { PillLabel("thermometer.medium", "\(t)°C", look.of(.of(t, warning: 75, critical: 85))) }
                    if let m = s.memory { PillLabel("memorychip", String(format: "%.1fG", m.gigabytes), look.of(.of(m.percent, warning: 75, critical: 90))) }
                    PillLabel("cpu", s.cpu.map { "\($0)%" } ?? "–", look.of(.of(s.cpu ?? 0, warning: 75, critical: 90)))
                }
            }
        }
    }
}

@MainActor enum ClockWidgets {
    static let date = WidgetInfo(id: "date", name: "Date", symbol: "calendar", right: true, click: { openTarget("/System/Applications/Calendar.app") }, face: { AnyView(Face(symbol: "calendar", pattern: "dd MMM EEE")) })
    static let time = WidgetInfo(id: "time", name: "Time", symbol: "clock.fill", right: true, click: {}, face: { AnyView(Face(symbol: "clock.fill", pattern: "h:mm a")) })
    private struct Face: View {
        let symbol: String, pattern: String
        var body: some View { TimelineView(.everyMinute) { _ in Themed { PillLabel(symbol, Fmt.date(clock, pattern), $0.icon) } } }
    }
}

@MainActor enum WifiWidget {
    static let info = WidgetInfo(id: "wifi", name: "Wi-Fi", symbol: "wifi", right: true, opened: { NetworkModel.shared.read() }, popup: { AnyView(Card()) }, face: { AnyView(Face()) })
    private struct Face: View {
        var body: some View {
            let w = NetworkModel.shared.wifi
            Themed { look in
                if !w.on { PillLabel("wifi.slash", "Off", .secondary) }
                else if let a = w.address { PillLabel("wifi", w.name ?? a, look.icon) }
                else { PillLabel("wifi.exclamationmark", "No network", look.critical) }
            }
        }
    }
    private struct Card: View { var body: some View { let d = NetworkModel.shared.details; Heading("Wi-Fi"); Divider(); Row("Address", d.address); Row("Router", d.router); Row("DNS", d.dns) } }
}

@MainActor enum BatteryWidget {
    static let info = WidgetInfo(id: "battery", name: "Battery", symbol: "battery.100percent", right: true, shown: { SystemStats.shared.battery != nil }, opened: { SystemStats.shared.readBattery() }, popup: { AnyView(Card()) }, face: { AnyView(Face()) })
    private struct Face: View { var body: some View { if let b = SystemStats.shared.battery { Themed { PillLabel(b.symbol, "\(b.percent)%", b.plugged ? $0.accent : b.low ? $0.critical : $0.icon) } } } }
    private struct Card: View { var body: some View { if let b = SystemStats.shared.battery { Heading("Battery"); Divider(); Row("Charge", "\(b.percent)%"); Row(b.plugged ? "Time to full" : "Time remaining", b.remaining) } } }
}

/// Stands in for the parts of the hidden menu bar that are used most.
@MainActor enum ControlWidget {
    static let info = WidgetInfo(id: "control", name: "Controls", symbol: "slider.horizontal.3", right: true, opened: { Controls.shared.read() }, popup: { AnyView(Card()) }, face: { AnyView(Themed { PillLabel("slider.horizontal.3", nil, $0.icon) }) })
    private struct Card: View {
        var body: some View {
            let c = Controls.shared, wifi = NetworkModel.shared.wifi.on
            Themed { look in
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    Toggle("Wi-Fi", wifi ? "wifi" : "wifi.slash", wifi, look) { NetworkModel.shared.toggle() }
                    Toggle("Bluetooth", "dot.radiowaves.left.and.right", c.bluetooth, look) { c.toggleBluetooth() }
                    Toggle("Dark mode", "moon.fill", c.dark, look) { c.toggleDark() }
                    Toggle("Caffeine", "cup.and.saucer.fill", c.awake, look) { c.setAwake(!c.awake) }
                }
                if let b = c.brightness { Level("Brightness", "sun.max.fill", b, look) { c.setBrightness($0) } }
                if let v = c.volume { Level("Volume", v == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill", v, look) { c.setVolume($0) } }
            }
            .task { while !Task.isCancelled { try? await Task.sleep(for: .seconds(1)); if NSEvent.pressedMouseButtons == 0 { c.read() } } } // the keyboard changes these too
        }
    }
    private struct Toggle: View {
        let name: String, symbol: String, on: Bool, look: Look, action: () -> Void
        init(_ n: String, _ s: String, _ on: Bool, _ l: Look, _ a: @escaping () -> Void) { name = n; symbol = s; self.on = on; look = l; action = a }
        var body: some View {
            Button(action: action) {
                HStack(spacing: 5) { Image(systemName: symbol).frame(width: 18); Text(name).font(.system(size: 12, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8); Spacer(minLength: 0) }
                    .foregroundStyle(on ? look.onHighlight : .primary).padding(.horizontal, 9).frame(height: 38)
                    .background(Capsule().fill(on ? AnyShapeStyle(look.highlight) : AnyShapeStyle(.primary.opacity(0.08)))).contentShape(Capsule())
            }.buttonStyle(.plain).accessibilityValue(on ? "On" : "Off").accessibilityAddTraits(.isToggle)
        }
    }
    private struct Level: View {
        let name: String, symbol: String, value: Double, look: Look, set: @MainActor @Sendable (Double) -> Void
        init(_ n: String, _ s: String, _ v: Double, _ l: Look, _ set: @escaping @MainActor @Sendable (Double) -> Void) { name = n; symbol = s; value = v; look = l; self.set = set }
        var body: some View {
            HStack(spacing: 8) { Image(systemName: symbol).foregroundStyle(look.icon).frame(width: 20).accessibilityHidden(true); Slider(value: Binding(get: { value }, set: set), in: 0...1) { Text(name) }.labelsHidden().tint(look.accent) }.padding(.top, 4)
        }
    }
}
