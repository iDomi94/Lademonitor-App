import SwiftUI

/// Tool "Datenqualität": warum Zahlen fehlen oder schief sein könnten.
///
/// Gegenstueck zur Web-Seite `/data-quality`. Nur im Server-Modus und ab
/// Server 0.59.0 - die Pruefungen rechnet allein der Server
/// (`data_quality.py`), die App rechnet nichts nach. Reparaturen (geprüft,
/// zusammenführen, rückgängig, verwerfen) gehen direkt an den Server; danach
/// wird synchronisiert, damit ein gelöschter oder wiederhergestellter Vorgang
/// auch in der lokalen Liste ankommt.
struct DataQualityView: View {
    @ObservedObject private var navigation = AppNavigation.shared

    @State private var report: DataQualityReport?
    @State private var errorMessage: String?
    @State private var actionError: String?
    @State private var isLoading = false
    @State private var isWorking = false
    /// Pruefungen, deren Liste ganz aufgeklappt ist.
    @State private var expanded: Set<String> = []
    @State private var pendingMerge: (keepId: String, dropId: String)?
    @State private var pendingUndo: DataQualityMergeEntry?
    @State private var pendingDiscard: DataQualityFinding?

    private static let collapsedLimit = 5

    private var isServerMode: Bool { AppSettings.shared.appMode == .server }

