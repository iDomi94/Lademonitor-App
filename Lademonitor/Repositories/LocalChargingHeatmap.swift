import Foundation

/// Tools → "Wann du lädst": Ladebeginne je Wochentag und Stunde.
///
/// Rein lokal gerechnet aus den gespiegelten Ladevorgaengen, also auch im
/// Local-Only-Modus - der Server ist nicht beteiligt. Gezaehlt wird der
/// BEGINN eines Vorgangs in Ortszeit (wie `startTime` ueberall liegt).
///
/// Ausgelassen werden Importe ohne Uhrzeit: der Spritmonitor-Import setzt
/// 00:00, beim Wort genommen staende sonst ein Grossteil der alten Ladungen
/// in der Mitternachtsspalte. Sie werden gezaehlt und unter dem Raster
/// genannt, nicht still verworfen.
enum LocalChargingHeatmap {
    struct Result: Equatable {
        /// 7 x 24, Zeile 0 = Montag, Spalte = Stunde des Ladebeginns.
        var counts: [[Int]]
        /// Gezaehlte Ladebeginne.
        var total: Int
        /// Im Filter, aber ohne Uhrzeit (Import mit 00:00) - nicht gezaehlt.
        var withoutTime: Int

        var maxCount: Int { counts.flatMap { $0 }.max() ?? 0 }

        static let empty = Result(
            counts: Array(repeating: Array(repeating: 0, count: 24), count: 7),
            total: 0,
            withoutTime: 0
        )
    }

    struct Slot: Equatable {
        let weekday: Int // 0 = Montag
        let hour: Int
        let count: Int
    }

    static func compute(
        sessions: [ChargingSession],
        vehicleId: String?,
        chargingType: ChargingType?,
        since: Date?,
        calendar: Calendar = .current
    ) -> Result {
        var result = Result.empty
        for session in sessions {
            if let vehicleId, session.vehicleId != vehicleId { continue }
            if let chargingType, session.chargingType != chargingType { continue }
            if let since, session.startTime < since { continue }
            guard hasTime(session, calendar: calendar) else {
                result.withoutTime += 1
                continue
            }
            let row = weekdayIndex(session.startTime, calendar: calendar)
            let hour = calendar.component(.hour, from: session.startTime)
            result.counts[row][hour] += 1
            result.total += 1
        }
        return result
    }

    /// Montag = 0 ... Sonntag = 6, unabhaengig vom Wochenbeginn des Kalenders.
    static func weekdayIndex(_ date: Date, calendar: Calendar = .current) -> Int {
        (calendar.component(.weekday, from: date) + 5) % 7
    }

    /// Importe tragen ohne Uhrzeit genau 00:00:00.
    static func hasTime(_ session: ChargingSession, calendar: Calendar = .current) -> Bool {
        guard session.source == .importSource else { return true }
        let parts = calendar.dateComponents([.hour, .minute, .second], from: session.startTime)
        return !(parts.hour == 0 && parts.minute == 0 && parts.second == 0)
    }

    /// Die haeufigsten Zellen, bei Gleichstand frueher in der Woche zuerst.
    static func topSlots(_ result: Result, limit: Int = 3) -> [Slot] {
        var slots: [Slot] = []
        for weekday in 0..<7 {
            for hour in 0..<24 where result.counts[weekday][hour] > 0 {
                slots.append(Slot(weekday: weekday, hour: hour, count: result.counts[weekday][hour]))
            }
        }
        return Array(
            slots.sorted { lhs, rhs in
                if lhs.count != rhs.count { return lhs.count > rhs.count }
                if lhs.weekday != rhs.weekday { return lhs.weekday < rhs.weekday }
                return lhs.hour < rhs.hour
            }
            .prefix(limit)
        )
    }

    /// Wochentagsnamen in der Sprache des Geraets, Montag zuerst.
    static func weekdaySymbols(short: Bool, calendar: Calendar = .current) -> [String] {
        let symbols = short ? calendar.shortWeekdaySymbols : calendar.weekdaySymbols
        // Calendar zaehlt ab Sonntag.
        return Array(symbols[1...]) + [symbols[0]]
    }
}
