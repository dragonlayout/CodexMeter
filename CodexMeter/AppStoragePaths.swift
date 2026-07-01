import Foundation

enum AppStoragePaths {
    static var applicationSupportDirectory: URL {
        FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first!
            .appendingPathComponent("CodexMeter", isDirectory: true)
    }

    static var accountsFileURL: URL {
        applicationSupportDirectory.appendingPathComponent("accounts.json")
    }

    static var backupDirectory: URL {
        applicationSupportDirectory.appendingPathComponent("Backups", isDirectory: true)
    }

    static var codexDirectory: URL {
        FileManager.default
            .homeDirectoryForCurrentUser
            .appendingPathComponent(".codex", isDirectory: true)
    }

    static var codexAuthFileURL: URL {
        codexDirectory.appendingPathComponent("auth.json")
    }

    static var codexSessionsDirectory: URL {
        codexDirectory.appendingPathComponent("sessions", isDirectory: true)
    }

    static var codexArchivedSessionsDirectory: URL {
        codexDirectory.appendingPathComponent("archived_sessions", isDirectory: true)
    }
}
