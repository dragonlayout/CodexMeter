import Combine
import Foundation

struct CodexUsageSummary: Equatable {
    var sessionFileCount = 0
    var archivedSessionFileCount = 0
    var totalBytes: Int64 = 0
    var newestSessionDate: Date?

    var totalFileCount: Int {
        sessionFileCount + archivedSessionFileCount
    }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
    }
}

@MainActor
final class CodexUsageStore: ObservableObject {
    @Published private(set) var summary = CodexUsageSummary()
    @Published private(set) var lastRefreshDate: Date?

    private let fileManager: FileManager

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    func refresh() {
        var next = CodexUsageSummary()
        scan(directory: AppStoragePaths.codexSessionsDirectory, archived: false, into: &next)
        scan(directory: AppStoragePaths.codexArchivedSessionsDirectory, archived: true, into: &next)
        summary = next
        lastRefreshDate = Date()
    }

    private func scan(directory: URL, archived: Bool, into summary: inout CodexUsageSummary) {
        guard let enumerator = fileManager.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return
        }

        for case let fileURL as URL in enumerator {
            guard ["jsonl", "json"].contains(fileURL.pathExtension.lowercased()) else {
                continue
            }

            guard let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]),
                  values.isRegularFile == true
            else {
                continue
            }

            if archived {
                summary.archivedSessionFileCount += 1
            } else {
                summary.sessionFileCount += 1
            }

            summary.totalBytes += Int64(values.fileSize ?? 0)

            if let modified = values.contentModificationDate,
               summary.newestSessionDate == nil || modified > summary.newestSessionDate! {
                summary.newestSessionDate = modified
            }
        }
    }
}

struct CodexQuotaSnapshot: Equatable {
    var fiveHourWindow: String
    var weeklyWindow: String
    var resetHint: String
    var lastRefreshDate: Date?

    static let signedOut = CodexQuotaSnapshot(
        fiveHourWindow: "Sign in to load",
        weeklyWindow: "Sign in to load",
        resetHint: "No active Codex account",
        lastRefreshDate: nil
    )
}

@MainActor
final class CodexQuotaStore: ObservableObject {
    @Published private(set) var snapshot = CodexQuotaSnapshot.signedOut

    func refreshPlaceholder(
        activeAccount: CodexAccount?,
        checkedAccountCount: Int = 0,
        refreshedAccountCount: Int = 0,
        failedAccountCount: Int = 0
    ) {
        guard let activeAccount else {
            snapshot = .signedOut
            return
        }

        let resetHint: String
        if activeAccount.kind != .chatgptOAuth {
            resetHint = "API key accounts do not expose ChatGPT quota"
        } else if checkedAccountCount > 0 {
            resetHint = "Quota endpoint pending; checked \(checkedAccountCount), refreshed \(refreshedAccountCount), failed \(failedAccountCount)"
        } else {
            resetHint = "Quota endpoint pending"
        }

        snapshot = CodexQuotaSnapshot(
            fiveHourWindow: "Ready to refresh",
            weeklyWindow: "Ready to refresh",
            resetHint: resetHint,
            lastRefreshDate: Date()
        )
    }
}
