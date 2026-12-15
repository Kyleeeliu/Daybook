import Foundation

struct AccountSession: Codable, Equatable {
    var accessToken: String
    var refreshToken: String
    var expiresAt: Date
    var userId: UUID
    var email: String
}

struct AccountProfile: Equatable {
    var displayName: String?
    var canvasHost: String?
    var canvasToken: String?
}

enum AccountClient {
    private static let base = URL(string: "https://wyekrjzocmfzhslhpvyl.supabase.co")!
    private static let apiKey = "sb_publishable_ohu-H_BnpveFWlGeRVmVwg_HtTty4kF"

    struct SignUpResult {
        var session: AccountSession?
    }

    static func signUp(email: String, password: String, name: String) async throws -> SignUpResult {
        let body = try JSONSerialization.data(withJSONObject: [
            "email": email,
            "password": password,
            "name": name,
        ])
        _ = try await send(
            path: "/functions/v1/create-account",
            method: "POST",
            body: body,
            token: apiKey,
            headers: [:]
        )
        let session = try await signIn(email: email, password: password)
        return SignUpResult(session: session)
    }

    static func signIn(email: String, password: String) async throws -> AccountSession {
        let payload = try await auth(
            path: "/auth/v1/token",
            query: [URLQueryItem(name: "grant_type", value: "password")],
            body: ["email": email, "password": password]
        )
        guard let session = makeSession(from: payload, fallbackEmail: email) else {
            throw AccountError(message: "Confirm the email first, then try again.")
        }
        return session
    }

    static func signOut(_ session: AccountSession) async {
        var request = request(path: "/auth/v1/logout", token: session.accessToken)
        request.httpMethod = "POST"
        request.httpBody = Data("{}".utf8)
        _ = try? await URLSession.shared.data(for: request)
    }

    /// Returns the session that succeeded, which may be a refreshed one.
    static func saveProfile(
        session: AccountSession,
        name: String?,
        canvasHost: String? = nil,
        canvasToken: String? = nil
    ) async throws -> AccountSession {
        let current = try await valid(session)
        var fields: [String: Any] = ["id": current.userId.uuidString.lowercased()]
        if let name, !name.isEmpty { fields["display_name"] = name }
        if let canvasHost, let canvasToken {
            fields["canvas_host"] = canvasHost
            fields["canvas_token"] = canvasToken
        }
        let body = try JSONSerialization.data(withJSONObject: fields)
        let (_, response) = try await send(
            path: "/rest/v1/profiles",
            method: "POST",
            body: body,
            token: current.accessToken,
            headers: ["Prefer": "resolution=merge-duplicates,return=minimal"],
            redact: [canvasToken].compactMap { $0 }
        )
        guard (200..<300).contains(response.statusCode) else {
            throw AccountError(message: "Couldn't save that to your account.")
        }
        return current
    }

    static func profile(session: AccountSession) async throws -> (session: AccountSession, profile: AccountProfile?) {
        let current = try await valid(session)
        let (data, response) = try await send(
            path: "/rest/v1/profiles",
            method: "GET",
            query: [
                URLQueryItem(name: "id", value: "eq.\(current.userId.uuidString.lowercased())"),
                URLQueryItem(name: "select", value: "display_name,canvas_host,canvas_token"),
            ],
            body: nil,
            token: current.accessToken,
            headers: [:]
        )
        guard (200..<300).contains(response.statusCode) else {
            throw AccountError(message: "Couldn't load your account.")
        }
        let rows = (try? JSONDecoder().decode([ProfileRow].self, from: data)) ?? []
        return (current, rows.first.map {
            AccountProfile(
                displayName: $0.displayName?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
                canvasHost: $0.canvasHost,
                canvasToken: $0.canvasToken
            )
        })
    }

    static let googleRedirect = "daybook://auth-callback"

