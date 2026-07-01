import Foundation

enum CodexMeterError: LocalizedError {
    case accountNotFound
    case missingCodexAuth
    case invalidOAuthCallback
    case oauthStateMismatch
    case oauthMissingCode
    case oauthMissingRefreshToken
    case oauthTokenExchangeFailed(String)
    case oauthTokenResponseInvalid
    case randomBytesFailed

    var errorDescription: String? {
        switch self {
        case .accountNotFound:
            return "Account was not found."
        case .missingCodexAuth:
            return "~/.codex/auth.json does not exist yet."
        case .invalidOAuthCallback:
            return "The OAuth callback was invalid."
        case .oauthStateMismatch:
            return "The OAuth state did not match."
        case .oauthMissingCode:
            return "The OAuth callback did not include a code."
        case .oauthMissingRefreshToken:
            return "This account does not include a refresh token."
        case .oauthTokenExchangeFailed(let detail):
            return "Codex login failed: \(detail)"
        case .oauthTokenResponseInvalid:
            return "Codex login returned an invalid token response."
        case .randomBytesFailed:
            return "Could not generate secure random bytes."
        }
    }
}
