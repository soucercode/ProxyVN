import CryptoKit
import Darwin
import Foundation
import Security

/// Áp / gỡ patch đã nhúng sẵn trong app vào đúng container của Free Fire VN.
///
/// Nguyên tắc:
/// - Đường dích (relative path) lấy **nguyên bản từ chính file patch** (`PatchRule.relativePath`),
///   không hard-code trong app.
/// - Bundle ID được chuẩn hoá về game đang chọn (`com.garena.ffvn`) để patch cũ
///   hoặc patch ghi sai bundle ID vẫn rơi đúng vào game.
/// - Trước khi ghi: kiểm tra container mở được + **ghi thử** một file nhỏ để chắc chắn
///   sandbox token thực sự cho quyền ghi (không đoán).
/// - Sau khi ghi: đọc lại file từ đĩa bằng fd mới, so SHA-256 với nội dung patch.
///   Chỉ khi khớp mới báo "thành công" — không có thông báo giả.
enum LocalPatchEngine {

    struct LoadedPatch {
        let project: PatchProject
        let isPasswordProtected: Bool
    }

    /// Thông tin nhẹ của một patch, dùng cho danh sách trên giao diện.
    struct PatchInfo: Equatable {
        let fileName: String
        let displayName: String
        let summary: String
        let sizeBytes: Int64
        let ruleCount: Int
        /// Đường dẫn tương đối bên trong container game (lấy từ chính file patch).
        let targetPath: String
        let bundleID: String
        let isPasswordProtected: Bool
        /// false khi file patch tồn tại nhưng không đọc được (sai mật khẩu / hỏng).
        let isReadable: Bool
    }

    /// Kết quả thật của một lần áp patch (dùng để hiển thị cho người dùng).
    struct PatchApplyReport: Equatable {
        let targetPath: String
        let containerPath: String
        let bytesWritten: Int
        let sha256Hex: String
        /// true khi đường dẫn ghi trong gói patch không còn đúng và app phải tìm file theo tên.
        let usedPathFallback: Bool
        /// File ghi vào có header UnityFS hợp lệ hay không (chỉ để cảnh báo).
        let unityHeaderOK: Bool
        /// Số bản sao của cùng file đã được ghi (game đôi khi giữ asset ở nhiều thư mục).
        let copyCount: Int
        /// 1 = game đang chạy, 0 = không thấy, -1 = không kiểm tra được.
        let gameRunning: Int
        let finishedAt: Date
    }

    /// Trạng thái thật, đọc từ chính file trong container game.
    enum PatchState: Equatable {
        case off
        case applied
        case reverted
        case unknown
    }

    struct ResolvedTarget {
        let url: URL
        let usedPathFallback: Bool
    }

    private static let infoLock = NSLock()
    private static var infoCache: [String: PatchInfo] = [:]

    /// Cache đường dẫn đã dò được theo tên file (tránh quét lại container nhiều lần).
    private static let lookupLock = NSLock()
    private static var locatedCache: [String: URL] = [:]

    /// Xoá cache thông tin patch (gọi khi người dùng làm mới danh sách).
    static func invalidateInfoCache() {
        infoLock.lock()
        infoCache = [:]
        infoLock.unlock()
    }

    static func cachedInfo(for definition: LocalPatchDefinition) -> PatchInfo? {
        infoLock.lock()
        defer { infoLock.unlock() }
        return infoCache[definition.id]
    }

    private static func storeInfo(_ info: PatchInfo, for definition: LocalPatchDefinition) {
        infoLock.lock()
        infoCache[definition.id] = info
        infoLock.unlock()
    }

    /// Đọc thông tin patch (có cache). Không ném lỗi khi file patch bị hỏng:
    /// trả về `isReadable == false` để giao diện hiển thị đúng trạng thái.
    static func info(for definition: LocalPatchDefinition) throws -> PatchInfo {
        if let cached = cachedInfo(for: definition) {
            return cached
        }

        let data = try packageData(for: definition)
        let summary = try PatchPackageCodec.inspect(data)

        var ruleCount = 0
        var targetPath = ""
        var bundleID = definition.game.rawValue
        var readable = false

        if !summary.isPasswordProtected,
           let decoded = try? PatchPackageCodec.decode(data, password: nil) {
            ruleCount = decoded.project.rules.count
            targetPath = decoded.project.rules.first?.relativePath ?? ""
            bundleID = decoded.project.rules.first?.bundleID ?? bundleID
            readable = true
        }

        let info = PatchInfo(
            fileName: definition.fileName,
            displayName: definition.displayName,
            summary: definition.summary,
            sizeBytes: Int64(data.count),
            ruleCount: ruleCount,
            targetPath: targetPath,
            bundleID: bundleID,
            isPasswordProtected: summary.isPasswordProtected,
            isReadable: readable
        )
        storeInfo(info, for: definition)
        return info
    }

