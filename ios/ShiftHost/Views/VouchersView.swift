import SwiftUI
import UIKit

/// Waardebon scannen of intypen; nieuwe kaart activeren of saldo afboeken.
struct VouchersView: View {
    @EnvironmentObject var state: AppState
    @State private var code = ""
    @State private var found: VoucherFind?
    @State private var amountText = ""
    @State private var chosen: Int?
    @State private var busy = false
    @State private var error: String?
    @State private var done: String?
    @State private var scanning = false
    @State private var confirm = false

    private var slug: String { state.company?.slug ?? "" }
    private let values = [1000, 1500, 2000, 2500, 5000, 7500, 10000]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button { scanning = true } label: {
                        Label("QR-code scannen", systemImage: "qrcode.viewfinder").font(.headline)
                    }
                    HStack {
                        TextField("XXXX-XXXX-XXXX", text: $code)
                            .font(.body.monospaced())
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .onChange(of: code) { v in
                                let f = Self.format(v)
                                if f != v { code = f }
                            }
                            .onSubmit { Task { await find(code) } }
                        Button("Zoeken") { Task { await find(code) } }
                            .disabled(busy || code.count < 14)
                    }
                } footer: {
                    Text("Scan de QR-code op de kaart, of typ de code over.")
                }

                if let d = done {
                    Section { Label(d, systemImage: "checkmark.circle.fill").foregroundStyle(.green) }
                }
                if let e = error {
                    Section { Text(e).foregroundStyle(.red) }
                }
                if let f = found {
                    voucherSection(f)
                }
            }
            .navigationTitle("Waardebonnen")
            .sheet(isPresented: $scanning) {
                ScannerSheet { value in
                    scanning = false
                    Task { await find(value) }
                }
            }
            .alert(confirmTitle, isPresented: $confirm) {
                Button("Annuleren", role: .cancel) {}
                Button(found?.voucher.state == "nieuw" ? "Activeren" : "Afboeken") { Task { await act() } }
            }
        }
    }

    @ViewBuilder
    private func voucherSection(_ f: VoucherFind) -> some View {
        let v = f.voucher
        Section {
            HStack {
                Text(v.code).font(.headline.monospaced())
                Spacer()
                Text(v.stateLabel).font(.caption.bold()).padding(.horizontal, 8).padding(.vertical, 3)
                    .background(stateColor(v.state).opacity(0.15), in: Capsule()).foregroundStyle(stateColor(v.state))
            }
            switch v.state {
            case "nieuw":
                if f.canActivate {
                    Text("Nog niet verkocht. Kies de waarde en activeer de kaart. Daarna is hij \(f.validMonths == 12 ? "1 jaar" : "\(f.validMonths) maanden") geldig.")
                        .font(.callout)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 76))], spacing: 8) {
                        ForEach(values, id: \.self) { c in
                            Button { chosen = c; amountText = "" } label: {
                                Text(Fmt.euro(c).replacingOccurrences(of: ",00", with: "")).bold().frame(maxWidth: .infinity, minHeight: 40)
                            }
                            .buttonStyle(.bordered)
                            .tint(chosen == c ? Color.accentColor : Color.secondary)
                        }
                    }
                    TextField("Ander bedrag (bijv. 35,00)", text: $amountText).keyboardType(.decimalPad)
                        .onChange(of: amountText) { _ in if !amountText.isEmpty { chosen = nil } }
                    Button { confirm = true } label: { Text(amount.map { "Activeren: \(Fmt.euro($0))" } ?? "Kies eerst de waarde").bold().frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent).disabled(amount == nil || busy)
                } else {
                    Text("Deze kaart is nog niet verkocht. Alleen een manager kan hem activeren.").font(.callout)
                }
            case "actief":
                VStack(alignment: .leading, spacing: 2) {
                    Text("Saldo").font(.caption).foregroundStyle(.secondary)
                    Text(Fmt.euro(v.balance)).font(.system(size: 40, weight: .bold, design: .rounded))
                    Text("Geldig t/m \(Fmt.dmy(v.validUntil))").font(.caption).foregroundStyle(.secondary)
                }
                HStack {
                    TextField("Bedrag afboeken", text: $amountText).keyboardType(.decimalPad)
                    Button("Alles") { amountText = String(format: "%.2f", Double(v.balance) / 100).replacingOccurrences(of: ".", with: ",") }
                        .buttonStyle(.bordered)
                }
                if let a = amount, a > v.balance {
                    Text("Er staat maar \(Fmt.euro(v.balance)) op deze bon.").foregroundStyle(.red).font(.callout)
                }
                Button { confirm = true } label: {
                    Text(amount.map { "\(Fmt.euro($0)) afboeken" } ?? "Vul het bedrag in").bold().frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).disabled(amount == nil || (amount ?? 0) > v.balance || busy)
            case "op":
                Text("Het saldo van deze bon is op.").font(.callout)
            case "verlopen":
                Text("Deze bon is verlopen (geldig t/m \(Fmt.dmy(v.validUntil))). Hij kan niet meer worden gebruikt.").foregroundStyle(.red)
            default:
                Text("Deze bon is geblokkeerd. Neem hem niet aan en vraag de manager.").foregroundStyle(.red)
            }
        }
        if !v.moves.isEmpty {
            Section("Laatste mutaties") {
                ForEach(v.moves, id: \.self) { m in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(moveLabel(m.type))
                            Text("\(Fmt.dmy(m.at)) \(String(m.at.suffix(5))) · \(m.by)").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if m.amount != 0 { Text((m.amount > 0 ? "+ " : "− ") + Fmt.euro(abs(m.amount))).monospacedDigit() }
                    }
                }
            }
        }
    }

    private var amount: Int? {
        if let c = chosen, found?.voucher.state == "nieuw" { return c }
        return Fmt.cents(amountText)
    }

    private var confirmTitle: String {
        guard let f = found, let a = amount else { return "" }
        return f.voucher.state == "nieuw" ? "Kaart activeren voor \(Fmt.euro(a))?" : "\(Fmt.euro(a)) afboeken? Daarna staat er \(Fmt.euro(f.voucher.balance - a)) op."
    }

    private func stateColor(_ s: String) -> Color {
        switch s {
        case "actief": return .green
        case "nieuw": return .gray
        case "op": return .blue
        case "verlopen": return .orange
        default: return .red
        }
    }

    private func moveLabel(_ t: String) -> String {
        ["activatie": "Verkocht", "inwisseling": "Ingewisseld", "correctie": "Correctie", "blokkade": "Geblokkeerd", "deblokkade": "Vrijgegeven", "verlenging": "Verlengd"][t] ?? t
    }

    /// Typen: hoofdletters met streepjes; een gescande link laten we zoals hij is.
    static func format(_ v: String) -> String {
        if v.contains("/") || v.contains("=") { return v }
        let c = String(v.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(12))
        var out = ""
        for (i, ch) in c.enumerated() {
            if i > 0 && i % 4 == 0 { out.append("-") }
            out.append(ch)
        }
        return out
    }

    private func find(_ value: String) async {
        let v = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !v.isEmpty else { return }
        busy = true
        error = nil
        done = nil
        defer { busy = false }
        do {
            let r: VoucherFind = try await API.shared.request("POST", "c/\(slug)/vouchers/find", body: ["code": v])
            found = r
            code = r.voucher.code
            amountText = ""
            chosen = nil
        } catch {
            found = nil
            self.error = error.localizedDescription
        }
    }

    private func act() async {
        guard let f = found, let a = amount else { return }
        busy = true
        error = nil
        defer { busy = false }
        let isNew = f.voucher.state == "nieuw"
        do {
            let r: VoucherResponse = try await API.shared.request("POST", "c/\(slug)/vouchers/\(isNew ? "activate" : "redeem")", body: ["id": f.voucher.id, "cents": a])
            found = VoucherFind(voucher: r.voucher, validMonths: f.validMonths, canActivate: f.canActivate)
            amountText = ""
            chosen = nil
            done = isNew ? "Kaart geactiveerd: \(Fmt.euro(r.voucher.balance)), geldig t/m \(Fmt.dmy(r.voucher.validUntil))." : "\(Fmt.euro(a)) afgeboekt. Nieuw saldo: \(Fmt.euro(r.voucher.balance))."
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch {
            self.error = error.localizedDescription
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }
}
