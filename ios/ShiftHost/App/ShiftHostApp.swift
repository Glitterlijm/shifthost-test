import SwiftUI

@main
struct ShiftHostApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(state)
        }
    }
}

/// Bepaalt welk scherm je ziet: inloggen, bedrijf kiezen of de app zelf.
struct RootView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Group {
            if !state.loggedIn {
                LoginView()
            } else if state.me == nil {
                VStack(spacing: 16) {
                    ProgressView()
                    Text("ShiftHost wordt geladen…").foregroundStyle(.secondary)
                    if let e = state.loadError {
                        Text(e).multilineTextAlignment(.center).foregroundStyle(.red).padding(.horizontal)
                        Button("Opnieuw proberen") { Task { await state.loadMe() } }
                        Button("Uitloggen", role: .destructive) { state.logoutLocal() }
                    }
                }
                .task { await state.loadMe() }
            } else if state.company == nil {
                CompanyPicker()
            } else {
                MainTabs()
            }
        }
    }
}
