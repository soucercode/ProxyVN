import CryptoKit
import Darwin
import Foundation

struct PatchTransactionReceipt: Equatable, Identifiable {
    let id: UUID
    let projectID: UUID
    let journalURL: URL
}

struct PatchTransactionResult {
    let receipt: PatchTransactionReceipt
    let containerPath: String
    let outcomes: [PatchWriteOutcome]
    let warnings: [String]
}

/// Áp patch vào container game theo kiểu "transaction":
/// - Sao lưu bản gốc vào sandbox của app trước khi ghi.
/// - Ghi từng file bằng `VerifiedFileWriter` (có cấp quyền + đọc lại so SHA-256).
/// - Ghi journal để lần sau khôi phục được đúng bản gốc.
enum PatchTransaction {

    private struct Entry: Codable {
        let ruleID: UUID
        let bundleID: String
        let relativePath: String
        let targetPath: String
        let originalExisted: Bool
        let backupFilename: String?
        let originalDigest: String?
        let replacementDigest: String
    }

    private struct Journal: Codable {
        let schemaVersion: Int
        let transactionID: UUID
        let projectID: UUID
        let createdAt: Date
        var status: String
        var entries: [Entry]
    }

    private static let schemaVersion = 3
    private static let journalFilename = "journal.plist"

    // MARK: - Apply

    static func apply(
        project: PatchProject,
        backupRoot: URL,
        containerResolver: (String) throws -> URL
    ) throws -> PatchTransactionResult {
        guard !project.rules.isEmpty,
              project.rules.count <= PatchPackageLimits.maximumRuleCount else {
            throw PatchPackageError.invalidProject
        }

        let fileManager = FileManager.default
        let projectDirectory = backupRoot.appendingPathComponent(
            project.id.uuidString,
            isDirectory: true
        )
        try fileManager.createDirectory(at: projectDirectory, withIntermediateDirectories: true)

        let transactionID = UUID()
        var entries: [Entry] = []
        var outcomes: [PatchWriteOutcome] = []
        var warnings: [String] = []
        var containerPath = ""

        do {
            for rule in project.rules {
                let container = try containerResolver(rule.bundleID)
                if containerPath.isEmpty {
                    containerPath = container.path
                }

                let resolution = try PatchTargetResolver.resolve(
                    relativePath: rule.relativePath,
                    containerRoot: container
                )
                warnings.append(contentsOf: resolution.warnings)

                let replacementDigest = VerifiedFileWriter.sha256Hex(rule.replacementData)

                for target in resolution.targets {
                    let key = String(
                        VerifiedFileWriter
                            .sha256Hex(Data(target.path.utf8))
                            .prefix(32)
                    )
                    let backupURL = projectDirectory.appendingPathComponent("\(key).orig")

                    var originalExisted = false
                    var originalDigest: String?

                    if let current = VerifiedFileWriter.readData(at: target) {
                        originalExisted = true
                        let currentDigest = VerifiedFileWriter.sha256Hex(current)
                        if currentDigest == replacementDigest {
                            // File đang là bản patch: giữ bản gốc đã sao lưu trước đó (nếu có).
                            if fileManager.fileExists(atPath: backupURL.path) {
                                originalDigest = VerifiedFileWriter.fileDigest(at: backupURL)
                            }
                        } else {
                            let backupIsUsable = fileManager.fileExists(atPath: backupURL.path)
                                && VerifiedFileWriter.fileDigest(at: backupURL) != replacementDigest
                            if !backupIsUsable {
                                do {
                                    try current.write(to: backupURL, options: .atomic)
                                } catch {
                                    warnings.append("Không lưu được bản gốc để khôi phục: \(error.localizedDescription)")
                                }
                            }
                            originalDigest = VerifiedFileWriter.fileDigest(at: backupURL)
                        }
                    }

                    let outcome = try VerifiedFileWriter.write(rule.replacementData, to: target)
                    outcomes.append(outcome)

                    entries.append(Entry(
                        ruleID: rule.id,
                        bundleID: rule.bundleID,
                        relativePath: rule.relativePath,
                        targetPath: target.path,
                        originalExisted: originalExisted,
                        backupFilename: originalDigest == nil ? nil : "\(key).orig",
                        originalDigest: originalDigest,
                        replacementDigest: replacementDigest
                    ))
                }
            }
        } catch {
            rollback(entries: entries, projectDirectory: projectDirectory, containerResolver: containerResolver)
            throw error
        }

        let journalURL = projectDirectory.appendingPathComponent(journalFilename)
        let journal = Journal(
            schemaVersion: schemaVersion,
            transactionID: transactionID,
            projectID: project.id,
            createdAt: Date(),
            status: "applied",
            entries: entries
        )
        do {
            try writeJournal(journal, to: journalURL)
        } catch {
            rollback(entries: entries, projectDirectory: projectDirectory, containerResolver: containerResolver)
            throw PatchPackageError.applyFailed
        }

        return PatchTransactionResult(
            receipt: PatchTransactionReceipt(
                id: transactionID,
                projectID: project.id,
                journalURL: journalURL
            ),
            containerPath: containerPath,
            outcomes: outcomes,
            warnings: warnings
        )
    }

