import SwiftUI

/// Tools → "Wann du lädst": ein Raster aus Wochentag x Stunde, je Zelle die
/// Zahl der Ladebeginne. Je dunkler, desto oefter. Lokal gerechnet
/// (`LocalChargingHeatmap`), auch im Local-Only-Modus.
struct ChargingHeatmapView: View {
    private enum Span: String, CaseIterable {
        case year, all
    }

    @State private var sessions: [ChargingSession] = []
    @State private var vehicles: [Vehicle] = []
    @State private var loadError: String?
    @State private var loaded = false
    @AppStorage("heatmap.span") private var spanRaw = Span.year.rawValue
    @State private var chargingType: ChargingType?
    @State private var vehicleId: String?

    private var span: Span { Span(rawValue: spanRaw) ?? .year }

    private var since: Date? {
        switch span {
        case .year: return Calendar.current.date(byAdding: .month, value: -12, to: Date())
        case .all: return nil
        }
    }

    private var result: LocalChargingHeatmap.Result {
        LocalChargingHeatmap.compute(
            sessions: sessions, vehicleId: vehicleId, chargingType: chargingType, since: since
        )
    }

    private var sortedVehicles: [Vehicle] {
        vehicles.filter(\.isActive) + vehicles.filter { !$0.isActive }
    }

    var body: some View {
        let result = self.result
        List {
            selectionSection
            if let loadError {
                Section {
                    Label(loadError, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.secondary)
                }
            }
            if loaded {
                if result.total == 0 {
                    Section {
                        Text("Für diese Auswahl gibt es keine Ladevorgänge mit Uhrzeit.")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Section {
                        HeatmapGrid(result: result)
                            .padding(.vertical, 4)
                    } header: {
                        Text("Ladebeginn je Wochentag und Stunde")
                    } footer: {
                        footer(result)
                    }
                    topSection(result)
                }
            } else if loadError == nil {
                Section {
                    HStack {
                        Spacer()
                        ProgressView()
                        Spacer()
                    }
                }
            }
        }
        .navigationTitle("Wann du lädst")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    // MARK: - Auswahl

    private var selectionSection: some View {
        Section {
            Picker("Zeitraum", selection: $spanRaw) {
                Text("Letzte 12 Monate").tag(Span.year.rawValue)
                Text("Alles").tag(Span.all.rawValue)
            }
            .pickerStyle(.segmented)
            Picker("Lade-Art", selection: $chargingType) {
                Text("AC und DC").tag(ChargingType?.none)
                Text(verbatim: "AC").tag(Optional(ChargingType.ac))
                Text(verbatim: "DC").tag(Optional(ChargingType.dc))
            }
            if sortedVehicles.count > 1 {
                Picker("Fahrzeug", selection: $vehicleId) {
                    Text("Alle Fahrzeuge").tag(String?.none)
                    ForEach(sortedVehicles) { vehicle in
                        Text(vehicle.name).tag(Optional(vehicle.id))
                    }
                }
            }
        }
    }

    // MARK: - Haeufigste Zeiten

    @ViewBuilder
    private func topSection(_ result: LocalChargingHeatmap.Result) -> some View {
        let slots = LocalChargingHeatmap.topSlots(result)
        let names = LocalChargingHeatmap.weekdaySymbols(short: false)
        if !slots.isEmpty {
            Section("Am häufigsten") {
                ForEach(Array(slots.enumerated()), id: \.offset) { _, slot in
                    HStack {
                        Text(verbatim: "\(names[slot.weekday]), \(Self.hourRange(slot.hour))")
                        Spacer()
                        Text("\(slot.count)× geladen")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
            }
        }
    }

    private func footer(_ result: LocalChargingHeatmap.Result) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(result.total) Ladebeginne. Je dunkler ein Feld, desto öfter hast du zu dieser Stunde angefangen zu laden.")
            if result.withoutTime > 0 {
                Text("\(result.withoutTime) importierte Ladevorgänge ohne Uhrzeit sind nicht enthalten.")
            }
        }
    }

    static func hourRange(_ hour: Int) -> String {
        String(format: "%02d–%02d", hour, (hour + 1) % 24) + " " + String(localized: "Uhr")
    }

    // MARK: - Laden

    private func load() async {
        do {
            let basis = try await AppRepository.shared.reviewBasis()
            sessions = basis.sessions
            vehicles = basis.vehicles
            loadError = nil
            if let vehicleId, !basis.vehicles.contains(where: { $0.id == vehicleId }) {
                self.vehicleId = nil
            }
        } catch {
            loadError = error.localizedDescription
        }
        loaded = true
    }
}

/// Das Raster selbst: 7 Zeilen (Montag zuerst) x 24 Stunden. Eine Farbe in
/// Abstufungen, leere Felder bleiben grau - so liest sich "nie" anders als
/// "selten". Fuer VoiceOver ist jede Zeile ein Element, das die Stunden mit
/// Ladebeginn vorliest.
private struct HeatmapGrid: View {
    let result: LocalChargingHeatmap.Result

    private let labelWidth: CGFloat = 26
    private let spacing: CGFloat = 1.5

    var body: some View {
        let names = LocalChargingHeatmap.weekdaySymbols(short: true)
        let longNames = LocalChargingHeatmap.weekdaySymbols(short: false)
        let maxCount = max(result.maxCount, 1)
        VStack(alignment: .leading, spacing: spacing) {
            ForEach(0..<7, id: \.self) { row in
                HStack(spacing: spacing) {
                    Text(verbatim: names[row])
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .frame(width: labelWidth, alignment: .leading)
                    ForEach(0..<24, id: \.self) { hour in
                        cell(count: result.counts[row][hour], maxCount: maxCount)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: longNames[row]))
                .accessibilityValue(rowDescription(row))
            }
            hourAxis
            legend(maxCount: result.maxCount)
                .padding(.top, 6)
        }
    }

    private func cell(count: Int, maxCount: Int) -> some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(color(count: count, maxCount: maxCount))
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: .infinity)
    }

