import ServiceManagement
import SwiftUI

@MainActor enum SettingsWindow {
    private static var window: NSWindow?
    static func make() -> NSWindow {
        let w = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 460, height: 600), styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        w.title = "Cornice"; w.isReleasedWhenClosed = false; w.contentView = NSHostingView(rootView: SettingsView()); w.center(); return w
    }
    static func show() {
        if window == nil { window = make() }
        NSApp.activate(); window?.makeKeyAndOrderFront(nil)
    }
}

private struct SettingsView: View {
    @State private var login = SMAppService.mainApp.status == .enabled
    @State private var problem: String?
    @State private var allowed = Keys.allowed
    @State private var org = store.state.githubOrg
    @State private var lat = store.state.place.map { "\($0.lat)" } ?? ""
    @State private var lon = store.state.place.map { "\($0.lon)" } ?? ""
    @State private var town = store.state.place?.name ?? ""

    var body: some View {
        Form {
            Section("General") {
                Toggle("Open at login", isOn: Binding(get: { login }, set: setLogin))
                if let problem { Text(problem).foregroundStyle(.red) }
                Picker("Theme", selection: Binding(get: { store.state.theme }, set: { t in store.update { $0.theme = t } })) {
                    Text("Follow the wallpaper").tag("auto"); Text("Follow Tavolozza").tag(Palette.tavolozza); ForEach(Palette.names, id: \.self) { Text(themeTitle($0)).tag($0) }
                }
                if !allowed { LabeledContent("Switching Spaces and the Apple menu need Accessibility access") { Button("Allow…") { Keys.ask() } } }
            }
            Section("Widgets") {
                ForEach(Widgets.all) { w in
                    Toggle(isOn: Binding(get: { !store.state.hidden.contains(w.id) }, set: { on in store.update { $0.hidden.removeAll { $0 == w.id }; if !on { $0.hidden.append(w.id) } } })) { Label(w.name, systemImage: w.symbol) }
                }
            }
            Section {
                TextField("GitHub organisation", text: $org).onSubmit(saveOrg)
                if !org.isEmpty, !GitHub.valid(org) { Text("That is not a GitHub organisation name.").foregroundStyle(.red) }
            } footer: { Text("Counts its open pull requests, using your GitHub CLI login.") }
            Section {
                TextField("Latitude", text: $lat).onSubmit(savePlace); TextField("Longitude", text: $lon).onSubmit(savePlace); TextField("Name", text: $town).onSubmit(savePlace)
            } header: { Text("Weather location") } footer: { Text("Leave empty to find it from your network address, with ipinfo.io.") }
            Button("Save") { saveOrg(); savePlace() }
        }
        .formStyle(.grouped)
        .task { while !Task.isCancelled { allowed = Keys.allowed; try? await Task.sleep(for: .seconds(1)) } }
    }
    private func saveOrg() { let o = org.trimmingCharacters(in: .whitespaces); org = o; if o.isEmpty || GitHub.valid(o) { store.update { $0.githubOrg = o } } }
    private func savePlace() {
        if lat.isEmpty, lon.isEmpty { store.update { $0.place = nil } }
        else if let a = Double(lat), let o = Double(lon), abs(a) <= 90, abs(o) <= 180 { store.update { $0.place = Place(lat: a, lon: o, name: town.isEmpty ? nil : town) } }
    }
    private func setLogin(_ on: Bool) {
        do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }; problem = nil } catch { problem = error.localizedDescription }
        login = SMAppService.mainApp.status == .enabled
    }
}