    // MARK: - Package

    static func packageData(for definition: LocalPatchDefinition) throws -> Data {
        guard let url = PatchAssetLoader.url(for: definition) else {
            throw PatchDefinitionError.resourceNotFound(definition.fileName)
        }
        return try Data(contentsOf: url)
    }

    static func summary(for definition: LocalPatchDefinition) throws -> PatchPackageSummary {
        try PatchPackageCodec.inspect(packageData(for: definition))
    }

    /// Đọc patch và remap bundle ID về game đang chọn.
    static func load(_ definition: LocalPatchDefinition, password: String? = nil) throws -> LoadedPatch {
        let data = try packageData(for: definition)
        let summary = try PatchPackageCodec.inspect(data)
        let decoded = try PatchPackageCodec.decode(
            data,
            password: summary.isPasswordProtected ? password : nil
        )

        var project = decoded.project
        let targetBundleID = definition.game.rawValue
        project.rules = project.rules.map { rule in
            var updated = rule
            updated.bundleID = targetBundleID
            return updated
        }
        return LoadedPatch(project: project, isPasswordProtected: summary.isPasswordProtected)
    }

    /// Giải mã patch đang nhúng (tự lấy mật khẩu từ Keychain nếu cần).
    static func decodedProject(for definition: LocalPatchDefinition) -> PatchProject? {
        guard let data = try? packageData(for: definition) else { return nil }
        if let decoded = try? PatchPackageCodec.decode(data, password: nil) {
            return decoded.project
        }
        if let password = PatchPasswordStore.load(for: definition.id),
           let decoded = try? PatchPackageCodec.decode(data, password: password) {
            return decoded.project
        }
        return nil
    }

    // MARK: - Container

    static func containerURL(for bundleID: String) throws -> URL {
        var resolveError: NSString?
        if let path = MCMResolveContainerPath(bundleID, &resolveError) {
            return URL(fileURLWithPath: path, isDirectory: true)
        }

        var legacyError: NSString?
        if let path = MCMActivateContainerPath(2, bundleID, false, &legacyError) {
            return URL(fileURLWithPath: path, isDirectory: true)
        }

        let details = [resolveError, legacyError]
            .compactMap { $0 as String? }
            .filter { !$0.isEmpty }
        let detail = details.isEmpty ? "unknown" : details.joined(separator: " | ")
        throw PatchPackageError.targetAppUnavailable("\(bundleID) (MCM: \(detail))")
    }

