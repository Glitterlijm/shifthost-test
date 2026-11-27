import SwiftUI
import UIKit

/// Inloggen: e-mail + wachtwoord, daarna de tweestapscode (authenticator-app, herstelcode of mail).
struct LoginView: View {
    @EnvironmentObject var state: AppState
    @State private var email = ""
    @State private var password = ""
    @State private var server = API.shared.server
    @State private var challenge: LoginStart?
    @State private var code = ""
    @State private var busy = false
    @State private var error: String?
    @FocusState private var codeFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 6) {
                        Text("ShiftHost").font(.largeTitle.bold())
                        Text("Log in met je ShiftHost-account").foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }
                if let ch = challenge {
                    Section {
                        Text(ch.hint).font(.callout)
                        TextField("Code", text: $code)
                            .textContentType(.oneTimeCode)
                            .keyboardType(ch.method == "app" ? .numberPad : .asciiCapable)
                            .font(.title2.monospacedDigit())
                            .focused($codeFocused)
                            .onAppear { codeFocused = true }
                    } header: {
                        Text("Tweestapsverificatie")
                    }
                    Section {
                        Button { Task { await verify() } } label: {
                            HStack { Spacer(); if busy { ProgressView() } else { Text("Bevestigen").bold() }; Spacer() }
                        }
                        .disabled(busy || code.trimmingCharacters(in: .whitespaces).count < 6)
                        Button("Opnieuw beginnen") { challenge = nil; code = ""; error = nil }
                    }
                } else {
                    Section {
                        TextField("E-mailadres", text: $email)
                            .textContentType(.username)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField("Wachtwoord", text: $password)
                            .textContentType(.password)
                    }
                    Section {
                        Button { Task { await start() } } label: {
                            HStack { Spacer(); if busy { ProgressView() } else { Text("Inloggen").bold() }; Spacer() }
                        }
                        .disabled(busy || email.isEmpty || password.isEmpty)
                    }
                    Section {
                        DisclosureGroup("Server") {
                            TextField("https://shifthost.eu/app", text: $server)
                                .keyboardType(.URL)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }
                    } footer: {
                        Text("Nog geen tweestapsverificatie? Log dan eerst één keer in op het ShiftHost-paneel in je browser.")
                    }
                }
                if let e = error {
                    Section { Text(e).foregroundStyle(.red) }
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func start() async {
        busy = true
        error = nil
        defer { busy = false }
        API.shared.server = server.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let r: LoginStart = try await API.shared.request("POST", "login", body: [
                "email": email.trimmingCharacters(in: .whitespaces), "password": password, "device": UIDevice.current.name,
            ])
            password = ""
            challenge = r
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func verify() async {
        guard let ch = challenge else { return }
        busy = true
        error = nil
        defer { busy = false }
        do {
            let r: LoginDone = try await API.shared.request("POST", "login/verify", body: ["challenge": ch.challenge, "code": code])
            state.finishLogin(r)
        } catch {
            self.error = error.localizedDescription
            code = ""
        }
    }
}

/// Bij meerdere bedrijven: kies er één.
struct CompanyPicker: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        NavigationStack {
            List {
                if let me = state.me {
                    if me.companies.isEmpty {
                        Text("Je hebt bij geen enkel bedrijf toegang tot reserveringen of waardebonnen. Vraag de eigenaar om je rechten aan te passen.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(me.companies) { c in
                        Button { state.choose(c) } label: {
                            HStack { Text(c.name).foregroundStyle(.primary); Spacer(); Image(systemName: "chevron.right").foregroundStyle(.tertiary) }
                        }
                    }
                }
                Section {
                    Button("Uitloggen", role: .destructive) { Task { await state.logout() } }
                }
            }
            .navigationTitle("Kies een bedrijf")
        }
    }
}
