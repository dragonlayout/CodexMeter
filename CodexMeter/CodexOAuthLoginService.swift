import AppKit
import CryptoKit
import Foundation
import Network
import Security

@MainActor
final class CodexOAuthLoginService {
    private enum Constants {
        static let authorizeURL = "https://auth.openai.com/oauth/authorize"
        static let tokenURL = "https://auth.openai.com/oauth/token"
        static let clientID = "app_EMoamEEZ73f0CkXaXp7hrann"
        static let originator = "codex_cli_rs"
        static let preferredCallbackPort: UInt16 = 1455
    }

    private var activeServer: OAuthCallbackServer?

    func login() async throws -> JSONValue {
        let verifier = try Self.randomBase64URL(byteCount: 64)
        let challenge = Self.pkceChallenge(for: verifier)
        let state = try Self.randomBase64URL(byteCount: 32)
        let server = try await OAuthCallbackServer.start(
            preferredPort: Constants.preferredCallbackPort,
            expectedState: state
        )
        activeServer = server

        let redirectURI = "http://127.0.0.1:\(server.port)/auth/callback"
        let authorizationURL = try makeAuthorizationURL(
            redirectURI: redirectURI,
            challenge: challenge,
            state: state
        )

        NSWorkspace.shared.open(authorizationURL)

        do {
            let code = try await server.waitForCode()
            activeServer = nil
            return try await exchangeCodeForAuthJSON(
                code: code,
                redirectURI: redirectURI,
                verifier: verifier
            )
        } catch {
            activeServer = nil
            throw error
        }
    }

    func refresh(auth: JSONValue) async throws -> JSONValue {
        guard let refreshToken = auth.value(at: ["tokens", "refresh_token"])?.stringValue else {
            throw CodexMeterError.oauthMissingRefreshToken
        }

        var bodyComponents = URLComponents()
        bodyComponents.queryItems = [
            URLQueryItem(name: "grant_type", value: "refresh_token"),
            URLQueryItem(name: "refresh_token", value: refreshToken),
            URLQueryItem(name: "client_id", value: Constants.clientID)
        ]

        let tokenResponse = try await performTokenRequest(bodyComponents: bodyComponents)
        return try makeAuthJSON(from: tokenResponse, existingAuth: auth)
    }