    // MARK: - Rollback / Restore

    private static func rollback(
        entries: [Entry],
        projectDirectory: URL,
        containerResolver: (String) throws -> URL
    ) {
        for entry in entries.reversed() {
            guard let backupFilename = entry.backupFilename else { continue }
            let backupURL = projectDirectory.appendingPathComponent(backupFilename)
            guard let data = VerifiedFileWriter.readData(at: backupURL) else { continue }
            let target = URL(fileURLWithPath: entry.targetPath)
            _ = try? VerifiedFileWriter.write(data, to: target)
        }
    }

    static func restore(
        receipt: PatchTransactionReceipt,
        containerResolver: (String) throws -> URL
    ) throws {
        var journal = try readJournal(receipt.journalURL)
        guard journal.schemaVersion == schemaVersion,
              journal.transactionID == receipt.id,
              journal.projectID == receipt.projectID else {
            throw PatchPackageError.restoreFailed
        }

        let projectDirectory = receipt.journalURL.deletingLastPathComponent()
        var failures: [String] = []

        for entry in journal.entries.reversed() {
            do {
                let container = try containerResolver(entry.bundleID)
                let canonicalContainer = PatchPathValidator.canonicalFileURL(container).path
                let target = PatchPathValidator.canonicalFileURL(
                    URL(fileURLWithPath: entry.targetPath)
                )
                guard target.path.hasPrefix(canonicalContainer + "/") else {
                    throw PatchIOError.noOriginalBackup(entry.targetPath)
                }

                if let backupFilename = entry.backupFilename {
                    let backupURL = projectDirectory.appendingPathComponent(backupFilename)
                    guard let data = VerifiedFileWriter.readData(at: backupURL) else {
                        throw PatchIOError.noOriginalBackup(backupURL.path)
                    }
                    let parent = target.deletingLastPathComponent()
                    if !FileManager.default.fileExists(atPath: parent.path) {
                        try FileManager.default.createDirectory(
                            at: parent,
                            withIntermediateDirectories: true
                        )
                    }
                    _ = try VerifiedFileWriter.write(data, to: target)
                } else {
                    unlink(target.path)
                }
            } catch {
                let detail = (error as? LocalizedError)?.errorDescription ?? String(describing: error)
                failures.append(detail)
            }
        }

        if failures.isEmpty {
            journal.status = "restored"
            try? writeJournal(journal, to: receipt.journalURL)
        } else {
            try? writeJournal(journal, to: receipt.journalURL)
            throw PatchPackageError.restoreFailed
        }
    }

    // MARK: - Journal

    static func latestReceipt(
        projectID: UUID,
        backupRoot: URL
    ) -> PatchTransactionReceipt? {
        let journalURL = backupRoot
            .appendingPathComponent(projectID.uuidString, isDirectory: true)
            .appendingPathComponent(journalFilename)
        guard let journal = try? readJournal(journalURL),
              journal.status == "applied" else { return nil }
        return PatchTransactionReceipt(
            id: journal.transactionID,
            projectID: journal.projectID,
            journalURL: journalURL
        )
    }

    static func requiredBundleIdentifiers(for receipt: PatchTransactionReceipt) throws -> [String] {
        let journal = try readJournal(receipt.journalURL)
        guard journal.transactionID == receipt.id,
              journal.projectID == receipt.projectID else {
            throw PatchPackageError.restoreFailed
        }
        var seen = Set<String>()
        return journal.entries.compactMap { entry in
            seen.insert(entry.bundleID).inserted ? entry.bundleID : nil
        }
    }

    private static func writeJournal(_ journal: Journal, to url: URL) throws {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        try encoder.encode(journal).write(to: url, options: .atomic)
    }

    private static func readJournal(_ url: URL) throws -> Journal {
        try PropertyListDecoder().decode(Journal.self, from: Data(contentsOf: url))
    }
}
