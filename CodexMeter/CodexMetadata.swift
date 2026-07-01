import CryptoKit
import Foundation

enum CodexMetadata {
    static func fingerprint(for auth: JSONValue) throws -> String {
        let data = try auth.encodedData(prettyPrinted: false)
        return sha256Hex(data)
    }

    static func makeAccount(auth: JSONValue, preferredLabel: String?, existing: CodexAccount? = nil) throws -> CodexAccount {
        let fingerprint = try fingerprint(for: auth)
        let tokens = auth.value(at: ["tokens"])
        let idToken = tokens?.value(at: ["id_token"])?.stringValue
        let tokenAccountID = tokens?.value(at: ["account_id"])?.stringValue
        let claims = idToken.flatMap(JWTClaims.decode)

        let email = claims?["email"] as? String
        let name = claims?["name"] as? String
        let subject = claims?["sub"] as? String
        let accountID = tokenAccountID ?? subject
        let kind = detectKind(auth)
        let id = accountID ?? email ?? "account-\(fingerprint.prefix(16))"
        let label = preferredLabel
            ?? existing?.label
            ?? name
            ?? email
            ?? accountID
            ?? "Codex Account"

        return CodexAccount(
            id: stableAccountID(from: id, fingerprint: fingerprint),
            label: label,
            email: email,
            accountId: accountID,
            kind: kind,
            createdAt: existing?.createdAt ?? Date(),
            lastUsedAt: existing?.lastUsedAt,
            authFingerprint: fingerprint,
            auth: auth
        )
    }

    private static func detectKind(_ auth: JSONValue) -> CodexAccountKind {
        if auth.value(at: ["tokens", "access_token"])?.stringValue != nil {
            return .chatgptOAuth
        }

        if auth.value(at: ["OPENAI_API_KEY"])?.stringValue != nil {
            return .apiKey
        }

        return .unknown
    }

    private static func stableAccountID(from value: String, fingerprint: String) -> String {
        let cleaned = value
            .lowercased()
            .replacingOccurrences(of: "[^a-z0-9._-]", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-._"))

        guard !cleaned.isEmpty else {
            return "account-\(fingerprint.prefix(16))"
        }

        return cleaned
    }

    static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

enum JWTClaims {
    nonisolated static func decode(_ token: String) -> [String: Any]? {
        let parts = token.split(separator: ".")
        guard parts.count >= 2 else {
            return nil
        }

        guard let payloadData = base64URLDecode(String(parts[1])),
              let object = try? JSONSerialization.jsonObject(with: payloadData) as? [String: Any]
        else {
            return nil
        }

        return object
    }

    private nonisolated static func base64URLDecode(_ value: String) -> Data? {
        var base64 = value
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")

        while base64.count % 4 != 0 {
            base64.append("=")
        }

        return Data(base64Encoded: base64)
    }
}
