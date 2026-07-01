import AppKit
import Combine
import Foundation

@MainActor
final class CodexAuthWriter: ObservableObject {
    @Published private(set) var authFileExists = false
    @Published private(set) var runningCodexAppCount = 0
    @Published private(set) var lastBackupURL: URL?

    let authFileURL: URL
    private let fileManager: FileManager

    init() {
        self.authFileURL = AppStoragePaths.codexAuthFileURL
        self.fileManager = .default
        refreshRuntimeState()
    }

    init(authFileURL: URL, fileManager: FileManager) {
        self.authFileURL = authFileURL
        self.fileManager = fileManager
        refreshRuntimeState()
    }

    var codexDirectoryURL: URL {
        authFileURL.deletingLastPathComponent()
    }

    func refreshRuntimeState() {
        authFileExists = fileManager.fileExists(atPath: authFileURL.path)
        runningCodexAppCount = NSWorkspace.shared.runningApplications.filter { app in
            guard app.bundleIdentifier != Bundle.main.bundleIdentifier else {
                return false
            }

            let name = app.localizedName?.lowercased() ?? ""
            let bundleID = app.bundleIdentifier?.lowercased() ?? ""
            return name.contains("codex") || bundleID.contains("codex")
        }.count
    }

    func readCurrentAuth() throws -> JSONValue {
        guard fileManager.fileExists(atPath: authFileURL.path) else {
            throw CodexMeterError.missingCodexAuth
        }

        let data = try Data(contentsOf: authFileURL)
        return try JSONValue.decode(from: data)
    }

    func write(auth: JSONValue) throws {
        try ensureCodexDirectory()
        try backupCurrentAuthIfNeeded()

        let data = try auth.encodedData(prettyPrinted: true)
        try data.write(to: authFileURL, options: [.atomic])
        try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: authFileURL.path)
        refreshRuntimeState()
    }

    private func ensureCodexDirectory() throws {
        try fileManager.createDirectory(at: codexDirectoryURL, withIntermediateDirectories: true)
        try fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: codexDirectoryURL.path)
    }

    private func backupCurrentAuthIfNeeded() throws {
        guard fileManager.fileExists(atPath: authFileURL.path) else {
            return
        }

        let backupDirectory = AppStoragePaths.backupDirectory
        try fileManager.createDirectory(at: backupDirectory, withIntermediateDirectories: true)
        try fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: backupDirectory.path)

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let timestamp = formatter
            .string(from: Date())
            .replacingOccurrences(of: ":", with: "-")
        let backupURL = backupDirectory.appendingPathComponent("auth-\(timestamp).json")

        if fileManager.fileExists(atPath: backupURL.path) {
            try fileManager.removeItem(at: backupURL)
        }

        try fileManager.copyItem(at: authFileURL, to: backupURL)
        try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: backupURL.path)
        lastBackupURL = backupURL
    }
}
