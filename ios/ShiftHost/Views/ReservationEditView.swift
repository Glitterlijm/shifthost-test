import SwiftUI

/// Reservering maken of bewerken.
struct ReservationEditView: View {
    let meta: Meta?
    let existing: Reservation?
    let onSaved: () async -> Void

    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var phone = ""
    @State private var email = ""
    @State private var date = Date()
    @State private var time = Date()
    @State private var guests = 2
    @State private var duration = 120
    @State private var status = "bevestigd"
    @State private var source = "telefoon"
    @State private var categoryId: Int = 0
    @State private var tableIds: Set<Int> = []
    @State private var notes = ""
    @State private var internalNote = ""
    @State private var busy = false
    @State private var error: String?

    private var canEdit: Bool { state.company?.can("res_edit") == true }

    init(meta: Meta?, existing: Reservation?, day: Date, onSaved: @escaping () async -> Void) {
        self.meta = meta
        self.existing = existing
        self.onSaved = onSaved
        if let r = existing {
            _name = State(initialValue: r.name)
            _phone = State(initialValue: r.phone ?? "")
            _email = State(initialValue: r.email ?? "")
            _date = State(initialValue: Fmt.apiDate.date(from: r.date) ?? day)
            _time = State(initialValue: Fmt.apiTime.date(from: r.time) ?? Date())
            _guests = State(initialValue: r.guests)
            _duration = State(initialValue: r.duration)
            _status = State(initialValue: r.status)
            _source = State(initialValue: r.source)
            _categoryId = State(initialValue: r.categoryId ?? 0)
            _tableIds = State(initialValue: Set(r.tableIds))
            _notes = State(initialValue: r.notes)
            _internalNote = State(initialValue: r.internalNote)
        } else {
            _date = State(initialValue: day)
            let cal = Calendar.current
            let now = Date()
            let next = cal.date(bySettingHour: cal.component(.hour, from: now) + 1, minute: 0, second: 0, of: now) ?? now
            _time = State(initialValue: next)
            _duration = State(initialValue: meta?.defaultDuration ?? 120)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Gast") {
                    TextField("Naam", text: $name).textContentType(.name)
                    TextField("Telefoon", text: $phone).keyboardType(.phonePad).textContentType(.telephoneNumber)
                    TextField("E-mail", text: $email).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                Section("Wanneer") {
                    DatePicker("Datum", selection: $date, displayedComponents: .date)
                    DatePicker("Tijd", selection: $time, displayedComponents: .hourAndMinute)
                    Stepper("Personen: \(guests)", value: $guests, in: 1...500)
                    Stepper("Duur: \(duration / 60) u \(duration % 60 == 0 ? "" : "\(duration % 60) min")", value: $duration, in: 15...720, step: 15)
                }
                .environment(\.locale, Locale(identifier: "nl_NL"))
                Section("Details") {
                    if let m = meta {
                        Picker("Status", selection: $status) { ForEach(m.statuses) { Text($0.label).tag($0.key) } }
                        Picker("Bron", selection: $source) { ForEach(m.sources) { Text($0.label).tag($0.key) } }
                        Picker("Categorie", selection: $categoryId) {
                            Text("Geen").tag(0)
                            ForEach(m.categories) { Text($0.name).tag($0.id) }
                        }
                        NavigationLink {
                            TablePicker(tables: m.tables, selected: $tableIds)
                        } label: {
                            LabeledContent("Tafels", value: tableNames(m))
                        }
                    }
                }
                Section("Opmerking van de gast") {
                    TextField("Bijv. allergieën of een kinderstoel", text: $notes, axis: .vertical).lineLimit(2...6)
                }
                Section("Interne notitie") {
                    TextField("Alleen voor het team", text: $internalNote, axis: .vertical).lineLimit(2...6)
                }
                if let r = existing, !r.lastChange.isEmpty {
                    Section { Text(r.lastChange.prefix(1).uppercased() + r.lastChange.dropFirst()).font(.footnote).foregroundStyle(.secondary) }
                }
                if let e = error {
                    Section { Text(e).foregroundStyle(.red) }
                }
            }
            .disabled(!canEdit || busy)
            .navigationTitle(existing == nil ? "Nieuwe reservering" : "Reservering")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Sluiten") { dismiss() } }
                if canEdit {
                    ToolbarItem(placement: .confirmationAction) {
                        Button { Task { await save() } } label: { busy ? AnyView(ProgressView()) : AnyView(Text("Opslaan").bold()) }
                            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || busy)
                    }
                }
            }
        }
    }

    private func tableNames(_ m: Meta) -> String {
        let names = m.tables.filter { tableIds.contains($0.id) }.map(\.name)
        return names.isEmpty ? "Geen" : names.joined(separator: ", ")
    }

    private func save() async {
        guard let slug = state.company?.slug else { return }
        busy = true
        error = nil
        defer { busy = false }
        let body: [String: Any] = [
            "name": name.trimmingCharacters(in: .whitespaces),
            "phone": phone,
            "email": email.trimmingCharacters(in: .whitespaces),
            "date": Fmt.apiDate.string(from: date),
            "time": Fmt.apiTime.string(from: time),
            "guests": guests,
            "duration": duration,
            "status": status,
            "source": source,
            "categoryId": categoryId == 0 ? NSNull() : categoryId,
            "tableIds": Array(tableIds),
            "notes": notes,
            "internalNote": internalNote,
        ]
        do {
            if let r = existing {
                let _: ReservationResponse = try await API.shared.request("PATCH", "c/\(slug)/reservations/\(r.id)", body: body)
            } else {
                let _: ReservationResponse = try await API.shared.request("POST", "c/\(slug)/reservations", body: body)
            }
            await onSaved()
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Tafels kiezen, gegroepeerd per ruimte of categorie.
struct TablePicker: View {
    let tables: [TableInfo]
    @Binding var selected: Set<Int>

    var body: some View {
        let groups = Dictionary(grouping: tables, by: \.group)
        List {
            if tables.isEmpty {
                Text("Er zijn nog geen tafels ingedeeld.").foregroundStyle(.secondary)
            }
            ForEach(groups.keys.sorted(), id: \.self) { g in
                Section(g) {
                    ForEach(groups[g] ?? []) { t in
                        Button {
                            if selected.contains(t.id) { selected.remove(t.id) } else { selected.insert(t.id) }
                        } label: {
                            HStack {
                                Text(t.name).foregroundStyle(.primary)
                                Text("\(t.seats) pl.").font(.caption).foregroundStyle(.secondary)
                                Spacer()
                                if selected.contains(t.id) { Image(systemName: "checkmark").foregroundStyle(.tint) }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Tafels")
    }
}
