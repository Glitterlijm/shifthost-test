import SwiftUI

/// Dagoverzicht van reserveringen, met datumkeuze, snelle statusknoppen en nieuw/bewerken.
struct ReservationsView: View {
    @EnvironmentObject var state: AppState
    @State private var day = Date()
    @State private var list: DayList?
    @State private var meta: Meta?
    @State private var error: String?
    @State private var loading = false
    @State private var editing: Reservation?
    @State private var creating = false
    @State private var showCalendar = false

    private var slug: String { state.company?.slug ?? "" }
    private var canEdit: Bool { state.company?.can("res_edit") == true }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    dayBar
                    if let t = list?.totals {
                        HStack(spacing: 0) {
                            stat("\(t.reservations)", "reserveringen")
                            stat("\(t.guests)", "gasten")
                            stat("\(t.arrived)", "binnen")
                        }
                    }
                }
                if let e = error {
                    Section { Text(e).foregroundStyle(.red) }
                }
                if let l = list {
                    if l.reservations.isEmpty {
                        Section { Text("Geen reserveringen op deze dag.").foregroundStyle(.secondary) }
                    }
                    let active = l.reservations.filter { ["bevestigd", "aangekomen"].contains($0.status) }
                    let other = l.reservations.filter { !["bevestigd", "aangekomen"].contains($0.status) }
                    if !active.isEmpty {
                        Section("Komen en binnen") { ForEach(active) { row($0) } }
                    }
                    if !other.isEmpty {
                        Section("Vertrokken, no-show en geannuleerd") { ForEach(other) { row($0) } }
                    }
                } else if loading {
                    Section { HStack { Spacer(); ProgressView(); Spacer() } }
                }
            }
            .navigationTitle("Reserveringen")
            .toolbar {
                if canEdit {
                    ToolbarItem(placement: .primaryAction) {
                        Button { creating = true } label: { Label("Nieuwe reservering", systemImage: "plus") }
                    }
                }
            }
            .refreshable { await load() }
            .task(id: Fmt.apiDate.string(from: day)) { await load() }
            .task { await autoRefresh() }
            .sheet(item: $editing) { r in
                ReservationEditView(meta: meta, existing: r, day: day) { await load() }
            }
            .sheet(isPresented: $creating) {
                ReservationEditView(meta: meta, existing: nil, day: day) { await load() }
            }
        }
    }

    private var dayBar: some View {
        HStack {
            Button { shift(-1) } label: { Image(systemName: "chevron.left").padding(8) }
                .buttonStyle(.borderless)
            Spacer()
            Button { showCalendar = true } label: {
                VStack(spacing: 2) {
                    Text(Calendar.current.isDateInToday(day) ? "Vandaag" : Calendar.current.isDateInTomorrow(day) ? "Morgen" : Fmt.dayTitle.string(from: day).capitalized(with: Locale(identifier: "nl_NL")))
                        .font(.headline)
                    if !Calendar.current.isDateInToday(day) {
                        Text(Fmt.dayTitle.string(from: day)).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .buttonStyle(.borderless)
            .popover(isPresented: $showCalendar) {
                DatePicker("Datum", selection: $day, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .environment(\.locale, Locale(identifier: "nl_NL"))
                    .padding()
                    .frame(minWidth: 320)
                    .onChange(of: day) { _ in showCalendar = false }
                    .presentationDetents([.medium])
            }
            Spacer()
            Button { shift(1) } label: { Image(systemName: "chevron.right").padding(8) }
                .buttonStyle(.borderless)
        }
    }

    private func stat(_ n: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(n).font(.title2.bold())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func row(_ r: Reservation) -> some View {
        Button { editing = r } label: {
            HStack(alignment: .top, spacing: 12) {
                Text(r.time).font(.headline.monospacedDigit()).frame(width: 54, alignment: .leading)
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(r.name).font(.headline).lineLimit(1)
                        Spacer()
                        Text("\(r.guests) p.").font(.subheadline.bold())
                    }
                    HStack(spacing: 6) {
                        StatusBadge(status: r.status)
                        Text(r.tables.isEmpty ? "geen tafel" : r.tables).font(.caption).foregroundStyle(.secondary)
                        if let c = r.category { Text("· \(c)").font(.caption).foregroundStyle(.secondary) }
                    }
                    if !r.notes.isEmpty {
                        Text(r.notes).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
            }
            .foregroundStyle(.primary)
            .padding(.vertical, 2)
        }
        .swipeActions(edge: .leading) {
            if canEdit && r.status == "bevestigd" {
                Button { Task { await setStatus(r, "aangekomen") } } label: { Label("Binnen", systemImage: "person.fill.checkmark") }.tint(.green)
            }
        }
        .swipeActions(edge: .trailing) {
            if canEdit && r.status == "aangekomen" {
                Button { Task { await setStatus(r, "vertrokken") } } label: { Label("Vertrokken", systemImage: "door.left.hand.open") }.tint(.gray)
            }
            if canEdit && r.status == "bevestigd" {
                Button { Task { await setStatus(r, "no-show") } } label: { Label("No-show", systemImage: "person.fill.xmark") }.tint(.orange)
            }
        }
    }

    private func shift(_ days: Int) {
        if let d = Calendar.current.date(byAdding: .day, value: days, to: day) { day = d }
    }

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            if meta == nil { meta = try await API.shared.request("GET", "c/\(slug)/meta") }
            list = try await API.shared.request("GET", "c/\(slug)/reservations", query: ["date": Fmt.apiDate.string(from: day)])
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Elke minuut verversen zolang dit scherm open is.
    private func autoRefresh() async {
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 60_000_000_000)
            if !Task.isCancelled && editing == nil && !creating { await load() }
        }
    }

    private func setStatus(_ r: Reservation, _ status: String) async {
        do {
            let _: ReservationResponse = try await API.shared.request("PATCH", "c/\(slug)/reservations/\(r.id)", body: ["status": status])
            await load()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct StatusBadge: View {
    let status: String

    var color: Color {
        switch status {
        case "aangekomen": return .green
        case "vertrokken": return .gray
        case "no-show": return .orange
        case "geannuleerd": return .red
        default: return .blue
        }
    }

    var body: some View {
        Text(ResStatus.label(status))
            .font(.caption2.bold())
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(color.opacity(0.15), in: Capsule())
            .foregroundStyle(color)
    }
}
