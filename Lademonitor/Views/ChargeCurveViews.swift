import SwiftUI
import Charts

/// Farben wie in der Web-Oberflaeche (`static/curve.js`): Leistung blau,
/// Akkustand gruen, Mittel je 5 % bernsteinfarben.
enum ChargeCurveColors {
    static let power = Color(red: 0.239, green: 0.557, blue: 0.878)
    static let soc = Color(red: 0.180, green: 0.659, blue: 0.498)
    static let trend = Color(red: 0.741, green: 0.541, blue: 0.149)
}

/// Ansicht der Kurve eines Vorgangs: ueber die Zeit oder ueber den Akkustand.
/// Die Wahl gilt fuer alle Vorgaenge und bleibt gemerkt, wie im Web.
enum ChargeCurveMode: String, CaseIterable, Identifiable {
    case time
    case soc
    var id: String { rawValue }

    var label: LocalizedStringKey {
        switch self {
        case .time: return "Über die Zeit"
        case .soc: return "Über den Akkustand"
        }
    }
}

/// Abschnitt "Ladekurve" in der Detailansicht eines Vorgangs.
struct ChargeCurveSection: View {
    let curve: SessionChargeCurve
    @AppStorage("chargeCurveMode") private var modeRaw = ChargeCurveMode.time.rawValue

    private var mode: ChargeCurveMode { ChargeCurveMode(rawValue: modeRaw) ?? .time }

    private var summary: String {
        var parts: [String] = []
        if let peak = curve.maxPowerKw {
            parts.append(String(format: String(localized: "Spitze %.1f kW"), peak))
        }
        if let avg = curve.avgPowerKw {
            parts.append(String(format: String(localized: "Ø %.1f kW"), avg))
        }
        parts.append(String(localized: "\(curve.pointCount) Messpunkte aus \(curve.sourceLabel)"))
        return parts.joined(separator: " · ")
    }

    var body: some View {
        Section {
            Picker("Ansicht", selection: $modeRaw) {
                ForEach(ChargeCurveMode.allCases) { mode in
                    Text(mode.label).tag(mode.rawValue)
                }
            }
            .pickerStyle(.segmented)

            switch mode {
            case .time:
                ChargeCurveTimeChart(points: curve.points)
                    .frame(height: 220)
            case .soc:
                let rows = curve.powerBySoc
                if rows.count < 2 {
                    Text("Für diese Ansicht fehlen Messpunkte mit Leistung und Akkustand.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ChargeCurveSocChart(rows: rows)
                        .frame(height: 220)
                }
            }

            Text(summary)
                .font(.caption)
                .foregroundStyle(.secondary)
        } header: {
            Text("Ladekurve")
        } footer: {
            // Poller melden nur alle paar Minuten - eine DC-Ladung hat dann
            // eine Handvoll Punkte, die Linie dazwischen ist geraten.
            if curve.pointCount < 15 {
                Text("Nur wenige Messpunkte: die Quelle meldet den Stand nur alle paar Minuten. Zwischen den Punkten ist die Linie geraten, die echte Spitze kann höher liegen.")
            }
        }
    }
}

/// Leistung (links, kW) und Akkustand (rechts, %) ueber die Minuten seit
/// Beginn. Swift Charts kennt nur eine y-Skala, der Akkustand wird deshalb
/// auf die kW-Skala abgebildet und rechts in Prozent beschriftet.
private struct ChargeCurveTimeChart: View {
    let points: [ChargeCurvePoint]

    private var maxKw: Double {
        let peak = points.compactMap(\.powerKw).max() ?? 0
        return niceCeiling(max(peak, 0.1))
    }