    static func googleAuthorizeURL(challenge: String) -> URL {
        var components = URLComponents(url: base, resolvingAgainstBaseURL: false)!
        components.path = "/auth/v1/authorize"
        components.queryItems = [
            URLQueryItem(name: "provider", value: "google"),
            URLQueryItem(name: "redirect_to", value: googleRedirect),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "s256"),
        ]
        return components.url!
    }

    static func session(fromGoogleCallback url: URL, verifier: String) async throws -> AccountSession {
        let query = queryItems(url)
        if let message = query["error_description"] ?? query["error"] {
            throw AccountError(message: googleFailure(message))
        }
        if let code = query["code"] {
            let payload = try await auth(
                path: "/auth/v1/token",
                query: [URLQueryItem(name: "grant_type", value: "pkce")],
                body: ["auth_code": code, "code_verifier": verifier]
            )
            guard let session = makeSession(from: payload, fallbackEmail: payload.email ?? "") else {
                throw AccountError(message: "Google sign-in didn't finish.")
            }
            return session
        }
        if let fragment = url.fragment, let session = session(fromFragment: fragment) {
            return session
        }
        throw AccountError(message: "Google sign-in didn't finish.")
    }

    static func displayName(session: AccountSession) async -> String? {
        var request = request(path: "/auth/v1/user", token: session.accessToken)
        request.httpMethod = "GET"
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let meta = json["user_metadata"] as? [String: Any]
        else { return nil }
        for key in ["display_name", "full_name", "name"] {
            if let name = meta[key] as? String {
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { return trimmed }
            }
        }
        return nil
    }

    static func storedSession() -> AccountSession? {
        guard let raw = Keychain.loadSession(),
              let data = raw.data(using: .utf8),
              let session = try? JSONDecoder.account.decode(AccountSession.self, from: data)
        else { return nil }
        return session
    }

    static func store(_ session: AccountSession) {
        guard let data = try? JSONEncoder.account.encode(session),
              let raw = String(data: data, encoding: .utf8)
        else { return }
        Keychain.saveSession(raw)
    }

    private static func valid(_ session: AccountSession) async throws -> AccountSession {
        guard session.expiresAt < Date().addingTimeInterval(60) else { return session }
        let payload = try await auth(
            path: "/auth/v1/token",
            query: [URLQueryItem(name: "grant_type", value: "refresh_token")],
            body: ["refresh_token": session.refreshToken]
        )
        guard let refreshed = makeSession(from: payload, fallbackEmail: session.email) else {
            throw AccountError(message: "Sign in again to continue.")
        }
        store(refreshed)
        return refreshed
    }

    private static func auth(path: String, query: [URLQueryItem] = [], body: [String: Any]) async throws -> AuthPayload {
        let data = try JSONSerialization.data(withJSONObject: body)
        let (responseData, response) = try await send(
            path: path,
            method: "POST",
            query: query,
            body: data,
            token: apiKey,
            headers: [:]
        )
        let payload = (try? JSONDecoder.account.decode(AuthPayload.self, from: responseData)) ?? AuthPayload()
        guard (200..<300).contains(response.statusCode) else {
            throw AccountError(message: payload.friendlyMessage)
        }
        return payload
    }

    private static func send(
        path: String,
        method: String,
        query: [URLQueryItem] = [],
        body: Data?,
        token: String,
        headers: [String: String],
        redact: [String] = []
    ) async throws -> (Data, HTTPURLResponse) {
        var request = request(path: path, query: query, token: token)
        request.httpMethod = method
        request.httpBody = body
        for (field, value) in headers {
            request.setValue(value, forHTTPHeaderField: field)
        }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw AccountError(message: "Couldn't reach Daybook. Check your connection and try again.")
        }
        guard let http = response as? HTTPURLResponse else {
            throw AccountError(message: "Couldn't reach Daybook. Check your connection and try again.")
        }
        if http.statusCode >= 400 {
            let payload = (try? JSONDecoder.account.decode(AuthPayload.self, from: data)) ?? AuthPayload()
            var message = payload.friendlyMessage
            for secret in redact where !secret.isEmpty && message.contains(secret) {
                message = "Couldn't save the Canvas token."
            }
            throw AccountError(message: message)
        }
        return (data, http)
    }

    private static func request(path: String, query: [URLQueryItem] = [], token: String) -> URLRequest {
        var components = URLComponents(url: base, resolvingAgainstBaseURL: false)!
        components.path = path
        if !query.isEmpty { components.queryItems = query }
        var request = URLRequest(url: components.url!, timeoutInterval: 30)
        request.setValue(apiKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    private static func queryItems(_ url: URL) -> [String: String] {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(uniqueKeysWithValues: items.compactMap { item in
            item.value.map { (item.name, $0) }
        })
    }

    private static func session(fromFragment fragment: String) -> AccountSession? {
        var params: [String: String] = [:]
        for pair in fragment.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { continue }
            params[parts[0]] = parts[1].removingPercentEncoding ?? parts[1]
        }
        guard let access = params["access_token"], let refresh = params["refresh_token"] else { return nil }
        let claims = jwtClaims(access)
        guard let sub = claims["sub"] as? String, let userId = UUID(uuidString: sub) else { return nil }
        let email = (claims["email"] as? String) ?? ""
        let expires = TimeInterval(Int(params["expires_in"] ?? "") ?? 3600)
        return AccountSession(
            accessToken: access,
            refreshToken: refresh,
            expiresAt: Date().addingTimeInterval(expires),
            userId: userId,
            email: email
        )
    }

    private static func jwtClaims(_ token: String) -> [String: Any] {
        let parts = token.split(separator: ".")
        guard parts.count >= 2 else { return [:] }
        var payload = String(parts[1]).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        let remainder = payload.count % 4
        if remainder != 0 { payload += String(repeating: "=", count: 4 - remainder) }
        guard let data = Data(base64Encoded: payload),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return [:] }
        return json
    }

    private static func googleFailure(_ message: String) -> String {
        let lower = message.lowercased()
        if lower.contains("provider") || lower.contains("not enabled") {
            return "Google sign-in isn't turned on for Daybook yet."
        }
        return message.removingPercentEncoding ?? message
    }

    private static func makeSession(from payload: AuthPayload, fallbackEmail: String) -> AccountSession? {
        guard let access = payload.accessToken, let refresh = payload.refreshToken else { return nil }
        let userId = payload.user?.id ?? payload.id
        guard let userId else { return nil }
        let email = payload.user?.email ?? payload.email ?? fallbackEmail
        let lifetime = TimeInterval(payload.expiresIn ?? 3600)
        return AccountSession(
            accessToken: access,
            refreshToken: refresh,
            expiresAt: Date().addingTimeInterval(lifetime),
            userId: userId,
            email: email
        )
    }
}

