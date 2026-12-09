import Foundation

/// Datenqualitaet aus `GET /api/data-quality` (Server ab 0.59.0). Nur im
/// Server-Modus: die Pruefungen rechnet allein der Server (`data_quality.py`),
/// die App zeigt die Funde nur an und loest die Reparaturen dort aus.
///
/// Die Antwort traegt keine fertigen Saetze, sondern `reason` plus Werte - der
/// Text entsteht hier in der Sprache der App (`DataQualityFinding.text`).
struct DataQualityReport: Decodable {
    let checks: [DataQualityCheck]
    let importantCount: Int
    let infoCount: Int
    let merges: [DataQualityMergeEntry]

    enum CodingKeys: String, CodingKey {
        case checks
        case importantCount = "important_count"
        case infoCount = "info_count"
        case merges
    }
}

struct DataQualityCheck: Decodable, Identifiable {
    var id: String { check }
    /// consumption_missing, implausible, duplicates, stuck_open, master_data
    let check: String
    /// "important" oder "info"
    let severity: String
    let count: Int
    let reviewedCount: Int
    let findings: [DataQualityFinding]

    enum CodingKeys: String, CodingKey {
        case check, severity, count
        case reviewedCount = "reviewed_count"
        case findings
    }

    var isImportant: Bool { severity == "important" }

    var title: String {
        switch check {
        case "consumption_missing": return String(localized: "Verbrauch fehlt")
        case "implausible": return String(localized: "Unplausible Werte")
        case "duplicates": return String(localized: "Mögliche Dubletten")
        case "stuck_open": return String(localized: "Hängende Vorgänge")
        case "master_data": return String(localized: "Fehlende Stammdaten")
        default: return check
        }
    }

    var explanation: String {
        switch check {
        case "consumption_missing":
            return String(localized: "Diese Vorgänge haben keinen Verbrauch oder verhindern ihn beim nächsten Vorgang. Der Verbrauch braucht den km-Stand bei diesem und beim vorherigen Vorgang sowie die geladenen kWh.")
        case "implausible":
            return String(localized: "Werte, hinter denen oft ein Tippfehler steckt: SoC am Ende niedriger als am Anfang, Verbrauch unter 8 oder über 40 kWh/100 km, Preis über 1,50 €/kWh.")
        case "duplicates":
            return String(localized: "Zwei Vorgänge desselben Fahrzeugs, deren Ladezeiten sich überschneiden (ohne Endzeit: Beginn höchstens 3 Stunden auseinander). Beim Zusammenführen werden leere Felder des behaltenen Vorgangs aus dem anderen gefüllt.")
        case "stuck_open":
            return String(localized: "Eine Quelle meint seit über 48 Stunden, das Kabel stecke, oder die Quelle ist abgeschaltet und hält noch einen offenen Vorgang. Verwerfen löscht nur den gemerkten Zwischenstand, keinen Ladevorgang.")
        case "master_data":
            return String(localized: "Ohne Akkukapazität fehlen kWh-Schätzung, Ladeverluste und Reichweite. Ohne Anbieter fehlen Preisvorschlag, Zuhause/Unterwegs und Grundgebühren.")
        default: return ""
        }
    }
}

struct DataQualityFinding: Decodable, Identifiable {
    var id: String { key }
    let key: String
    let reason: String
    let sessionId: String?
    let vehicleId: String?
    let vehicle: String?
    let startTime: String?
    let odometerKm: Double?
    let previousOdometerKm: Double?
    let socStart: Double?
    let socEnd: Double?
    let consumption: Double?
    let pricePerKwh: Double?
    /// Quelle eines haengenden Vorgangs: myskoda, vwda, renault, ha
    let source: String?
    let lastCapturedAt: String?
    /// Nur bei Dubletten: beide Vorgaenge.
    let sessions: [DataQualitySessionSummary]?
    let suggestedKeepId: String?

    enum CodingKeys: String, CodingKey {
        case key, reason
        case sessionId = "session_id"
        case vehicleId = "vehicle_id"
        case vehicle
        case startTime = "start_time"
        case odometerKm = "odometer_km"
        case previousOdometerKm = "previous_odometer_km"
        case socStart = "soc_start"
        case socEnd = "soc_end"
        case consumption
        case pricePerKwh = "price_per_kwh"
        case source
        case lastCapturedAt = "last_captured_at"
        case sessions
        case suggestedKeepId = "suggested_keep_id"
    }