    var body: some View {
        let scale = maxKw
        let indexed = Array(points.enumerated())
        Chart {
            ForEach(indexed, id: \.offset) { _, point in
                if let soc = point.soc {
                    LineMark(
                        x: .value("Minuten", point.minutes),
                        y: .value("kW", soc / 100 * scale),
                        series: .value("Serie", "soc")
                    )
                    .foregroundStyle(ChargeCurveColors.soc)
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))
                }
            }
            ForEach(indexed, id: \.offset) { _, point in
                if let kw = point.powerKw {
                    LineMark(
                        x: .value("Minuten", point.minutes),
                        y: .value("kW", kw),
                        series: .value("Serie", "power")
                    )
                    .foregroundStyle(ChargeCurveColors.power)
                    .lineStyle(StrokeStyle(lineWidth: 2.2))
                    if points.count <= 120 {
                        PointMark(x: .value("Minuten", point.minutes), y: .value("kW", kw))
                            .foregroundStyle(ChargeCurveColors.power)
                            .symbolSize(14)
                    }
                }
            }
        }
        .chartYScale(domain: 0...scale)
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4))
            AxisMarks(position: .trailing, values: [0, 0.25, 0.5, 0.75, 1].map { $0 * scale }) { value in
                AxisValueLabel {
                    if let v = value.as(Double.self) {
                        Text("\(Int((v / scale * 100).rounded())) %")
                            .foregroundStyle(ChargeCurveColors.soc)
                    }
                }
            }
        }
        .chartXAxisLabel("Minuten seit Beginn")
        .chartYAxisLabel("kW", position: .topLeading)
        .chartLegend(.hidden)
        .accessibilityLabel(Text("Ladeleistung und Akkustand über die Zeit"))
    }
}

/// Leistung je ganzem Prozent Akkustand eines Vorgangs. Die Achse laeuft nur
/// ueber den geladenen Bereich, auf 10 % gerundet - wie im Web.
private struct ChargeCurveSocChart: View {
    let rows: [(soc: Int, powerKw: Double)]

    private var socDomain: ClosedRange<Double> {
        let lo = max(0, Double((rows.first?.soc ?? 0) / 10 * 10))
        let last = Double(rows.last?.soc ?? 100)
        let hi = min(100, max(lo + 10, (last / 10).rounded(.up) * 10))
        return lo...hi
    }

    var body: some View {
        Chart {
            ForEach(rows, id: \.soc) { row in
                LineMark(x: .value("Akkustand", Double(row.soc)), y: .value("kW", row.powerKw))
                    .foregroundStyle(ChargeCurveColors.power)
                    .lineStyle(StrokeStyle(lineWidth: 2.2))
                if rows.count <= 120 {
                    PointMark(x: .value("Akkustand", Double(row.soc)), y: .value("kW", row.powerKw))
                        .foregroundStyle(ChargeCurveColors.power)
                        .symbolSize(14)
                }
            }
        }
        .chartXScale(domain: socDomain)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 6)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let v = value.as(Double.self) { Text("\(Int(v)) %") }
                }
            }
        }
        .chartYAxisLabel("kW", position: .topLeading)
        .accessibilityLabel(Text("Ladeleistung über dem Akkustand"))
    }
}

/// Dashboard: Leistung ueber dem Akkustand aus allen Ladungen mit Ladekurve,
/// DC und AC getrennt. Punktwolke (je Ladung und Prozent) mit dem Mittel je
/// 5 % als Trendlinie - wie das Web-Dashboard.
struct ChargingCurveProfileSection: View {
    /// nil = Server zu alt (Hinweis statt Auswertung).
    let profile: ChargingCurveProfile?
    let unavailableHint: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Ladekurve nach Akkustand")
                .font(.headline)
                .padding(.horizontal)