    private func makeAuthorizationURL(redirectURI: String, challenge: String, state: String) throws -> URL {
        var components = URLComponents(string: Constants.authorizeURL)
        components?.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: Constants.clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "scope", value: "openid profile email offline_access"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "id_token_add_organizations", value: "true"),
            URLQueryItem(name: "codex_cli_simplified_flow", value: "true"),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "originator", value: Constants.originator)
        ]

        guard let url = components?.url else {
            throw CodexMeterError.invalidOAuthCallback
        }

        return url
    }

    private func exchangeCodeForAuthJSON(code: String, redirectURI: String, verifier: String) async throws -> JSONValue {
        var bodyComponents = URLComponents()
        bodyComponents.queryItems = [
            URLQueryItem(name: "grant_type", value: "authorization_code"),
            URLQueryItem(name: "code", value: code),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "client_id", value: Constants.clientID),
            URLQueryItem(name: "code_verifier", value: verifier)
        ]

        let tokenResponse = try await performTokenRequest(bodyComponents: bodyComponents)
        return try makeAuthJSON(from: tokenResponse, existingAuth: nil)
    }

    private func performTokenRequest(bodyComponents: URLComponents) async throws -> OAuthTokenResponse {
        guard let tokenURL = URL(string: Constants.tokenURL) else {
            throw CodexMeterError.invalidOAuthCallback
        }

        var request = URLRequest(url: tokenURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("codex_cli_rs", forHTTPHeaderField: "User-Agent")
        request.httpBody = bodyComponents.percentEncodedQuery?.data(using: .utf8)

        let (data, response) = try await URLSession.shared.data(for: request)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0

        guard (200..<300).contains(statusCode) else {
            let detail = String(data: data, encoding: .utf8) ?? "HTTP \(statusCode)"
            throw CodexMeterError.oauthTokenExchangeFailed(detail)
        }

        return try JSONDecoder().decode(OAuthTokenResponse.self, from: data)
    }

    private func makeAuthJSON(from tokenResponse: OAuthTokenResponse, existingAuth: JSONValue?) throws -> JSONValue {
        let existingTokens = existingAuth?.value(at: ["tokens"])
        let idToken = tokenResponse.idToken ?? existingTokens?.value(at: ["id_token"])?.stringValue
        let accessToken = tokenResponse.accessToken ?? existingTokens?.value(at: ["access_token"])?.stringValue
        let refreshToken = tokenResponse.refreshToken ?? existingTokens?.value(at: ["refresh_token"])?.stringValue

        guard let idToken,
              let accessToken,
              let refreshToken
        else {
            throw CodexMeterError.oauthTokenResponseInvalid
        }

        let idClaims = JWTClaims.decode(idToken)
        let accessClaims = JWTClaims.decode(accessToken)
        let subject = firstNonEmpty(
            OpenAIAuthClaims.subject(from: idClaims),
            OpenAIAuthClaims.subject(from: accessClaims)
        )
        let accountID = tokenResponse.accountID
            ?? OpenAIAuthClaims.sanitizedAccountID(OpenAIAuthClaims.accountID(from: idClaims), subject: subject)
            ?? OpenAIAuthClaims.sanitizedAccountID(OpenAIAuthClaims.accountID(from: accessClaims), subject: subject)
            ?? OpenAIAuthClaims.sanitizedAccountID(
                existingTokens?.value(at: ["account_id"])?.stringValue,
                subject: subject
            )
        var tokens: [String: JSONValue] = [
            "id_token": .string(idToken),
            "access_token": .string(accessToken),
            "refresh_token": .string(refreshToken)
        ]

        if let accountID {
            tokens["account_id"] = .string(accountID)
        }

        return .object([
            "tokens": .object(tokens),
            "last_refresh": .string(ISO8601DateFormatter().string(from: Date()))
        ])
    }

    private static func pkceChallenge(for verifier: String) -> String {
        let data = Data(verifier.utf8)
        let digest = SHA256.hash(data: data)
        return base64URLEncoded(Data(digest))
    }

    private static func randomBase64URL(byteCount: Int) throws -> String {
        var bytes = [UInt8](repeating: 0, count: byteCount)
        let status = SecRandomCopyBytes(kSecRandomDefault, byteCount, &bytes)

        guard status == errSecSuccess else {
            throw CodexMeterError.randomBytesFailed
        }

        return base64URLEncoded(Data(bytes))
    }

    private static func base64URLEncoded(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

private struct OAuthTokenResponse: Decodable {
    let idToken: String?
    let accessToken: String?
    let refreshToken: String?
    let accountID: String?

    enum CodingKeys: String, CodingKey {
        case idToken = "id_token"
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case accountID = "account_id"
    }
}

@MainActor
private final class OAuthCallbackServer {
    private let listener: NWListener
    private let expectedState: String
    private let queue = DispatchQueue(label: "com.dragonlayout.CodexMeter.oauth-callback")
    private var startContinuation: CheckedContinuation<Void, Error>?
    private var codeContinuation: CheckedContinuation<String, Error>?
    private var result: Result<String, Error>?

    private(set) var port: UInt16 = 0

    static func start(preferredPort: UInt16, expectedState: String) async throws -> OAuthCallbackServer {
        do {
            return try await make(port: preferredPort, expectedState: expectedState)
        } catch {
            return try await make(port: nil, expectedState: expectedState)
        }
    }

    func waitForCode() async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            if let result {
                continuation.resume(with: result)
            } else {
                codeContinuation = continuation
            }
        }
    }

    private static func make(port: UInt16?, expectedState: String) async throws -> OAuthCallbackServer {
        let listener: NWListener

        if let port, let endpointPort = NWEndpoint.Port(rawValue: port) {
            listener = try NWListener(using: .tcp, on: endpointPort)
        } else {
            listener = try NWListener(using: .tcp)
        }

        let server = OAuthCallbackServer(listener: listener, expectedState: expectedState)
        try await server.start()
        return server
    }

    private init(listener: NWListener, expectedState: String) {
        self.listener = listener
        self.expectedState = expectedState
    }

    private func start() async throws {
        try await withCheckedThrowingContinuation { continuation in
            startContinuation = continuation

            listener.stateUpdateHandler = { [weak self] state in
                guard let server = self else {
                    return
                }

                Task { @MainActor in
                    server.handleListenerState(state)
                }
            }

            listener.newConnectionHandler = { [weak self] connection in
                guard let server = self else {
                    return
                }

                Task { @MainActor in
                    server.handleConnection(connection)
                }
            }

            listener.start(queue: queue)
        }
    }

    private func handleListenerState(_ state: NWListener.State) {
        switch state {
        case .ready:
            port = listener.port?.rawValue ?? 0
            startContinuation?.resume()
            startContinuation = nil
        case .failed(let error):
            startContinuation?.resume(throwing: error)
            startContinuation = nil
            finish(.failure(error))
        case .cancelled:
            break
        default:
            break
        }
    }

    private func handleConnection(_ connection: NWConnection) {
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { [weak self] data, _, _, error in
            guard let server = self else {
                return
            }

            Task { @MainActor in
                server.handleRequest(data: data, error: error, connection: connection)
            }
        }
    }

    private func handleRequest(data: Data?, error: NWError?, connection: NWConnection) {
        if let error {
            sendResponse(
                status: "500 Internal Server Error",
                body: "CodexMeter could not read the login callback.",
                connection: connection
            )
            finish(.failure(error))
            return
        }

        guard let data,
              let request = String(data: data, encoding: .utf8),
              let requestLine = request.components(separatedBy: "\r\n").first
        else {
            sendResponse(
                status: "400 Bad Request",
                body: "CodexMeter received an invalid login callback.",
                connection: connection
            )
            finish(.failure(CodexMeterError.invalidOAuthCallback))
            return
        }

        let pieces = requestLine.split(separator: " ")
        guard pieces.count >= 2,
              let components = URLComponents(string: "http://127.0.0.1\(pieces[1])")
        else {
            sendResponse(
                status: "400 Bad Request",
                body: "CodexMeter received an invalid login callback.",
                connection: connection
            )
            finish(.failure(CodexMeterError.invalidOAuthCallback))
            return
        }

        let query = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        guard query["state"] == expectedState else {
            sendResponse(
                status: "400 Bad Request",
                body: "CodexMeter could not verify this login request.",
                connection: connection
            )
            finish(.failure(CodexMeterError.oauthStateMismatch))
            return
        }

        guard let code = query["code"], !code.isEmpty else {
            sendResponse(
                status: "400 Bad Request",
                body: "CodexMeter did not receive a login code.",
                connection: connection
            )
            finish(.failure(CodexMeterError.oauthMissingCode))
            return
        }

        sendResponse(
            status: "200 OK",
            body: "CodexMeter login complete. You can close this window.",
            connection: connection
        )
        finish(.success(code))
    }

    private func sendResponse(status: String, body: String, connection: NWConnection) {
        let html = """
        <!doctype html>
        <html>
        <head><meta charset="utf-8"><title>CodexMeter</title></head>
        <body style="font-family:-apple-system,BlinkMacSystemFont,sans-serif;padding:32px;">
        <h1>CodexMeter</h1>
        <p>\(body)</p>
        </body>
        </html>
        """
        let response = """
        HTTP/1.1 \(status)\r
        Content-Type: text/html; charset=utf-8\r
        Content-Length: \(Data(html.utf8).count)\r
        Connection: close\r
        \r
        \(html)
        """

        connection.send(content: Data(response.utf8), completion: .contentProcessed { _ in
            connection.cancel()
        })
    }

    private func finish(_ newResult: Result<String, Error>) {
        guard result == nil else {
            return
        }

        result = newResult
        listener.cancel()

        if let codeContinuation {
            self.codeContinuation = nil
            codeContinuation.resume(with: newResult)
        }
    }
}
