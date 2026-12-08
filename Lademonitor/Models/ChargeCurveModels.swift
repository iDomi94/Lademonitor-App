import Foundation

/// Ladekurve eines Vorgangs aus `GET /api/sessions/{id}/curve` (Server ab
/// 0.60.0). Nur im Server-Modus: die Punkte kommen aus Home Assistant oder den
/// automatischen Abrufen des Servers und liegen nicht im lokalen Spiegel.
struct SessionChargeCurve: Codable {
    let sessionId: String
    /// "home_assistant", "myskoda", "vwda", "renault"
    let source: String
    let chargingType: String?
    let pointCount: Int
    let maxPowerKw: Double?
    let avgPowerKw: Double?
    let points: [ChargeCurvePoint]

    enum CodingKeys: String, CodingKey {
        case sessionId = "session_id"
        case source
        case chargingType = "charging_type"
        case pointCount = "point_count"
        case maxPowerKw = "max_power_kw"
        case avgPowerKw = "avg_power_kw"
        case points
    }

    var sourceLabel: String {
        switch source {
        case "home_assistant": return "Home Assistant"
        case "myskoda": return "MyŠkoda"
        case "vwda": return String(localized: "VW-Datenportal")
        case "renault": return "Renault"
        default: return source
        }
    }

    /// Leistung je ganzem Prozent Akkustand (Mittel aller Punkte mit diesem
    /// Stand) - dieselbe Rechnung wie `socChart` in der Web-Oberflaeche
    /// (`static/curve.js`). Sonst ergaebe ein ueber mehrere Abrufe stehender
    /// Akkustand senkrechte Stufen.
    var powerBySoc: [(soc: Int, powerKw: Double)] {
        var buckets: [Int: [Double]] = [:]
        for point in points {
            guard let kw = point.powerKw, let soc = point.soc else { continue }
            buckets[Int(soc.rounded()), default: []].append(kw)
        }
        return buckets.keys.sorted().map { key in
            let values = buckets[key] ?? []
            return (soc: key, powerKw: values.reduce(0, +) / Double(values.count))
        }
    }
}

struct ChargeCurvePoint: Codable, Identifiable {
    var id: Double { minutes }
    let time: Date
    /// Minuten seit dem ersten Punkt.
    let minutes: Double
    let powerKw: Double?
    let soc: Double?

    enum CodingKeys: String, CodingKey {
        case time, minutes, soc
        case powerKw = "power_kw"
    }
}

/// Antwort von `GET /api/stats/charging-curve` (Server ab 0.60.0): Leistung
/// ueber dem Akkustand aus allen Ladekurven, AC und DC getrennt. Die Mittel je
/// 5 % rechnet allein der Server (`charge_curve.soc_profile`).
struct ChargingCurveProfile: Codable {
    let stepPercent: Int
    let minSessionsPerStep: Int
    let ac: ChargingCurveSeries
    let dc: ChargingCurveSeries

    enum CodingKeys: String, CodingKey {
        case stepPercent = "step_percent"
        case minSessionsPerStep = "min_sessions_per_step"
        case ac, dc
    }

    var isEmpty: Bool { ac.sessions == 0 && dc.sessions == 0 }
}

struct ChargingCurveSeries: Codable {
    let sessions: Int
    /// Je Ladung und ganzem Prozent ein Punkt `[Akkustand, kW]`.
    let points: [[Double]]
    let maxPowerKw: Double?
    let steps: [ChargingCurveStep]

    enum CodingKeys: String, CodingKey {
        case sessions, points, steps
        case maxPowerKw = "max_power_kw"
    }

    /// Wolkenpunkte als Tupel, Unvollstaendiges faellt weg.
    var cloud: [(soc: Double, powerKw: Double)] {
        points.compactMap { $0.count >= 2 ? (soc: $0[0], powerKw: $0[1]) : nil }
    }
}

struct ChargingCurveStep: Codable, Identifiable {
    var id: Int { socFrom }
    let socFrom: Int
    let socTo: Int
    let avgPowerKw: Double
    let sessions: Int

    enum CodingKeys: String, CodingKey {
        case socFrom = "soc_from"
        case socTo = "soc_to"
        case avgPowerKw = "avg_power_kw"
        case sessions
    }

    var midSoc: Double { Double(socFrom + socTo) / 2 }
}