            VStack(alignment: .leading, spacing: 16) {
                if let unavailableHint {
                    Text(unavailableHint)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else if let profile {
                    if profile.isEmpty {
                        Text("Noch keine Ladung mit Ladekurve. Ladekurven kommen aus Home Assistant (Sensor „Ladeleistung“ im Blueprint) oder aus den automatischen Abrufen des Servers.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        if profile.dc.sessions > 0 {
                            seriesView("DC", profile.dc, minSessions: profile.minSessionsPerStep)
                        }
                        if profile.ac.sessions > 0 {
                            seriesView("AC", profile.ac, minSessions: profile.minSessionsPerStep)
                        }
                        HStack(spacing: 14) {
                            HStack(spacing: 5) {
                                Circle().fill(ChargeCurveColors.power.opacity(0.6)).frame(width: 9, height: 9)
                                Text("je Ladung und Prozent").foregroundStyle(.secondary)
                            }
                            HStack(spacing: 5) {
                                Capsule().fill(ChargeCurveColors.trend).frame(width: 14, height: 3)
                                Text("Mittel je \(profile.stepPercent) %").foregroundStyle(.secondary)
                            }
                        }
                        .font(.caption)
                        Text("Jede Ladung zählt je Stufe einmal. So sieht man, ab welchem Akkustand das Fahrzeug die Leistung drosselt. Der Zeitraumfilter wirkt hier nicht.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal)
        }
    }

    @ViewBuilder
    private func seriesView(_ type: String, _ series: ChargingCurveSeries, minSessions: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(type) · \(series.sessions) Ladungen")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if let peak = series.maxPowerKw {
                    Text(String(format: String(localized: "Spitze %.1f kW"), peak))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            ChargingCurveProfileChart(series: series)
                .frame(height: 200)
            if series.steps.isEmpty {
                Text("Noch zu wenige Ladungen für die Linie: eine Stufe erscheint ab \(minSessions) Ladungen mit Messpunkten darin.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct ChargingCurveProfileChart: View {
    let series: ChargingCurveSeries

    private var maxKw: Double {
        let values = series.cloud.map(\.powerKw) + series.steps.map(\.avgPowerKw)
        return niceCeiling(max(values.max() ?? 0, 0.1))
    }

    var body: some View {
        let cloud = Array(series.cloud.enumerated())
        // Je dichter die Wolke, desto blasser der einzelne Punkt.
        let opacity = cloud.count > 1500 ? 0.25 : (cloud.count > 400 ? 0.4 : 0.6)
        Chart {
            ForEach(cloud, id: \.offset) { _, point in
                PointMark(x: .value("Akkustand", point.soc), y: .value("kW", point.powerKw))
                    .foregroundStyle(ChargeCurveColors.power.opacity(opacity))
                    .symbolSize(14)
            }
            ForEach(series.steps) { step in
                LineMark(
                    x: .value("Akkustand", step.midSoc),
                    y: .value("kW", step.avgPowerKw),
                    series: .value("Serie", "trend")
                )
                .foregroundStyle(ChargeCurveColors.trend)
                .lineStyle(StrokeStyle(lineWidth: 2.5))
                PointMark(x: .value("Akkustand", step.midSoc), y: .value("kW", step.avgPowerKw))
                    .foregroundStyle(ChargeCurveColors.trend)
                    .symbolSize(24)
            }
        }
        .chartXScale(domain: 0...100)
        .chartYScale(domain: 0...maxKw)
        .chartXAxis {
            AxisMarks(values: [0.0, 20, 40, 60, 80, 100]) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let v = value.as(Double.self) { Text("\(Int(v)) %") }
                }
            }
        }
        .chartYAxisLabel("kW", position: .topLeading)
        .accessibilityLabel(Text("Ladeleistung über dem Akkustand, Punkte je Ladung und Mittel je 5 %"))
    }
}

/// Runde Obergrenze fuer die kW-Achse (1, 2, 5 x 10^n) - wie `niceMax` im Web.
func niceCeiling(_ value: Double) -> Double {
    guard value > 0 else { return 1 }
    let magnitude = pow(10, floor(log10(value)))
    for factor in [1.0, 2.0, 2.5, 5.0, 10.0] where value <= factor * magnitude {
        return factor * magnitude
    }
    return 10 * magnitude
}