private struct ProfileRow: Decodable {
    let displayName: String?
    let canvasHost: String?
    let canvasToken: String?

    enum CodingKeys: String, CodingKey {
        case displayName = "display_name"
        case canvasHost = "canvas_host"
        case canvasToken = "canvas_token"
    }
}

private struct AuthPayload: Decodable {
    var accessToken: String?
    var refreshToken: String?
    var expiresIn: Int?
    var user: AuthUser?
    var id: UUID?
    var email: String?
    var error: String?
    var errorCode: String?
    var errorDescription: String?
    var msg: String?
    var message: String?

    struct AuthUser: Decodable {
        var id: UUID
        var email: String?
    }

    init() {}

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case expiresIn = "expires_in"
        case user, id, email, error, msg, message
        case errorCode = "error_code"
        case errorDescription = "error_description"
    }

    var friendlyMessage: String {
        let code = (errorCode ?? error ?? "").lowercased()
        let detail = (msg ?? message ?? errorDescription ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if code.contains("user_already_exists") || detail.localizedCaseInsensitiveContains("already registered") {
            return "That email already has an account. Sign in instead."
        }
        if code.contains("invalid_credentials") || detail.localizedCaseInsensitiveContains("invalid login") {
            return "That email or password is wrong."
        }
        if code.contains("email_not_confirmed") || detail.localizedCaseInsensitiveContains("not confirmed") {
            return "Confirm the email first, then try again."
        }
        if code.contains("over_email_send_rate_limit") || detail.localizedCaseInsensitiveContains("rate limit") {
            return "Too many emails were sent. Wait a little, then try again."
        }
        if detail.localizedCaseInsensitiveContains("password") {
            return detail
        }
        if !detail.isEmpty { return detail }
        return "Something went wrong. Try again."
    }
}

struct AccountError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

private extension JSONDecoder {
    static let account: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}

private extension JSONEncoder {
    static let account: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