    private func color(count: Int, maxCount: Int) -> Color {
        guard count > 0 else { return Color.secondary.opacity(0.12) }
        // Untergrenze, damit auch ein einzelner Ladebeginn sichtbar bleibt.
        let share = Double(count) / Double(maxCount)
        return Color.accentColor.opacity(0.25 + 0.75 * share)
    }

    /// Achse unter dem Raster: 0, 6, 12, 18 Uhr an ihrer Spalte.
    private var hourAxis: some View {
        HStack(spacing: spacing) {
            Color.clear.frame(width: labelWidth, height: 1)
            ForEach(0..<24, id: \.self) { hour in
                Group {
                    if hour % 6 == 0 {
                        Text(verbatim: "\(hour)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .fixedSize()
                    } else {
                        Color.clear.frame(height: 1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityHidden(true)
    }

    private func legend(maxCount: Int) -> some View {
        HStack(spacing: 6) {
            Text("selten")
            HStack(spacing: 1.5) {
                ForEach([0.25, 0.5, 0.75, 1.0], id: \.self) { opacity in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.accentColor.opacity(opacity))
                        .frame(width: 12, height: 12)
                }
            }
            Text("oft (\(maxCount)×)")
            Spacer()
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }

    private func rowDescription(_ row: Int) -> Text {
        let parts = (0..<24).compactMap { hour -> String? in
            let count = result.counts[row][hour]
            guard count > 0 else { return nil }
            return "\(ChargingHeatmapView.hourRange(hour)): \(count)"
        }
        if parts.isEmpty { return Text("Keine Ladebeginne") }
        return Text(verbatim: parts.joined(separator: ", "))
    }
}

#Preview {
    NavigationStack {
        ChargingHeatmapView()
    }
}
