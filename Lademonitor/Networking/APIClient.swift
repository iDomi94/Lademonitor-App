import Foundation
import os

private let apiLog = Logger(subsystem: "Lademonitor", category: "API")

enum APIError: LocalizedError {
    case notConfigured
    case invalidResponse
    case server(statusCode: Int, message: String)
    case decoding(Error)
    case network(Error)

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return String(localized: "Keine Server-URL konfiguriert. Bitte in den Einstellungen eintragen.")
        case .invalidResponse:
            return String(localized: "Ungültige Antwort vom Server.")
        case .server(let code, let message):
            return String(localized: "Serverfehler (\(code)): \(message)")
        // Ohne den technischen Text des Fehlers (Feld-/Typnamen, URLSession-Codes) - der
        // sagt dem Nutzer nichts und liest sich wie Interna. Er landet stattdessen im Log.
        case .decoding:
            return String(localized: "Die Antwort des Servers passt nicht zu dieser App-Version. Bitte App und Server auf den neuesten Stand bringen.")
        case .network(let err):
            if (err as? URLError)?.code == .timedOut {
                return String(localized: "Der Server antwortet nicht. Bitte später erneut versuchen.")
            }
            return String(localized: "Server nicht erreichbar. Bitte Internetverbindung und Server-Adresse prüfen.")
        }
    }

    /// Text fuer die Oberflaeche, nie eine rohe Fehlermeldung. Bei einem Serverfehler ist
    /// das dessen eigenes `detail` (fuer Menschen geschrieben, z.B. "Passwort falsch") -
    /// ausser bei internen Fehlern oder einer Antwort, die gar keine Meldung ist
    /// (HTML-Fehlerseite eines Reverse Proxys).
    static func userMessage(for error: Error) -> String {
        switch error {
        case let APIError.decoding(underlying), let APIError.network(underlying):
            apiLog.error("API-Fehler: \(String(describing: underlying), privacy: .public)")
            return (error as? APIError)?.errorDescription ?? ""
        case let APIError.server(code, message):
            let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
            if code >= 500 || trimmed.isEmpty || trimmed.hasPrefix("<") {
                return String(localized: "Auf dem Server ist ein Fehler aufgetreten. Bitte später erneut versuchen.")
            }
            return message
        case let apiError as APIError:
            return apiError.errorDescription ?? String(localized: "Etwas ist schiefgelaufen. Bitte erneut versuchen.")
        default:
            apiLog.error("Unerwarteter Fehler: \(String(describing: error), privacy: .public)")
            return String(localized: "Etwas ist schiefgelaufen. Bitte erneut versuchen.")
        }
    }
}

final class APIClient {
    static let shared = APIClient()
    private init() {}