    /// Der Satz zum Fund, wie `quality.reason.*` in der Web-Oberflaeche.
    var text: String {
        let v = vehicle ?? "?"
        let date = DataQualityFormat.dateTime(startTime)
        switch reason {
        case "no_odometer":
            return String(localized: "\(v), \(date): kein km-Stand.")
        case "odometer_not_ascending":
            return String(localized: "\(v), \(date): km-Stand \(DataQualityFormat.km(odometerKm)) ist kleiner als beim Vorgang davor (\(DataQualityFormat.km(previousOdometerKm))).")
        case "no_energy":
            return String(localized: "\(v), \(date): keine geladenen kWh.")
        case "soc_reversed":
            return String(localized: "\(v), \(date): SoC von \(DataQualityFormat.number(socStart, digits: 0)) % auf \(DataQualityFormat.number(socEnd, digits: 0)) % gesunken.")
        case "consumption_low":
            return String(localized: "\(v), \(date): Verbrauch nur \(DataQualityFormat.number(consumption, digits: 1)) kWh/100 km.")
        case "consumption_high":
            return String(localized: "\(v), \(date): Verbrauch \(DataQualityFormat.number(consumption, digits: 1)) kWh/100 km.")
        case "price_high":
            return String(localized: "\(v), \(date): Preis \(DataQualityFormat.number(pricePerKwh, digits: 2)) €/kWh.")
        case "overlap":
            return String(localized: "\(v): zwei Vorgänge zur selben Zeit.")
        case "open_too_long":
            return String(localized: "\(v): \(sourceLabel) hält seit \(date) einen offenen Vorgang (letzter Bericht \(DataQualityFormat.dateTime(lastCapturedAt))).")
        case "open_source_disabled":
            return String(localized: "\(v): \(sourceLabel) ist abgeschaltet, hält aber noch einen offenen Vorgang seit \(date).")
        case "ha_report_stale":
            return String(localized: "\(v): Startmeldung aus Home Assistant vom \(date), das Ende kam nie an (letzte Meldung \(DataQualityFormat.dateTime(lastCapturedAt))).")
        case "no_capacity":
            return String(localized: "\(v): keine Akkukapazität eingetragen.")
        case "no_provider":
            return String(localized: "\(v), \(date): kein Anbieter.")
        default:
            return "\(v): \(reason)"
        }
    }

    var sourceLabel: String {
        switch source {
        case "myskoda": return "MyŠkoda"
        case "vwda": return String(localized: "VW-Datenportal")
        case "renault": return "Renault"
        case "ha": return "Home Assistant"
        default: return source ?? "?"
        }
    }

    /// Haengender Vorgang einer Quelle, der sich verwerfen laesst.
    var isDiscardable: Bool {
        ["open_too_long", "open_source_disabled", "ha_report_stale"].contains(reason)
            && source != nil && vehicleId != nil
    }
}

struct DataQualitySessionSummary: Decodable, Identifiable {
    let id: String
    let startTime: String?
    let endTime: String?
    let socStart: Double?
    let socEnd: Double?
    let energyKwh: Double?
    let energyIsEstimated: Bool?
    let odometerKm: Double?
    let priceTotal: Double?
    /// manual, automatic, import
    let source: String?
    let needsReview: Bool?

    enum CodingKeys: String, CodingKey {
        case id
        case startTime = "start_time"
        case endTime = "end_time"
        case socStart = "soc_start"
        case socEnd = "soc_end"
        case energyKwh = "energy_kwh"
        case energyIsEstimated = "energy_is_estimated"
        case odometerKm = "odometer_km"
        case priceTotal = "price_total"
        case source
        case needsReview = "needs_review"
    }

    var sourceLabel: String? {
        switch source {
        case "manual": return String(localized: "von Hand")
        case "automatic": return String(localized: "automatisch")
        case "import": return String(localized: "Import")
        default: return nil
        }
    }
}

struct DataQualityMergeEntry: Decodable, Identifiable {
    let id: String
    let createdAt: String?
    let keptId: String
    let droppedStartTime: String?
    let droppedEnergyKwh: Double?

    enum CodingKeys: String, CodingKey {
        case id
        case createdAt = "created_at"
        case keptId = "kept_id"
        case droppedStartTime = "dropped_start_time"
        case droppedEnergyKwh = "dropped_energy_kwh"
    }
}

/// Formatierung der Werte aus der Antwort. Zeiten kommen als naive Ortszeit
/// "YYYY-MM-DDTHH:MM" (bzw. mit Sekunden) und werden nur umformatiert.
enum DataQualityFormat {
    private static let parser: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone.current
        return f
    }()

    static func date(_ raw: String?) -> Date? {
        guard let raw else { return nil }
        // Sekunden und Bruchteile abschneiden: "2026-12-08T14:05:33.1" -> "2026-12-08T14:05"
        if raw.count >= 16, raw.contains("T") {
            parser.dateFormat = "yyyy-MM-dd'T'HH:mm"
            return parser.date(from: String(raw.prefix(16)))
        }
        parser.dateFormat = "yyyy-MM-dd"
        return parser.date(from: String(raw.prefix(10)))
    }

    static func dateTime(_ raw: String?) -> String {
        guard let date = date(raw) else { return raw ?? "–" }
        return date.formatted(date: .numeric, time: .shortened)
    }

    static func number(_ value: Double?, digits: Int) -> String {
        guard let value else { return "–" }
        return value.formatted(.number.precision(.fractionLength(digits)))
    }

    static func km(_ value: Double?) -> String {
        guard let value else { return "–" }
        return value.formatted(.number.precision(.fractionLength(0))) + " km"
    }
}