    /// Ghi thử ngay trong **thư mục chứa file đích** — container gốc có thể ghi được
    /// nhưng thư mục asset thì không, và ngược lại.
    static func probeDirectoryWrite(_ directory: URL) -> String? {
        let fileManager = FileManager.default
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: directory.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            return "thư mục đích không tồn tại: \(directory.path)"
        }
        let probe = directory.appendingPathComponent(".3105-probe-\(UUID().uuidString)")
        let payload = Data("3105".utf8)
        guard fileManager.createFile(atPath: probe.path, contents: payload) else {
            return "không tạo được file trong thư mục đích (\(errnoDescription()))"
        }
        defer { try? fileManager.removeItem(at: probe) }
        guard let readBack = try? Data(contentsOf: probe), readBack == payload else {
            return "đọc lại file thử trong thư mục đích thất bại"
        }
        return nil
    }

    /// Liệt kê tất cả bản sao của một file trong container (trừ bản chính).
    /// Free Fire có bản giữ asset ở cả contentcache lẫn thư mục cache tạm; chỉ ghi 1 chỗ
    /// thì game vẫn đọc bản còn lại → patch "không có tác dụng".
    private static func siblingCopies(
        of primary: URL,
        under root: URL,
        limit: Int = 4
    ) -> [URL] {
        let fileManager = FileManager.default
        let name = primary.lastPathComponent
        guard !name.isEmpty,
              let enumerator = fileManager.enumerator(
                at: root,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants],
                errorHandler: { _, _ in true }
              )
        else { return [] }

        var found: [URL] = []
        var visited = 0
        for case let url as URL in enumerator {
            visited += 1
            if visited > 120_000 { break }
            guard url.lastPathComponent == name, url.path != primary.path else { continue }
            if (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true {
                found.append(url)
                if found.count >= limit { break }
            }
        }
        return found
    }

    /// Mở rộng danh sách rule: mỗi rule ghi vào **mọi bản sao** của file đích.
    private static func expandRulesForAllCopies(
        _ rules: [PatchRule],
        containerRoot: URL
    ) throws -> (rules: [PatchRule], usedFallback: Bool) {
        var expanded: [PatchRule] = []
        var usedFallback = false
        var seen = Set<String>()

        for rule in rules {
            let resolved = try resolveTarget(rule: rule, containerRoot: containerRoot)
            if resolved.usedPathFallback { usedFallback = true }

            var targets = [resolved.url]
            targets.append(contentsOf: siblingCopies(of: resolved.url, under: containerRoot))

            for target in targets {
                let path = relativePath(of: target, in: containerRoot)
                guard seen.insert(path).inserted else { continue }
                expanded.append(PatchRule(
                    id: UUID(),
                    bundleID: rule.bundleID,
                    relativePath: path,
                    replacementFilename: rule.replacementFilename,
                    replacementData: rule.replacementData,
                    originalData: rule.originalData
                ))
            }
        }
        return (expanded, usedFallback)
    }

    private static func verifyWritten(
        _ rules: [PatchRule],
        containerRoot: URL
    ) throws -> (firstTarget: URL, firstHex: String) {
        var firstTarget: URL?
        var firstHex = ""
        for rule in rules {
            let target = try PatchPathValidator.resolveContainedTargetURL(
                relativePath: rule.relativePath,
                containerRoot: containerRoot
            )
            let hex = try PatchTransaction.sha256Hex(ofFileAt: target)
            guard hex == PatchTransaction.sha256Hex(of: rule.replacementData) else {
                throw PatchPackageError.applyFailed
            }
            if firstTarget == nil {
                firstTarget = target
                firstHex = hex
            }
        }
        guard let firstTarget else { throw PatchPackageError.invalidProject }
        return (firstTarget, firstHex)
    }

    static func gameProcessRunning() -> Int {
        var detail: NSString?
        return MCMGameProcessRunning(&detail)
    }

    /// Ghi thử một file nhỏ rồi đọc lại + xoá. Trả về nil nếu container thật sự cho ghi.
    /// Đây là bước quyết định: nhiều máy mở được container nhưng token sandbox chỉ cho đọc.
    @discardableResult
    static func probeWriteAccess(at root: URL) -> String? {
        let fileManager = FileManager.default
        let probe = root.appendingPathComponent(".3105-probe-\(UUID().uuidString)")
        let payload = Data("3105".utf8)
        guard fileManager.createFile(atPath: probe.path, contents: payload) else {
            return "container không cho tạo file (\(errnoDescription()))"
        }
        defer { try? fileManager.removeItem(at: probe) }
        guard let readBack = try? Data(contentsOf: probe), readBack == payload else {
            return "đọc lại file thử trong container thất bại"
        }
        return nil
    }

    // MARK: - Target resolution

    /// Tìm file đích thật trong container.
    ///
    /// Nếu đường dẫn trong gói patch không còn tồn tại (game đổi cấu trúc giữa các bản),
    /// app quét container theo **tên file** để tìm đúng file game đang dùng. Nhờ vậy patch
    /// vẫn vào đúng chỗ thay vì ghi ra một file mới mà game không bao giờ đọc.
    static func resolveTarget(rule: PatchRule, containerRoot: URL) throws -> ResolvedTarget {
        let root = PatchPathValidator.canonicalFileURL(containerRoot)
        let intended = try PatchPathValidator.resolveContainedTargetURL(
            relativePath: rule.relativePath,
            containerRoot: root
        )
        if FileManager.default.fileExists(atPath: intended.path) {
            return ResolvedTarget(url: intended, usedPathFallback: false)
        }
        if let located = locateTarget(named: intended.lastPathComponent, under: root, preferredRelativePath: rule.relativePath) {
            return ResolvedTarget(url: located, usedPathFallback: true)
        }
        throw PatchPackageError.targetFileMissing(rule.relativePath)
    }

    private static func locateTarget(named fileName: String, under root: URL, preferredRelativePath: String) -> URL? {
        guard !fileName.isEmpty else { return nil }
        let fileManager = FileManager.default

        let cacheKey = root.path + "|" + fileName
        lookupLock.lock()
        let cached = locatedCache[cacheKey]
        lookupLock.unlock()
        if let cached, fileManager.fileExists(atPath: cached.path) {
            return cached
        }

        guard let enumerator = fileManager.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants],
            errorHandler: { _, _ in true }
        ) else { return nil }

        let rootDepth = root.pathComponents.count
        let limit = 80_000
        var visited = 0
        var matches: [URL] = []

        for case let url as URL in enumerator {
            visited += 1
            if visited > limit { break }
            if url.pathComponents.count - rootDepth > 10 {
                enumerator.skipDescendants()
                continue
            }
            guard url.lastPathComponent == fileName else { continue }
            if (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true {
                matches.append(url)
                if matches.count >= 8 { break }
            }
        }

        guard !matches.isEmpty else { return nil }
        if matches.count == 1 {
            lookupLock.lock()
            locatedCache[cacheKey] = matches[0]
            lookupLock.unlock()
            return matches[0]
        }

        let preferred = preferredRelativePath.split(separator: "/").map(String.init)
        func score(_ url: URL) -> Int {
            var count = 0
            for (left, right) in zip(url.pathComponents.reversed(), preferred.reversed()) {
                if left != right { break }
                count += 1
            }
            return count
        }
        let best = matches.max { score($0) < score($1) }
        if let best {
            lookupLock.lock()
            locatedCache[cacheKey] = best
            lookupLock.unlock()
        }
        return best
    }

    static func relativePath(of url: URL, in root: URL) -> String {
        let rootPath = PatchPathValidator.canonicalFileURL(root).path
        let targetPath = PatchPathValidator.canonicalFileURL(url).path
        guard targetPath.hasPrefix(rootPath + "/") else { return url.lastPathComponent }
        return String(targetPath.dropFirst(rootPath.count + 1))
    }

    private static func hasUnityHeader(at url: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        let head = (try? handle.read(upToCount: 7)) ?? Data()
        return head == Data("UnityFS".utf8)
    }

    // MARK: - State

    static func isApplied(_ definition: LocalPatchDefinition) -> Bool {
        receipt(for: definition) != nil
    }

    /// Kiểm tra trực tiếp file trong container game xem đã đúng nội dung replacement chưa.
    static func contentMatchesReplacement(_ definition: LocalPatchDefinition) -> Bool {
        guard let project = decodedProject(for: definition),
              let rule = project.rules.first,
              let container = try? containerURL(for: rule.bundleID),
              let resolved = try? resolveTarget(rule: rule, containerRoot: container),
              let currentHex = try? PatchTransaction.sha256Hex(ofFileAt: resolved.url)
        else {
            return false
        }
        return currentHex == PatchTransaction.sha256Hex(of: rule.replacementData)
    }

    /// Trạng thái thật: đọc file trong game, so với nội dung patch.
    /// - `.applied`: file trong game đúng là bản đã patch.
    /// - `.reverted`: từng patch nhưng game đã ghi đè lại bản gốc (hoặc update game).
    /// - `.off`: chưa patch.
    static func state(for definition: LocalPatchDefinition) -> PatchState {
        guard let project = decodedProject(for: definition),
              let rule = project.rules.first,
              let container = try? containerURL(for: definition.game.rawValue),
              let resolved = try? resolveTarget(rule: rule, containerRoot: container),
              let currentHex = try? PatchTransaction.sha256Hex(ofFileAt: resolved.url)
        else {
            return receipt(for: definition) != nil ? .unknown : .off
        }
        if currentHex == PatchTransaction.sha256Hex(of: rule.replacementData) {
            return .applied
        }
        return receipt(for: definition) != nil ? .reverted : .off
    }

    // MARK: - Apply / Restore (patch nhúng sẵn)

    @discardableResult
    static func apply(
        _ definition: LocalPatchDefinition,
        password: String? = nil
    ) throws -> PatchApplyReport {
        // Mỗi thời điểm chỉ bật 1 patch cho 1 game: các patch cùng ghi vào một file
        // asset, bật chồng nhau sẽ làm hỏng bản gốc khi tắt.
        for other in LocalPatchDefinitions.definitions(for: definition.game)
        where other.id != definition.id && isApplied(other) {
            do {
                try restore(other)
            } catch {
                // Receipt cũ nhưng file đã không còn là bản patch → bỏ receipt, không chặn.
                if contentMatchesReplacement(other) {
                    throw PatchPackageError.restoreFailed
                }
                removeReceipt(for: other)
            }
        }

        let loaded = try load(definition, password: password)
        let bundleID = definition.game.rawValue
        let container = try containerURL(for: bundleID)

        if let probeError = probeWriteAccess(at: container) {
            throw PatchPackageError.writeDenied(probeError)
        }

        var project = loaded.project
        project.rules = project.rules.map { rule in
            var updated = rule
            updated.bundleID = bundleID
            return updated
        }

        let expanded = try expandRulesForAllCopies(project.rules, containerRoot: container)
        project.rules = expanded.rules
        guard let primaryRule = project.rules.first else {
            throw PatchPackageError.invalidProject
        }

        // Quyền ghi phải đúng ngay tại thư mục chứa file đích, không chỉ ở gốc container.
        let primaryTarget = try PatchPathValidator.resolveContainedTargetURL(
            relativePath: primaryRule.relativePath,
            containerRoot: container
        )
        if let directoryError = probeDirectoryWrite(primaryTarget.deletingLastPathComponent()) {
            throw PatchPackageError.writeDenied(directoryError)
        }

        let receipt = try PatchTransaction.apply(
            project: project,
            backupRoot: try PatchProjectLibrary.backupRootURL(),
            containerResolver: { try containerURL(for: $0) },
            requireExistingTarget: true
        )
        store(receipt, for: definition)

        let verified = try verifyWritten(project.rules, containerRoot: container)

        return PatchApplyReport(
            targetPath: verified.firstTarget.path,
            containerPath: container.path,
            bytesWritten: primaryRule.replacementData.count,
            sha256Hex: verified.firstHex,
            usedPathFallback: expanded.usedFallback,
            unityHeaderOK: hasUnityHeader(at: verified.firstTarget),
            copyCount: project.rules.count,
            gameRunning: gameProcessRunning(),
            finishedAt: Date()
        )
    }

    static func restore(_ definition: LocalPatchDefinition) throws {
        guard let receipt = receipt(for: definition) else {
            throw PatchPackageError.restoreFailed
        }
        try PatchTransaction.restore(
            receipt: receipt,
            containerResolver: { try containerURL(for: $0) }
        )
        removeReceipt(for: definition)
    }

    // MARK: - Apply / Restore (project tự tạo hoặc nhập từ .3105)

    @discardableResult
    static func applyProject(_ project: PatchProject, password: String? = nil) throws -> PatchApplyReport {
        _ = password
        var roots: [String: URL] = [:]
        var prepared: [PatchRule] = []
        var usedFallback = false

        for rule in project.rules {
            let bundleID = try PatchPathValidator.canonicalBundleIdentifier(rule.bundleID)
            let root: URL
            if let cached = roots[bundleID] {
                root = cached
            } else {
                root = try containerURL(for: bundleID)
                if let probeError = probeWriteAccess(at: root) {
                    throw PatchPackageError.writeDenied(probeError)
                }
                roots[bundleID] = root
            }

            let expanded = try expandRulesForAllCopies([rule], containerRoot: root)
            if expanded.usedFallback { usedFallback = true }
            prepared.append(contentsOf: expanded.rules)
        }

        var resolvedProject = project
        resolvedProject.rules = prepared
        guard let primary = prepared.first,
              let root = roots[primary.bundleID] else {
            throw PatchPackageError.invalidProject
        }

        let primaryTarget = try PatchPathValidator.resolveContainedTargetURL(
            relativePath: primary.relativePath,
            containerRoot: root
        )
        if let directoryError = probeDirectoryWrite(primaryTarget.deletingLastPathComponent()) {
            throw PatchPackageError.writeDenied(directoryError)
        }

        let receipt = try PatchTransaction.apply(
            project: resolvedProject,
            backupRoot: try PatchProjectLibrary.backupRootURL(),
            containerResolver: { try containerURL(for: $0) },
            requireExistingTarget: true
        )
        store(receipt, forKey: receiptKey(projectID: project.id))

        let verified = try verifyWritten(prepared, containerRoot: root)

        return PatchApplyReport(
            targetPath: verified.firstTarget.path,
            containerPath: root.path,
            bytesWritten: primary.replacementData.count,
            sha256Hex: verified.firstHex,
            usedPathFallback: usedFallback,
            unityHeaderOK: hasUnityHeader(at: verified.firstTarget),
            copyCount: prepared.count,
            gameRunning: gameProcessRunning(),
            finishedAt: Date()
        )
    }

    static func restoreProject(projectID: UUID) throws {
        let key = receiptKey(projectID: projectID)
        guard let receipt = receipt(forKey: key) else {
            throw PatchPackageError.restoreFailed
        }
        try PatchTransaction.restore(
            receipt: receipt,
            containerResolver: { try containerURL(for: $0) }
        )
        removeReceipt(forKey: key)
    }

    static func projectReceipt(projectID: UUID) -> PatchTransactionReceipt? {
        receipt(forKey: receiptKey(projectID: projectID))
    }

    /// Bật/tắt một rule của project (ghi thẳng file thay thế hoặc file gốc).
    static func setRuleState(_ isOn: Bool, rule: PatchRule) throws {
        let container = try containerURL(for: rule.bundleID)
        if let probeError = probeWriteAccess(at: container) {
            throw PatchPackageError.writeDenied(probeError)
        }
        let resolved = try resolveTarget(rule: rule, containerRoot: container)
        let data: Data
        if isOn {
            data = rule.replacementData
        } else if let original = rule.originalData {
            data = original
        } else {
            throw PatchPackageError.invalidProject
        }
        try PatchTransaction.writeVerified(data, to: resolved.url, requireExistingTarget: true)
    }

    static func ruleState(for rule: PatchRule) -> Bool? {
        guard let container = try? containerURL(for: rule.bundleID),
              let resolved = try? resolveTarget(rule: rule, containerRoot: container),
              let currentHex = try? PatchTransaction.sha256Hex(ofFileAt: resolved.url) else {
            return nil
        }
        if currentHex == PatchTransaction.sha256Hex(of: rule.replacementData) {
            return true
        }
        if let original = rule.originalData, currentHex == PatchTransaction.sha256Hex(of: original) {
            return false
        }
        return nil
    }

    // MARK: - Directories

    private static func prepareDirectories(for project: PatchProject, containerRoot: URL) throws {
        let fileManager = FileManager.default
        var created = Set<String>()

        for rule in project.rules {
            let relativePath = try PatchPathValidator.canonicalRelativePath(rule.relativePath)
            let components = relativePath.split(separator: "/").map(String.init)
            guard components.count > 1 else { continue }

            let parentPath = components.dropLast().joined(separator: "/")
            guard created.insert(parentPath).inserted else { continue }

            let parentURL = try PatchPathValidator.resolveContainedTargetURL(
                relativePath: parentPath,
                containerRoot: containerRoot
            )
            if !fileManager.fileExists(atPath: parentURL.path) {
                try fileManager.createDirectory(
                    at: parentURL,
                    withIntermediateDirectories: true
                )
            }
        }
    }

    // MARK: - Receipt persistence

    private static var cachedReceipts: [String: PatchTransactionReceipt]?

    private struct StoredReceipt: Codable {
        let definitionID: String
        let transactionID: UUID
        let projectID: UUID
        let journalPath: String
    }

    private static func receiptKey(projectID: UUID) -> String {
        "project.\(projectID.uuidString)"
    }

    private static func storeURL() throws -> URL {
        let base = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]
        let directory = base.appendingPathComponent("LocalPatch", isDirectory: true)
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        return directory.appendingPathComponent("receipts.plist")
    }

    private static func loadReceipts() -> [String: PatchTransactionReceipt] {
        if let cachedReceipts {
            return cachedReceipts
        }
        var result: [String: PatchTransactionReceipt] = [:]
        if let url = try? storeURL(),
           let data = try? Data(contentsOf: url),
           let stored = try? PropertyListDecoder().decode([StoredReceipt].self, from: data) {
            for item in stored {
                let journalURL = URL(fileURLWithPath: item.journalPath)
                guard FileManager.default.fileExists(atPath: journalURL.path) else { continue }
                result[item.definitionID] = PatchTransactionReceipt(
                    id: item.transactionID,
                    projectID: item.projectID,
                    journalURL: journalURL
                )
            }
        }
        cachedReceipts = result
        return result
    }

    private static func persistReceipts(_ receipts: [String: PatchTransactionReceipt]) {
        let stored: [StoredReceipt] = receipts.map { item in
            StoredReceipt(
                definitionID: item.key,
                transactionID: item.value.id,
                projectID: item.value.projectID,
                journalPath: item.value.journalURL.path
            )
        }
        guard let url = try? storeURL(),
              let data = try? PropertyListEncoder().encode(stored) else { return }
        try? data.write(to: url, options: .atomic)
    }

    private static func receipt(for definition: LocalPatchDefinition) -> PatchTransactionReceipt? {
        receipt(forKey: definition.id)
    }

    private static func receipt(forKey key: String) -> PatchTransactionReceipt? {
        loadReceipts()[key]
    }

    private static func store(
        _ receipt: PatchTransactionReceipt,
        for definition: LocalPatchDefinition
    ) {
        store(receipt, forKey: definition.id)
    }

    private static func store(_ receipt: PatchTransactionReceipt, forKey key: String) {
        var receipts = loadReceipts()
        receipts[key] = receipt
        cachedReceipts = receipts
        persistReceipts(receipts)
    }

    private static func removeReceipt(for definition: LocalPatchDefinition) {
        removeReceipt(forKey: definition.id)
    }

    private static func removeReceipt(forKey key: String) {
        var receipts = loadReceipts()
        receipts.removeValue(forKey: key)
        cachedReceipts = receipts
        persistReceipts(receipts)
    }

    // MARK: - Diagnostics

    struct DiagnosticLine: Identifiable, Equatable {
        let id = UUID()
        let title: String
        let value: String
        let isOK: Bool
    }

    /// Kiểm tra thật từng bước của đường đi patch và trả về đúng chỗ đang tắc.
    static func diagnose(_ definition: LocalPatchDefinition) -> [DiagnosticLine] {
        var lines: [DiagnosticLine] = []

        // 1. File patch nhúng trong app
        if let url = PatchAssetLoader.url(for: definition) {
            let size = (try? Data(contentsOf: url).count) ?? 0
            lines.append(DiagnosticLine(
                title: "File patch trong app",
                value: "\(url.lastPathComponent) • \(size) bytes",
                isOK: size > 0
            ))
        } else {
            lines.append(DiagnosticLine(
                title: "File patch trong app",
                value: "Không tìm thấy \(definition.fileName) trong bundle",
                isOK: false
            ))
            return lines
        }

        // 2. Giải mã gói patch
        let project = decodedProject(for: definition)
        if let project, let rule = project.rules.first {
            lines.append(DiagnosticLine(
                title: "Giải mã gói patch",
                value: "\(project.rules.count) rule • đích: \(rule.relativePath)",
                isOK: true
            ))
        } else {
            lines.append(DiagnosticLine(
                title: "Giải mã gói patch",
                value: "Không giải mã được (cần mật khẩu hoặc gói hỏng)",
                isOK: false
            ))
        }

        // 3. Mở container game
        let container: URL
        do {
            container = try containerURL(for: definition.game.rawValue)
            lines.append(DiagnosticLine(
                title: "Mở container game",
                value: container.path,
                isOK: true
            ))
        } catch let error as PatchPackageError {
            var detail = "không mở được"
            if case .targetAppUnavailable(let message) = error { detail = message }
            lines.append(DiagnosticLine(title: "Mở container game", value: detail, isOK: false))
            return lines
        } catch {
            lines.append(DiagnosticLine(title: "Mở container game", value: "lỗi không xác định", isOK: false))
            return lines
        }

        // 3b. Thư viện MCM / sandbox extension
        lines.append(DiagnosticLine(
            title: "MCM / sandbox",
            value: MCMDebugSummary(),
            isOK: MCMBridgeAvailable()
        ))

        // 4. Quyền ghi thật
        if let probeError = probeWriteAccess(at: container) {
            lines.append(DiagnosticLine(title: "Quyền ghi container", value: probeError, isOK: false))
        } else {
            lines.append(DiagnosticLine(title: "Quyền ghi container", value: "OK (đã tạo & xoá file thử)", isOK: true))
        }

        // 4b. Game còn đang chạy thì file sẽ bị ghi đè khi game thoát.
        var runningDetail: NSString?
        let running = MCMGameProcessRunning(&runningDetail)
        lines.append(DiagnosticLine(
            title: "Game đang chạy",
            value: running == 1
                ? "CÓ — hãy thoát hẳn game (vuốt khỏi đa nhiệm) rồi patch lại"
                : (running == 0 ? "không (OK)" : (runningDetail as String? ?? "không kiểm tra được")),
            isOK: running != 1
        ))

        // 5. File đích trong game
        guard let rule = project?.rules.first else {
            lines.append(DiagnosticLine(title: "File đích trong game", value: "chưa đọc được rule", isOK: false))
            return lines
        }
        do {
            let resolved = try resolveTarget(rule: rule, containerRoot: container)
            let size = (try? FileManager.default.attributesOfItem(atPath: resolved.url.path)[.size] as? NSNumber)?.intValue ?? 0
            let suffix = resolved.usedPathFallback ? " (dò lại theo tên file)" : ""
            lines.append(DiagnosticLine(
                title: "File đích trong game",
                value: "\(resolved.url.path)\(suffix) • \(size) bytes",
                isOK: true
            ))

            let copies = siblingCopies(of: resolved.url, under: container)
            lines.append(DiagnosticLine(
                title: "Bản sao khác của file",
                value: copies.isEmpty
                    ? "không có (chỉ 1 file)"
                    : "\(copies.count) bản sao khác — sẽ ghi tất cả: \(copies.map { $0.lastPathComponent }.joined(separator: ", "))",
                isOK: true
            ))

            if let directoryError = probeDirectoryWrite(resolved.url.deletingLastPathComponent()) {
                lines.append(DiagnosticLine(title: "Quyền ghi thư mục đích", value: directoryError, isOK: false))
            } else {
                lines.append(DiagnosticLine(title: "Quyền ghi thư mục đích", value: "OK", isOK: true))
            }

            if let currentHex = try? PatchTransaction.sha256Hex(ofFileAt: resolved.url) {
                let matches = currentHex == PatchTransaction.sha256Hex(of: rule.replacementData)
                lines.append(DiagnosticLine(
                    title: "Nội dung hiện tại",
                    value: matches
                        ? "ĐANG LÀ BẢN PATCH (SHA-256 khớp)"
                        : "Bản gốc / bản khác (SHA-256 khác patch)",
                    isOK: matches
                ))
            } else {
                lines.append(DiagnosticLine(title: "Đọc file đích", value: "không đọc được", isOK: false))
            }
        } catch let error as PatchPackageError {
            var detail = "không tìm thấy"
            if case .targetFileMissing(let path) = error { detail = "không tồn tại: \(path)" }
            lines.append(DiagnosticLine(title: "File đích trong game", value: detail, isOK: false))
        } catch {
            lines.append(DiagnosticLine(title: "File đích trong game", value: "lỗi", isOK: false))
        }

        return lines
    }

    private static func errnoDescription() -> String {
        let code = errno
        return "\(code): \(String(cString: strerror(code)))"
    }
}

// MARK: - Password storage

/// Lưu mật khẩu của các patch được bảo vệ trong Keychain (không ghi plaintext ra file).
enum PatchPasswordStore {
    private static let service = "com.apple.mobile.MobileHouseArrest.patch-passwords"

    static func save(_ password: String, for definitionID: String) {
        guard !password.isEmpty else { return }
        let data = Data(password.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: definitionID
        ]
        let update: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let status = SecItemUpdate(query as CFDictionary, update as CFDictionary)
        if status == errSecSuccess { return }
        guard status == errSecItemNotFound else { return }
        var item = query
        update.forEach { item[$0.key] = $0.value }
        _ = SecItemAdd(item as CFDictionary, nil)
    }

    static func load(for definitionID: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: definitionID,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let password = String(data: data, encoding: .utf8),
              !password.isEmpty
        else { return nil }
        return password
    }

    static func delete(for definitionID: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: definitionID
        ]
        _ = SecItemDelete(query as CFDictionary)
    }
}
