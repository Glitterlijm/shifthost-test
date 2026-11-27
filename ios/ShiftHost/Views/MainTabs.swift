import SwiftUI

struct MainTabs: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        TabView {
            if state.company?.can("res_view") == true {
                ReservationsView()
                    .tabItem { Label("Reserveringen", systemImage: "calendar") }
            }
            if state.company?.can("vouchers_view") == true {
                VouchersView()
                    .tabItem { Label("Waardebonnen", systemImage: "gift") }
            }
            SettingsView()
                .tabItem { Label("Instellingen", systemImage: "gearshape") }
        }
        .id(state.company?.slug)      // ander bedrijf: alles opnieuw laden
    }
}

struct SettingsView: View {
    @EnvironmentObject var state: AppState
    @State private var confirmLogout = false

    var body: some View {
        NavigationStack {
            Form {
                if let me = state.me {
                    Section("Account") {
                        LabeledContent("Naam", value: me.user.name)
                        LabeledContent("E-mail", value: me.user.email)
                    }
                    Section("Bedrijf") {
                        if me.companies.count > 1 {
                            Picker("Bedrijf", selection: Binding(get: { state.company?.slug ?? "" }, set: { slug in
                                if let c = me.companies.first(where: { $0.slug == slug }) { state.choose(c) }
                            })) {
                                ForEach(me.companies) { c in Text(c.name).tag(c.slug) }
                            }
                        } else {
                            Text(state.company?.name ?? "")
                        }
                    }
                }
                Section {
                    LabeledContent("Server", value: API.shared.server)
                    LabeledContent("Versie", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                }
                Section {
                    Button("Uitloggen", role: .destructive) { confirmLogout = true }
                } footer: {
                    Text("Telefoon kwijt? Log in het ShiftHost-paneel uit via je naam rechtsboven → Mijn app-apparaten.")
                }
            }
            .navigationTitle("Instellingen")
            .confirmationDialog("Uitloggen op dit apparaat?", isPresented: $confirmLogout, titleVisibility: .visible) {
                Button("Uitloggen", role: .destructive) { Task { await state.logout() } }
            }
        }
    }
}