    private var decoder: JSONDecoder {
        let d = JSONDecoder()
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let fallback = ISO8601DateFormatter()
        fallback.formatOptions = [.withInternetDateTime]
        d.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let raw = try container.decode(String.self)
            if let date = formatter.date(from: raw) { return date }
            if let date = fallback.date(from: raw) { return date }
            // Backend liefert teils "YYYY-MM-DDTHH:MM:SS" ohne Zeitzone (naive datetime),
            // ggf. mit Sekundenbruchteilen (z.B. Postgres/SQLAlchemy:
            // "2026-08-11T19:55:48.123456"). Diese Wanduhrzeit ist als lokale Zeit
            // gemeint, daher in der aktuellen Zeitzone interpretieren – sonst wird
            // z.B. 00:00 als UTC gelesen und in Deutschland (Sommer UTC+2)
            // faelschlich als 02:00 angezeigt.
            let plain = DateFormatter()
            plain.locale = Locale(identifier: "en_US_POSIX")
            plain.timeZone = TimeZone.current
            for format in ["yyyy-MM-dd'T'HH:mm:ss.SSSSSS",
                           "yyyy-MM-dd'T'HH:mm:ss.SSS",
                           "yyyy-MM-dd'T'HH:mm:ss"] {
                plain.dateFormat = format
                if let date = plain.date(from: raw) { return date }
            }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unbekanntes Datumsformat: \(raw)")
        }
        return d
    }

    private var encoder: JSONEncoder {
        let e = JSONEncoder()
        // Naive Zeitstempel (ohne Offset) als lokale Wanduhrzeit senden, passend
        // zur Interpretation beim Decodieren und zur Anzeige.
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        formatter.timeZone = TimeZone.current
        e.dateEncodingStrategy = .formatted(formatter)
        return e
    }

    /// Baut einen Request auf einen Pfad, der auch einen Query-String enthalten darf.
    ///
    /// `appendingPathComponent` behandelt sein Argument als EINEN Pfadbestandteil
    /// und prozentkodiert alles, was darin nicht erlaubt ist - aus
    /// "/api/sessions?vehicle_id=x" wird also ".../api/sessions%3Fvehicle_id=x",
    /// und der Server sieht einen unbekannten Pfad statt eines Filters. Deshalb
    /// wird ein "?" hier vorher abgetrennt und ueber URLComponents als echter
    /// Query gesetzt.
    /// `idempotencyKey`: lokale ID beim Anlegen. Kommt die Antwort nicht an und
    /// der Sync wiederholt das POST, liefert der Server (ab 0.51.0) die schon
    /// angelegte Zeile statt einer Dublette. Aeltere Server ignorieren den Header.
    private func makeRequest(path: String, method: String = "GET", body: Data? = nil, authenticated: Bool = true, idempotencyKey: String? = nil) throws -> URLRequest {
        guard let base = AppSettings.shared.serverURL else { throw APIError.notConfigured }
        let parts = path.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        var url = base.appendingPathComponent(String(parts[0]))
        if parts.count > 1, !parts[1].isEmpty {
            guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
                throw APIError.invalidResponse
            }
            components.percentEncodedQuery = String(parts[1])
            guard let combined = components.url else { throw APIError.invalidResponse }
            url = combined
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // Auth-Token zentral anhaengen, damit alle bestehenden Endpunkte ihn
        // automatisch mitschicken. Fuer Login/Registrierung: authenticated = false.
        if authenticated, let token = KeychainStore.shared.readToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let idempotencyKey {
            request.setValue(idempotencyKey, forHTTPHeaderField: "Idempotency-Key")
        }
        request.httpBody = body
        request.timeoutInterval = 15
        return request
    }

    private func send<T: Decodable>(_ request: URLRequest) async throws -> T {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw APIError.network(error)
        }
        try validate(response, data: data, request: request)
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIError.decoding(error)
        }
    }

    private func sendNoContent(_ request: URLRequest) async throws {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw APIError.network(error)
        }
        try validate(response, data: data, request: request)
    }

    /// Prueft den HTTP-Status. Bei 401 auf einem authentifizierten Request gilt die
    /// Session als ungueltig -> Token verwerfen und zurueck zum Login.
    private func validate(_ response: URLResponse, data: Data, request: URLRequest) throws {
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            if http.statusCode == 401, request.value(forHTTPHeaderField: "Authorization") != nil {
                Task { @MainActor in SessionManager.shared.invalidateSession() }
            }
            throw APIError.server(statusCode: http.statusCode, message: message(from: data))
        }
    }

    /// Fehlermeldung aus einer `{ "detail": ... }`-Antwort extrahieren.
    private func message(from data: Data) -> String {
        struct Detail: Decodable { let detail: String }
        if let parsed = try? JSONDecoder().decode(Detail.self, from: data), !parsed.detail.isEmpty {
            return parsed.detail
        }
        return String(data: data, encoding: .utf8) ?? "unbekannt"
    }

    // MARK: - Auth

    func register(username: String, password: String, email: String? = nil) async throws -> AuthResponse {
        let body = try JSONEncoder().encode(
            RegisterCredentials(username: username, password: password, email: email)
        )
        return try await send(try makeRequest(path: "/api/auth/register", method: "POST", body: body, authenticated: false))
    }

    /// `identifier` ist Nutzername ODER E-Mail-Adresse. Das JSON-Feld heisst
    /// serverseitig weiterhin `username` (siehe schemas.LoginRequest) - der Name
    /// wurde bewusst nicht geaendert, damit bestehende Clients weiterlaufen.
    func login(identifier: String, password: String) async throws -> AuthResponse {
        let body = try JSONEncoder().encode(AuthCredentials(username: identifier, password: password))
        return try await send(try makeRequest(path: "/api/auth/login", method: "POST", body: body, authenticated: false))
    }

    func logout() async throws {
        try await sendNoContent(try makeRequest(path: "/api/auth/logout", method: "POST"))
    }

    func fetchMe() async throws -> AuthUser {
        try await send(try makeRequest(path: "/api/auth/me"))
    }

    // MARK: - Konto (Server ab 0.14.0)

    /// Aendert das eigene Passwort und gibt den neuen Zugang zurueck.
    ///
    /// Der Server verwirft dabei ALLE Sitzungen des Nutzers - auch die eigene -
    /// und stellt sofort eine neue aus. Seit Server 0.14.1 liefert er den neuen
    /// Token in der Antwort mit (wie Login und Registrierung); vorher gab es nur
    /// ein Cookie fuer die Web-Oberflaeche und ein Bearer-Client musste sich mit
    /// dem neuen Passwort ein zweites Mal anmelden.
    func changePassword(currentPassword: String, newPassword: String) async throws -> AuthResponse {
        let body = try JSONEncoder().encode(
            PasswordChangePayload(currentPassword: currentPassword, newPassword: newPassword)
        )
        return try await send(try makeRequest(path: "/api/auth/password", method: "PUT", body: body))
    }

    /// Setzt oder entfernt (`email == nil`) die eigene Adresse. Eine geaenderte
    /// Adresse gilt danach als unbestaetigt; der Server verschickt automatisch
    /// einen Bestaetigungslink, sofern der Mailversand eingerichtet ist.
    func updateEmail(_ email: String?, currentPassword: String) async throws -> AuthUser {
        let body = try JSONEncoder().encode(
            EmailUpdatePayload(email: email, currentPassword: currentPassword)
        )
        return try await send(try makeRequest(path: "/api/auth/email", method: "PUT", body: body))
    }

    func resendEmailVerification() async throws {
        try await sendNoContent(try makeRequest(path: "/api/auth/email/verify/resend", method: "POST"))
    }

    /// Loescht das eigene Konto unwiderruflich, inkl. aller eigenen Daten auf
    /// dem Server (Fahrzeuge, Ladevorgaenge, Anbieter, Ladeorte, ...).
    func deleteAccount(currentPassword: String) async throws {
        let body = try JSONEncoder().encode(AccountDeletePayload(currentPassword: currentPassword))
        try await sendNoContent(try makeRequest(path: "/api/auth/me", method: "DELETE", body: body))
    }

    func updateNotifications(_ payload: NotificationSettingsPayload) async throws -> AuthUser {
        let body = try JSONEncoder().encode(payload)
        return try await send(try makeRequest(path: "/api/auth/notifications", method: "PUT", body: body))
    }

    /// Fordert einen Link zum Zuruecksetzen an. Der Server antwortet BEWUSST
    /// immer mit 204 - auch bei unbekanntem Konto, fehlender oder unbestaetigter
    /// Adresse. Jede Unterscheidung waere ein Verzeichnis aller Nutzernamen und
    /// Adressen dieses Servers. Die App darf daraus also nichts ableiten und
    /// zeigt in jedem Fall dieselbe Meldung.
    func requestPasswordReset(identifier: String) async throws {
        let body = try JSONEncoder().encode(PasswordResetRequestPayload(identifier: identifier))
        try await sendNoContent(
            try makeRequest(path: "/api/auth/password-reset/request", method: "POST", body: body, authenticated: false)
        )
    }

    // MARK: - Health

    func checkHealth() async throws -> Bool {
        let request = try makeRequest(path: "/health")
        struct Health: Decodable { let status: String }
        let result: Health = try await send(request)
        return result.status == "ok"
    }

    /// Version des Servers aus `/health` (seit jeher Teil der Antwort), fuer
    /// ServerCapabilities.
    func fetchServerVersion() async throws -> String? {
        let request = try makeRequest(path: "/health")
        struct Health: Decodable { let version: String? }
        let result: Health = try await send(request)
        return result.version
    }

    // MARK: - Vehicles

    func fetchVehicles() async throws -> [Vehicle] {
        try await send(try makeRequest(path: "/api/vehicles"))
    }

    func createVehicle(_ payload: VehiclePayload, idempotencyKey: String? = nil) async throws -> Vehicle {
        let body = try encoder.encode(payload)
        return try await send(try makeRequest(path: "/api/vehicles", method: "POST", body: body, idempotencyKey: idempotencyKey))
    }

    func updateVehicle(id: String, _ payload: VehiclePayload) async throws -> Vehicle {
        let body = try encoder.encode(payload)
        return try await send(try makeRequest(path: "/api/vehicles/\(id)", method: "PATCH", body: body))
    }

    /// Achtung: Loescht serverseitig kaskadierend alle zugehoerigen Ladevorgaenge.
    func deleteVehicle(id: String) async throws {
        try await sendNoContent(try makeRequest(path: "/api/vehicles/\(id)", method: "DELETE"))
    }

    // MARK: - Providers

    func fetchProviders() async throws -> [Provider] {
        try await send(try makeRequest(path: "/api/providers"))
    }

    func createProvider(_ payload: ProviderPayload, idempotencyKey: String? = nil) async throws -> Provider {
        let body = try encoder.encode(payload)
        return try await send(try makeRequest(path: "/api/providers", method: "POST", body: body, idempotencyKey: idempotencyKey))
    }

    func updateProvider(id: String, _ payload: ProviderPayload) async throws -> Provider {
        let body = try encoder.encode(payload)
        return try await send(try makeRequest(path: "/api/providers/\(id)", method: "PATCH", body: body))
    }

    func deleteProvider(id: String) async throws {
        try await sendNoContent(try makeRequest(path: "/api/providers/\(id)", method: "DELETE"))
    }

    // MARK: - Grundgebuehren (Server ab 0.27.0)
    //
    // Ein aelterer Server antwortet hier mit 404 - der SyncService faengt das
    // ab und laesst die Gebuehren dann lokal liegen, statt den Sync scheitern
    // zu lassen.

    func fetchProviderFees() async throws -> [ProviderFee] {
        try await send(try makeRequest(path: "/api/provider-fees"))
    }

    func createProviderFee(_ payload: ProviderFeePayload, idempotencyKey: String? = nil) async throws -> ProviderFee {
        let body = try encoder.encode(payload)
        return try await send(try makeRequest(path: "/api/provider-fees", method: "POST", body: body, idempotencyKey: idempotencyKey))
    }

    func updateProviderFee(id: String, _ payload: ProviderFeePayload) async throws -> ProviderFee {
        let body = try encoder.encode(payload)
        return try await send(try makeRequest(path: "/api/provider-fees/\(id)", method: "PATCH", body: body))
    }

    func deleteProviderFee(id: String) async throws {
        try await sendNoContent(try makeRequest(path: "/api/provider-fees/\(id)", method: "DELETE"))
    }

    // MARK: - Fahrzeugkosten (Server ab 0.32.0)
    //
    // Wie bei den Grundgebuehren: ein aelterer Server antwortet mit 404, der
    // SyncService laesst die Kosten dann lokal liegen.

    func fetchVehicleCosts() async throws -> [VehicleCost] {
        try await send(try makeRequest(path: "/api/vehicle-costs"))
    }

    func createVehicleCost(_ payload: VehicleCostPayload, idempotencyKey: String? = nil) async throws -> VehicleCost {
        let body = try encoder.encode(payload)
        return try await send(try makeRequest(path: "/api/vehicle-costs", method: "POST", body: body, idempotencyKey: idempotencyKey))
    }

    func updateVehicleCost(id: String, _ payload: VehicleCostPayload) async throws -> VehicleCost {
        let body = try encoder.encode(payload)
        return try await send(try makeRequest(path: "/api/vehicle-costs/\(id)", method: "PATCH", body: body))
    }

    func deleteVehicleCost(id: String) async throws {
        try await sendNoContent(try makeRequest(path: "/api/vehicle-costs/\(id)", method: "DELETE"))
    }

    // MARK: - Erstattungssaetze Dienstwagen (Server ab 0.35.0)
    //
    // Wie bei den Fahrzeugkosten: ein aelterer Server antwortet mit 404, der
    // SyncService laesst die Saetze dann lokal liegen. Den Bericht selbst
    // (/api/reimbursement/report) benutzt die App bewusst nicht - sie rechnet
    // ihn lokal (LocalReimbursementCalculator), auch im Server-Modus.

    func fetchReimbursementRates() async throws -> [ReimbursementRate] {
        try await send(try makeRequest(path: "/api/reimbursement/rates"))
    }

    func createReimbursementRate(_ payload: ReimbursementRatePayload, idempotencyKey: String? = nil) async throws -> ReimbursementRate {
        let body = try encoder.encode(payload)
        return try await send(try makeRequest(path: "/api/reimbursement/rates", method: "POST", body: body, idempotencyKey: idempotencyKey))
    }

    func updateReimbursementRate(id: String, _ payload: ReimbursementRatePayload) async throws -> ReimbursementRate {
        let body = try encoder.encode(payload)
        return try await send(try makeRequest(path: "/api/reimbursement/rates/\(id)", method: "PATCH", body: body))
    }

    func deleteReimbursementRate(id: String) async throws {
        try await sendNoContent(try makeRequest(path: "/api/reimbursement/rates/\(id)", method: "DELETE"))
    }

    // MARK: - Erinnerungen (Server ab 0.33.0)
    //
    // Wie bei den Fahrzeugkosten: ein aelterer Server antwortet mit 404, der
    // SyncService laesst die Erinnerungen dann lokal liegen. `/complete`
    // benutzt die App bewusst nicht (siehe ReminderPayload).

    func fetchReminders() async throws -> [Reminder] {
        try await send(try makeRequest(path: "/api/reminders"))
    }

    func createReminder(_ payload: ReminderPayload, idempotencyKey: String? = nil) async throws -> Reminder {
        let body = try encoder.encode(payload)
        return try await send(try makeRequest(path: "/api/reminders", method: "POST", body: body, idempotencyKey: idempotencyKey))
    }

    func updateReminder(id: String, _ payload: ReminderPayload) async throws -> Reminder {
        let body = try encoder.encode(payload)
        return try await send(try makeRequest(path: "/api/reminders/\(id)", method: "PATCH", body: body))
    }

    func deleteReminder(id: String) async throws {
        try await sendNoContent(try makeRequest(path: "/api/reminders/\(id)", method: "DELETE"))
    }

    // MARK: - Vergleichsfahrzeug (Server ab 0.36.0)
    //
    // Ein aelterer Server antwortet mit 404, der SyncService laesst das
    // Vergleichsfahrzeug dann lokal (und dirty) liegen. Den Rueckblick selbst
    // (/api/stats/review) benutzt die App bewusst nicht - sie rechnet ihn
    // lokal (LocalReviewCalculator), auch im Server-Modus.

    func fetchComparisonVehicle() async throws -> ComparisonVehicle {
        try await send(try makeRequest(path: "/api/combustion-vehicle"))
    }

    func updateComparisonVehicle(_ payload: ComparisonVehiclePayload) async throws -> ComparisonVehicle {
        let body = try JSONEncoder().encode(payload)
        return try await send(try makeRequest(path: "/api/combustion-vehicle", method: "PUT", body: body))
    }

    // MARK: - Locations

    func fetchLocations() async throws -> [ChargingLocation] {
        try await send(try makeRequest(path: "/api/locations"))
    }

    func createLocation(_ payload: LocationPayload, idempotencyKey: String? = nil) async throws -> ChargingLocation {
        let body = try encoder.encode(payload)
        return try await send(try makeRequest(path: "/api/locations", method: "POST", body: body, idempotencyKey: idempotencyKey))
    }

    func updateLocation(id: String, _ payload: LocationPayload) async throws -> ChargingLocation {
        let body = try encoder.encode(payload)
        return try await send(try makeRequest(path: "/api/locations/\(id)", method: "PATCH", body: body))
    }

    func deleteLocation(id: String) async throws {
        try await sendNoContent(try makeRequest(path: "/api/locations/\(id)", method: "DELETE"))
    }

    // MARK: - Geocoding

    /// Freitext-Adresssuche (Forward-Geocoding). Leeres Array = keine Treffer.
    ///
    /// Baut den Request ueber URLComponents, damit der Suchtext korrekt
    /// prozentkodiert wird, haengt den Auth-Token aber wie ueberall sonst
    /// explizit an. Der Endpunkt liegt hinter der Anmeldepflicht (in main.py
    /// haengt an jedem Router ein `Depends(get_current_user)`).
    ///
    /// Ohne den Header funktionierte der Aufruf zwar meistens trotzdem - der
    /// Server setzt beim Login zusaetzlich ein `session_token`-Cookie, und
    /// `URLSession.shared` schickt Cookies automatisch mit. Genau das ist das
    /// Problem: die Adresssuche haengt dann als einziger Aufruf an einem
    /// impliziten Nebenweg statt am Token aus dem Keychain. Sie faellt aus,
    /// sobald der Cookie-Speicher leer ist (Neuinstallation, aus einem Backup
    /// wiederhergestellte App), und die 401-Behandlung in `validate` greift
    /// nicht, weil die nur bei gesetztem Authorization-Header anschlaegt - eine
    /// serverseitig beendete Sitzung erschiene hier also als nackter
    /// "Serverfehler (401)", statt zurueck zum Login zu fuehren.
    func forwardGeocode(query: String) async throws -> [GeocodeResult] {
        guard let base = AppSettings.shared.serverURL else { throw APIError.notConfigured }
        guard var components = URLComponents(
            url: base.appendingPathComponent("/api/geocode/forward"),
            resolvingAgainstBaseURL: false
        ) else { throw APIError.invalidResponse }
        components.queryItems = [URLQueryItem(name: "query", value: query)]
        guard let url = components.url else { throw APIError.invalidResponse }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = KeychainStore.shared.readToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.timeoutInterval = 15
        return try await send(request)
    }

    // MARK: - Sessions

    func fetchSessions(vehicleId: String? = nil, needsReview: Bool? = nil) async throws -> [ChargingSession] {
        var path = "/api/sessions"
        var query: [String] = []
        if let vehicleId { query.append("vehicle_id=\(vehicleId)") }
        if let needsReview { query.append("needs_review=\(needsReview)") }
        if !query.isEmpty { path += "?" + query.joined(separator: "&") }
        return try await send(try makeRequest(path: path))
    }

    func createSession(_ payload: ChargingSessionPayload, idempotencyKey: String? = nil) async throws -> ChargingSession {
        let body = try encoder.encode(payload)
        let request = try makeRequest(path: "/api/sessions", method: "POST", body: body, idempotencyKey: idempotencyKey)
        return try await send(request)
    }

    func updateSession(id: String, _ payload: ChargingSessionPayload) async throws -> ChargingSession {
        let body = try encoder.encode(payload)
        let request = try makeRequest(path: "/api/sessions/\(id)", method: "PATCH", body: body)
        return try await send(request)
    }

    func deleteSession(id: String) async throws {
        let request = try makeRequest(path: "/api/sessions/\(id)", method: "DELETE")
        try await sendNoContent(request)
    }

    // MARK: - Sync

    /// Serverseitige Loeschungen seit `since` (der `server_time`-Wert des
    /// vorherigen Aufrufs, roh durchgereicht - siehe DeletionsResponse).
    /// Ohne `since` kommen alle - das ist der erste Abgleich eines Geraets.
    func fetchDeletions(since: String? = nil) async throws -> DeletionsResponse {
        var path = "/api/sync/deletions"
        if let since, !since.isEmpty {
            let encoded = since.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? since
            path += "?since=\(encoded)"
        }
        return try await send(try makeRequest(path: path))
    }

    // MARK: - Stats

    func fetchStatsSummary(vehicleId: String? = nil) async throws -> StatsSummary {
        var path = "/api/stats/summary"
        if let vehicleId { path += "?vehicle_id=\(vehicleId)" }
        return try await send(try makeRequest(path: path))
    }

    // MARK: - Reifen

    /// Reifensaetze, neueste Montage zuerst. Nur im Server-Modus - Reifen sind
    /// bewusst nicht Teil des lokalen Spiegels (siehe TireModels.swift).
    /// Kodiert einen Body genau wie die uebrigen Aufrufe - fuer die
    /// Warteschlange, die den fertigen Request speichert (TireOutbox).
    func encodeBody<T: Encodable>(_ value: T) throws -> Data {
        try encoder.encode(value)
    }

    /// Spielt einen gespeicherten Request aus der Warteschlange ab. Die Antwort
    /// wird nicht gebraucht - die Ansicht laedt danach ohnehin neu.
    func sendQueued(method: String, path: String, body: Data?, idempotencyKey: String?) async throws {
        try await sendNoContent(try makeRequest(path: path, method: method, body: body, idempotencyKey: idempotencyKey))
    }

    func fetchTireSets(vehicleId: String? = nil) async throws -> [TireSet] {
        let path = "/api/tires" + (vehicleId.map { "?vehicle_id=\($0)" } ?? "")
        return try await send(try makeRequest(path: path))
    }

    func createTireSet(_ payload: TireSetPayload, idempotencyKey: String? = nil) async throws -> TireSet {
        let body = try encoder.encode(payload)
        return try await send(try makeRequest(path: "/api/tires", method: "POST", body: body, idempotencyKey: idempotencyKey))
    }

    func updateTireSet(id: String, _ payload: TireSetPayload) async throws -> TireSet {
        let body = try encoder.encode(payload)
        return try await send(try makeRequest(path: "/api/tires/\(id)", method: "PATCH", body: body))
    }

    func deleteTireSet(id: String) async throws {
        try await sendNoContent(try makeRequest(path: "/api/tires/\(id)", method: "DELETE"))
    }

    /// Profilmessungen, neueste zuerst (Server ab 0.30.0).
    func fetchTreadMeasurements(vehicleId: String? = nil) async throws -> [TireTreadMeasurement] {
        let path = "/api/tires/tread" + (vehicleId.map { "?vehicle_id=\($0)" } ?? "")
        return try await send(try makeRequest(path: path))
    }

    func createTreadMeasurement(tireSetId: String, _ payload: TreadMeasurementPayload, idempotencyKey: String? = nil) async throws -> TireTreadMeasurement {
        let body = try encoder.encode(payload)
        return try await send(try makeRequest(path: "/api/tires/\(tireSetId)/tread", method: "POST", body: body, idempotencyKey: idempotencyKey))
    }

    func deleteTreadMeasurement(id: String) async throws {
        try await sendNoContent(try makeRequest(path: "/api/tires/tread/\(id)", method: "DELETE"))
    }

    /// Laufleistung, Dauer und Alter je Montage und je Satz.
    func fetchTireOverview(vehicleId: String? = nil) async throws -> TireOverview {
        let path = "/api/tires/overview" + (vehicleId.map { "?vehicle_id=\($0)" } ?? "")
        return try await send(try makeRequest(path: path))
    }

    /// Temperaturbereinigter Verbrauchsvergleich der Saetze.
    func fetchTireComparison(vehicleId: String? = nil) async throws -> TireComparison {
        let path = "/api/tires/comparison" + (vehicleId.map { "?vehicle_id=\($0)" } ?? "")
        return try await send(try makeRequest(path: path))
    }

    /// Verbrauch gegen Aussentemperatur (Streudiagramm, Klassenmittel,
    /// Ausgleichsgerade, Jahreszeiten). Nur im Server-Modus verfuegbar - die
    /// Rechnung liegt bewusst allein auf dem Server, siehe `TemperatureStats`.
    ///
    /// Der Zeitraumfilter geht hier als `start_date`/`end_date` an den Server
    /// (reines Datum, keine Uhrzeit) - anders als bei der Zusammenfassung, die
    /// aus dem lokalen Spiegel kommt und dort gefiltert wird.
    func fetchTemperatureStats(vehicleId: String? = nil,
                               dateRange: ClosedRange<Date>? = nil) async throws -> TemperatureStats {
        var items: [String] = []
        if let vehicleId { items.append("vehicle_id=\(vehicleId)") }
        if let dateRange {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = TimeZone.current
            f.dateFormat = "yyyy-MM-dd"
            items.append("start_date=\(f.string(from: dateRange.lowerBound))")
            items.append("end_date=\(f.string(from: dateRange.upperBound))")
        }
        let path = "/api/stats/temperature" + (items.isEmpty ? "" : "?" + items.joined(separator: "&"))
        return try await send(try makeRequest(path: path))
    }

    /// Mehrverbrauch je Fahrt nach Tempo und Temperatur (Server ab 0.47.0).
    /// Nur im Server-Modus - siehe `DriveBreakdownStats`.
    func fetchDriveBreakdown(vehicleId: String) async throws -> DriveBreakdownStats {
        try await send(try makeRequest(path: "/api/stats/drive-breakdown?vehicle_id=\(vehicleId)"))
    }

    /// Akku-Index und Ladeverluste je Fahrzeug (Server ab 0.28.0). Nur im
    /// Server-Modus - siehe `BatteryStats`.
    func fetchBatteryStats() async throws -> BatteryStats {
        try await send(try makeRequest(path: "/api/stats/battery"))
    }

    /// Ladekurve eines Vorgangs (Server ab 0.60.0). `nil`, wenn der Vorgang
    /// keine hat (404) - das ist der Normalfall bei Handeintraegen und BMW.
    func fetchSessionCurve(sessionId: String) async throws -> SessionChargeCurve? {
        do {
            return try await send(try makeRequest(path: "/api/sessions/\(sessionId)/curve"))
        } catch APIError.server(let code, _) where code == 404 {
            return nil
        }
    }

    /// Leistung ueber dem Akkustand aus allen Ladekurven (Server ab 0.60.0).
    func fetchChargingCurveProfile(vehicleId: String? = nil) async throws -> ChargingCurveProfile {
        let path = "/api/stats/charging-curve" + (vehicleId.map { "?vehicle_id=\($0)" } ?? "")
        return try await send(try makeRequest(path: path))
    }

    // MARK: - Datenqualitaet (Server ab 0.59.0)

    func fetchDataQuality() async throws -> DataQualityReport {
        try await send(try makeRequest(path: "/api/data-quality"))
    }

    /// "Als geprüft markieren": merkt sich die aktuellen Funde einer Pruefung.
    func markDataQualityReviewed(check: String) async throws {
        try await sendNoContent(try makeRequest(path: "/api/data-quality/\(check)/review", method: "POST"))
    }

    /// Hebt "geprüft" fuer eine Pruefung wieder auf.
    func unmarkDataQualityReviewed(check: String) async throws {
        try await sendNoContent(try makeRequest(path: "/api/data-quality/\(check)/review", method: "DELETE"))
    }

    /// Fuehrt zwei Vorgaenge zusammen; `dropId` wird auf dem Server geloescht
    /// (Grabstein, der naechste Sync raeumt ihn auch lokal weg).
    func mergeDuplicateSessions(keepId: String, dropId: String) async throws {
        struct Body: Encodable { let keep_id: String; let drop_id: String }
        let body = try encodeBody(Body(keep_id: keepId, drop_id: dropId))
        try await sendNoContent(try makeRequest(path: "/api/data-quality/merge", method: "POST", body: body))
    }

    func undoDataQualityMerge(id: String) async throws {
        try await sendNoContent(try makeRequest(path: "/api/data-quality/merge/\(id)/undo", method: "POST"))
    }

    /// Verwirft den offenen Vorgang einer Quelle bzw. die HA-Startmeldung.
    func discardOpenSession(source: String, vehicleId: String) async throws {
        struct Body: Encodable { let source: String; let vehicle_id: String }
        let body = try encodeBody(Body(source: source, vehicle_id: vehicleId))
        try await sendNoContent(try makeRequest(path: "/api/data-quality/discard-open", method: "POST", body: body))
    }

    /// Laufende Ladevorgaenge (Server ab 0.45.0). Nur im Server-Modus - siehe
    /// `ActiveCharging`.
    func fetchActiveSessions() async throws -> [ActiveCharging] {
        try await send(try makeRequest(path: "/api/sessions/active"))
    }
}