    var body: some View {
        List {
            if !isServerMode {
                ContentUnavailableView(
                    "Nur mit Server",
                    systemImage: "server.rack",
                    description: Text("Die Prüfungen rechnet der Lademonitor-Server. Im Modus „Nur lokal auf diesem Gerät“ stehen sie nicht zur Verfügung.")
                )
            } else if let hint = ServerCapabilities.shared.unavailableHint(.dataQuality) {
                ContentUnavailableView("Nicht verfügbar", systemImage: "lock", description: Text(hint))
            } else if let errorMessage, report == nil {
                ContentUnavailableView {
                    Label("Nicht verfügbar", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(errorMessage)
                } actions: {
                    Button("Erneut versuchen") { Task { await load() } }
                }
            } else if let report {
                summarySection(report)
                ForEach(report.checks) { check in
                    checkSection(check)
                }
                if !report.merges.isEmpty {
                    mergesSection(report.merges)
                }
            } else if isLoading {
                ProgressView()
            }
        }
        .navigationTitle("Datenqualität")
        .navigationBarTitleDisplayMode(.inline)
        .disabled(isWorking)
        .task { await load() }
        .refreshable { await load() }
        .confirmationDialog(
            "Die beiden Vorgänge zusammenführen?",
            isPresented: Binding(get: { pendingMerge != nil }, set: { if !$0 { pendingMerge = nil } }),
            titleVisibility: .visible
        ) {
            Button("Zusammenführen") {
                if let merge = pendingMerge {
                    run { try await APIClient.shared.mergeDuplicateSessions(keepId: merge.keepId, dropId: merge.dropId) }
                }
            }
        } message: {
            Text("Leere Felder des behaltenen werden aus dem anderen gefüllt, der andere wird gelöscht. Das lässt sich unten rückgängig machen.")
        }
        .confirmationDialog(
            "Zusammenführen rückgängig machen?",
            isPresented: Binding(get: { pendingUndo != nil }, set: { if !$0 { pendingUndo = nil } }),
            titleVisibility: .visible
        ) {
            Button("Rückgängig") {
                if let undo = pendingUndo {
                    run { try await APIClient.shared.undoDataQualityMerge(id: undo.id) }
                }
            }
        } message: {
            Text("Der behaltene Vorgang bekommt seine alten Werte zurück, der gelöschte wird neu angelegt.")
        }
        .confirmationDialog(
            "Den offenen Vorgang verwerfen?",
            isPresented: Binding(get: { pendingDiscard != nil }, set: { if !$0 { pendingDiscard = nil } }),
            titleVisibility: .visible
        ) {
            Button("Verwerfen", role: .destructive) {
                if let finding = pendingDiscard, let source = finding.source, let vehicleId = finding.vehicleId {
                    run { try await APIClient.shared.discardOpenSession(source: source, vehicleId: vehicleId) }
                }
            }
        } message: {
            Text("Steckt das Kabel wirklich noch, beginnt die Quelle beim nächsten Abruf einen neuen Vorgang.")
        }
        .alert("Fehler", isPresented: Binding(get: { actionError != nil }, set: { if !$0 { actionError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(actionError ?? "")
        }
    }

    // MARK: - Abschnitte

    @ViewBuilder
    private func summarySection(_ report: DataQualityReport) -> some View {
        Section {
            if report.importantCount == 0 && report.infoCount == 0 {
                Label("Keine offenen Funde.", systemImage: "checkmark.seal")
                    .foregroundStyle(.green)
            } else {
                Label {
                    Text(String(format: String(localized: "%1$lld wichtige Funde, %2$lld Hinweise."),
                                report.importantCount, report.infoCount))
                } icon: {
                    Image(systemName: report.importantCount > 0 ? "exclamationmark.triangle" : "info.circle")
                        .foregroundStyle(report.importantCount > 0 ? .orange : .secondary)
                }
            }
        } footer: {
            Text("Zeigt, warum Zahlen fehlen oder schief sein könnten. Gelesen wird nur, was schon gespeichert ist, keine Quelle wird abgefragt. „Als geprüft markieren“ blendet die aktuellen Funde aus; neue erscheinen wieder.")
        }
    }

    @ViewBuilder
    private func checkSection(_ check: DataQualityCheck) -> some View {
        let showAll = expanded.contains(check.check)
        let visible = showAll ? check.findings : Array(check.findings.prefix(Self.collapsedLimit))
        Section {
            if check.findings.isEmpty {
                Label("Keine Funde", systemImage: "checkmark")
                    .foregroundStyle(.secondary)
            }
            ForEach(visible) { finding in
                if check.check == "duplicates" {
                    duplicateRow(finding)
                } else {
                    findingRow(finding)
                }
            }
            if !showAll && check.findings.count > Self.collapsedLimit {
                Button(String(format: String(localized: "%lld weitere anzeigen"),
                              check.findings.count - Self.collapsedLimit)) {
                    expanded.insert(check.check)
                }
            }
            if check.count > 0 {
                Button("Als geprüft markieren") {
                    run { try await APIClient.shared.markDataQualityReviewed(check: check.check) }
                }
            }
            if check.reviewedCount > 0 {
                Button("Prüfung zurücksetzen") {
                    run { try await APIClient.shared.unmarkDataQualityReviewed(check: check.check) }
                }
                .foregroundStyle(.secondary)
            }
        } header: {
            HStack {
                Text(check.title)
                Spacer()
                if check.count > 0 {
                    Text(check.isImportant ? "Wichtig" : "Hinweis")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(check.isImportant ? Color.orange.opacity(0.2) : Color.secondary.opacity(0.15),
                                    in: Capsule())
                    Text("\(check.count)")
                        .monospacedDigit()
                }
            }
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                Text(check.explanation)
                if check.reviewedCount > 0 {
                    Text(String(format: String(localized: "%lld geprüft"), check.reviewedCount))
                }
            }
        }
    }

    @ViewBuilder
    private func findingRow(_ finding: DataQualityFinding) -> some View {
        if let sessionId = finding.sessionId {
            // Wie "Bearbeiten" im Web: öffnet das Formular in der Ladevorgangs-Liste.
            Button {
                navigation.openSessionEditor(id: sessionId)
            } label: {
                HStack {
                    Text(finding.text)
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            .accessibilityHint("Öffnet den Ladevorgang zum Bearbeiten")
        } else if finding.isDiscardable {
            VStack(alignment: .leading, spacing: 6) {
                Text(finding.text)
                Button("Verwerfen", role: .destructive) { pendingDiscard = finding }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        } else {
            Text(finding.text)
        }
    }

    @ViewBuilder
    private func duplicateRow(_ finding: DataQualityFinding) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(finding.text)
                .font(.subheadline.weight(.semibold))
            let sessions = finding.sessions ?? []
            ForEach(sessions) { session in
                let other = sessions.first { $0.id != session.id }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(DataQualityFormat.dateTime(session.startTime))
                            .font(.subheadline)
                        if session.id == finding.suggestedKeepId {
                            Text("empfohlen")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.green.opacity(0.2), in: Capsule())
                        }
                    }
                    Text(Self.summaryLine(session))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack {
                        if let other {
                            Button("Diesen behalten") { pendingMerge = (session.id, other.id) }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .tint(session.id == finding.suggestedKeepId ? Color.accentColor : Color.secondary)
                        }
                        Button("Bearbeiten") { navigation.openSessionEditor(id: session.id) }
                            .buttonStyle(.borderless)
                            .controlSize(.small)
                    }
                }
                .padding(.leading, 8)
            }
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private func mergesSection(_ merges: [DataQualityMergeEntry]) -> some View {
        Section {
            ForEach(merges) { merge in
                HStack {
                    Text(String(format: String(localized: "%1$@: Vorgang vom %2$@ eingefügt"),
                                DataQualityFormat.dateTime(merge.createdAt),
                                DataQualityFormat.dateTime(merge.droppedStartTime)))
                        .font(.subheadline)
                    Spacer()
                    Button("Rückgängig") { pendingUndo = merge }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }
        } header: {
            Text("Zusammengeführt")
        } footer: {
            Text("Die letzten zehn Zusammenführungen über diese Seite oder die Web-Oberfläche.")
        }
    }

    // MARK: - Ablauf

    private func load() async {
        guard isServerMode, ServerCapabilities.shared.supports(.dataQuality) else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            report = try await APIClient.shared.fetchDataQuality()
            errorMessage = nil
        } catch {
            errorMessage = APIError.userMessage(for: error)
        }
    }

    /// Fuehrt eine Reparatur aus, laedt danach neu und synchronisiert - ein
    /// zusammengefuehrter oder wiederhergestellter Vorgang soll auch lokal
    /// ankommen.
    private func run(_ action: @escaping () async throws -> Void) {
        Task {
            isWorking = true
            defer { isWorking = false }
            do {
                try await action()
            } catch {
                actionError = APIError.userMessage(for: error)
            }
            await load()
            await SyncService.shared.syncNow()
        }
    }

    private static func summaryLine(_ s: DataQualitySessionSummary) -> String {
        var parts: [String] = []
        if s.socStart != nil || s.socEnd != nil {
            parts.append("\(DataQualityFormat.number(s.socStart, digits: 0)) → \(DataQualityFormat.number(s.socEnd, digits: 0)) %")
        }
        if let kwh = s.energyKwh {
            var text = DataQualityFormat.number(kwh, digits: 1) + " kWh"
            if s.energyIsEstimated == true { text += " " + String(localized: "(geschätzt)") }
            parts.append(text)
        }
        if let km = s.odometerKm { parts.append(DataQualityFormat.km(km)) }
        if let price = s.priceTotal { parts.append(DataQualityFormat.number(price, digits: 2) + " €") }
        if let label = s.sourceLabel { parts.append(label) }
        if s.needsReview == true { parts.append(String(localized: "zu prüfen")) }
        return parts.joined(separator: " · ")
    }
}

#Preview {
    NavigationStack {
        DataQualityView()
    }
}
