import Foundation

extension Notification.Name {
    static let shLoggedOut = Notification.Name("shLoggedOut")
}

enum APIError: LocalizedError {
    case message(String)
    case loggedOut

    var errorDescription: String? {
        switch self {
        case .message(let m): return m
        case .loggedOut: return "Je bent uitgelogd. Log opnieuw in."
        }
    }
}

private struct APIErrorBody: Decodable {
    let error: String?
    let login: Bool?
}

/// Praat met de ShiftHost-server (…/api/v1/…). Alleen via https.
final class API {
    static let shared = API()
    static let defaultServer = "https://shifthost.eu/app"

    var server: String {
        get { UserDefaults.standard.string(forKey: "server") ?? API.defaultServer }
        set { UserDefaults.standard.set(newValue, forKey: "server") }
    }

    private let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral          // geen cookies of cache op schijf
        c.timeoutIntervalForRequest = 20
        c.httpShouldSetCookies = false
        return URLSession(configuration: c)
    }()

    func request<T: Decodable>(_ method: String, _ path: String, body: [String: Any]? = nil, query: [String: String] = [:]) async throws -> T {
        let base = server.hasSuffix("/") ? String(server.dropLast()) : server
        guard var comps = URLComponents(string: base + "/api/v1/" + path), comps.scheme == "https" else {
            throw APIError.message("Het serveradres moet met https:// beginnen.")
        }
        if !query.isEmpty {
            comps.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = comps.url else { throw APIError.message("Ongeldig serveradres.") }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token = Keychain.get("token") {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body = body {
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch {
            throw APIError.message("Geen verbinding met ShiftHost. Controleer je internet.")
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let errBody = try? JSONDecoder().decode(APIErrorBody.self, from: data)
        if status == 401, errBody?.login == true {
            await MainActor.run { NotificationCenter.default.post(name: .shLoggedOut, object: nil) }
            throw APIError.loggedOut
        }
        guard (200..<300).contains(status) else {
            throw APIError.message(errBody?.error ?? "Er ging iets mis (\(status)). Probeer het opnieuw.")
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw APIError.message("Onverwacht antwoord van de server.")
        }
    }
}
