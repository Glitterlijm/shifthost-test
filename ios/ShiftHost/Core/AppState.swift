import SwiftUI

/// Wie is er ingelogd, en in welk bedrijf werken we.
@MainActor
final class AppState: ObservableObject {
    @Published var loggedIn: Bool
    @Published var me: Me?
    @Published var company: CompanyInfo?
    @Published var loadError: String?

    private var observer: NSObjectProtocol?

    init() {
        loggedIn = Keychain.get("token") != nil
        observer = NotificationCenter.default.addObserver(forName: .shLoggedOut, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.logoutLocal() }
        }
    }

    func loadMe() async {
        loadError = nil
        do {
            let m: Me = try await API.shared.request("GET", "me")
            apply(m)
        } catch APIError.loggedOut {
            logoutLocal()
        } catch {
            loadError = error.localizedDescription
        }
    }

    func finishLogin(_ d: LoginDone) {
        Keychain.set("token", d.token)
        loggedIn = true
        apply(Me(user: d.user, companies: d.companies))
    }

    private func apply(_ m: Me) {
        me = m
        let saved = UserDefaults.standard.string(forKey: "company")
        if let c = m.companies.first(where: { $0.slug == saved }) ?? (m.companies.count == 1 ? m.companies.first : nil) {
            company = c
        } else {
            company = nil
        }
    }

    func choose(_ c: CompanyInfo) {
        UserDefaults.standard.set(c.slug, forKey: "company")
        company = c
    }

    func logout() async {
        let _: OKResponse? = try? await API.shared.request("POST", "logout")
        logoutLocal()
    }

    func logoutLocal() {
        Keychain.delete("token")
        me = nil
        company = nil
        loggedIn = false
    }
}
