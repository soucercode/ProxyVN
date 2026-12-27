import Foundation

// MARK: - Game Variant

/// Chỉ còn Free Fire VN (com.garena.ffvn).
enum LocalGameVariant: String, CaseIterable, Identifiable {
    case freeFireVN = "com.garena.ffvn"

    var id: String {
        rawValue
    }

    var displayName: String {
        "Free Fire VN"
    }

    var iconAssetName: String {
        "FreeFire"
    }

    /// URL scheme dùng để mở game.
    var urlScheme: String {
        "freefire"
    }
}

// MARK: - Target Group

/// Nhóm file đích mà một patch ghi vào.
///
/// Quan trọng vì patch chỉ được ghi vào **đúng** file mà nó nhắm tới, và hai
/// patch cùng nhóm thì không thể bật cùng lúc (ghi đè lên nhau).
enum PatchTargetGroup: String {
    /// `assetindex.*` — nhóm Proxy / Aim.
    case assetIndex

    /// `shaders.*` — nhóm Định vị.
    case shader

    /// `optionalab_avatar_*` — nhóm Mod nhân vật FFVN.
    case mod

    var label: String {
        switch self {
        case .assetIndex:
            return "assetindex"
        case .shader:
            return "shaders"
        case .mod:
            return "mod"
        }
    }
}

// MARK: - Patch Feature

/// Danh sách 25 chức năng khớp 1:1 với 25 file `.3105` trên server-vps.
enum LocalPatchFeature: String, CaseIterable, Identifiable {
    // MARK: Tab Proxy (11 chức năng mới — assetindex)
    case ffvnAimBung = "FFVN AIM BỤNG"
    case ffvnAimDrag = "FFVN AIM DRAG"
    case ffvnAimHead = "FFVN AIMHEAD"
    case ffvnNeck2 = "FFVN NECK-2"
    case ffvnR8 = "FFVN R8"
    case ffvnAimBotAntena = "FFVN AimBot - Antena"
    case ffvnBungAntena = "FFVN Bụng - Antena"
    case ffvnDragAntena = "FFVN Drag - Antena"
    case ffvnHeadAntena = "FFVN Head - Antena"
    case ffvnMagicAntena = "FFVN Magic - Antena"
    case ffvnNeckAntena = "FFVN Neck - Antena"

    // MARK: Tab Định vị (3 chức năng — đã bỏ FFVN Định vị súng thường)
    case dinhViDo = "FFVN Định vị súng ( Đỏ )"
    case sungDo = "SÚNG ĐỎ"
    case dinhViMau = "FFVN Định vị màu"

    // MARK: Tab Mod FFVN (11 chức năng — kèm đủ ảnh v1..v4, v6..v10 & Ignis)
    case modAlok = "Mod Alok FFVN"
    case modAlokV1 = "Mod Alok v1"
    case modAlokV2 = "Mod Alok v2"
    case modAlokV3 = "Mod Alok v3"
    case modAlokV4 = "Mod Alok v4"
    case modAlokV6 = "Mod Alok v6"
    case modAlokV7 = "Mod Alok v7"
    case modAlokV8 = "Mod Alok v8"
    case modAlokV9 = "Mod Alok v9"
    case modAlokV10 = "Mod Alok v10"
    case modIgnis = "Mod IGNIS FFVN"

    var id: String {
        rawValue
    }

    /// Tên hiển thị trên giao diện.
    var displayName: String {
        rawValue
    }

    /// Mô tả ngắn hiển thị ngay dưới tên patch.
    var summary: String {
        switch self {
        case .ffvnAimBung:
            return "Aim bụng — bám tâm ổn định"
        case .ffvnAimDrag:
            return "Aim drag — hỗ trợ kéo tâm mượt"
        case .ffvnAimHead:
            return "Aim head — bám đầu chính xác"
        case .ffvnNeck2:
            return "Neck v2 — kéo tâm lên cổ"
        case .ffvnR8:
            return "FFVN R8 — bản tối ưu bám tâm"
        case .ffvnAimBotAntena:
            return "AimBot kết hợp Antena định vị"
        case .ffvnBungAntena:
            return "Aim bụng kết hợp Antena"
        case .ffvnDragAntena:
            return "Aim drag kết hợp Antena"
        case .ffvnHeadAntena:
            return "Aim head kết hợp Antena"
        case .ffvnMagicAntena:
            return "Magic kết hợp Antena"
        case .ffvnNeckAntena:
            return "Aim cổ kết hợp Antena"
        case .dinhViDo:
            return "Định vị súng — bản đỏ"
        case .sungDo:
            return "Định vị súng đỏ — bản mới"
        case .dinhViMau:
            return "Định vị súng — đổi màu ô (cyan / hồng / vàng)"
        case .modAlok:
            return "Mod nhân vật Alok FFVN"
        case .modAlokV1:
            return "Mod Alok v1 — Vest trắng FFVN"
        case .modAlokV2:
            return "Mod Alok v2 — AWM Hắc Ảnh Tinh Hà"
        case .modAlokV3:
            return "Mod Alok v3 — AWM Hắc Ảnh Tinh Hà (Full hiệu ứng)"
        case .modAlokV4:
            return "Mod Alok v4 — Áo đầu lâu & AWM Hắc Ảnh Tinh Hà"
        case .modAlokV6:
            return "Mod Alok v6 — Áo hồng cánh trắng"
        case .modAlokV7:
            return "Mod Alok v7 — Mũ đen áo đỏ đen"
        case .modAlokV8:
            return "Mod Alok v8 — Áo đen vân sóng"
        case .modAlokV9:
            return "Mod Alok v9 — Áo sọc xanh trắng số 10"
        case .modAlokV10:
            return "Mod Alok v10 — Áo đen viền vàng"
        case .modIgnis:
            return "Mod nhân vật Ignis FFVN"
        }
    }

    /// SF Symbol của từng chức năng (iOS 15+).
    var iconName: String {
        switch self {
        case .ffvnAimBung, .ffvnAimDrag, .ffvnAimHead, .ffvnNeck2:
            return "target"
        case .ffvnR8:
            return "bolt.fill"
        case .ffvnAimBotAntena, .ffvnBungAntena, .ffvnDragAntena,
             .ffvnHeadAntena, .ffvnMagicAntena, .ffvnNeckAntena:
            return "antenna.radiowaves.left.and.right"
        case .dinhViDo, .sungDo, .dinhViMau:
            return "scope"
        case .modAlok, .modAlokV1, .modAlokV2, .modAlokV3, .modAlokV4,
             .modAlokV6, .modAlokV7, .modAlokV8, .modAlokV9, .modAlokV10,
             .modIgnis:
            return "person.2.fill"
        }
    }

    /// Ảnh xem trước nội dung patch (asset catalog). `nil` = không có ảnh.
    var previewImageName: String? {
        switch self {
        case .dinhViDo, .sungDo:
            return "PatchDinhViDo"
        case .dinhViMau:
            return "PatchDinhViMau"
        case .modAlok:
            return "ModAlokFFVN"
        case .modAlokV1:
            return "ModAlokV1FFVN"
        case .modAlokV2:
            return "ModAlokV2FFVN"
        case .modAlokV3:
            return "ModAlokV3FFVN"
        case .modAlokV4:
            return "ModAlokV4FFVN"
        case .modAlokV6:
            return "ModAlokV6FFVN"
        case .modAlokV7:
            return "ModAlokV7FFVN"
        case .modAlokV8:
            return "ModAlokV8FFVN"
        case .modAlokV9:
            return "ModAlokV9FFVN"
        case .modAlokV10:
            return "ModAlokV10FFVN"
        case .modIgnis:
            return "ModIgnisFFVN"
        default:
            return nil
        }
    }

    var bundledResourceName: String? {
        nil
    }

    /// Khoá duy nhất khớp 1:1 với `PATCH_CATALOG` trên server-vps (`<key>.3105`).
    var importKey: String {
        switch self {
        case .ffvnAimBung:
            return "ffvn-aim-bung"
        case .ffvnAimDrag:
            return "ffvn-aim-drag"
        case .ffvnAimHead:
            return "ffvn-aimhead"
        case .ffvnNeck2:
            return "ffvn-neck-2"
        case .ffvnR8:
            return "ffvn-r8"
        case .ffvnAimBotAntena:
            return "ffvn-aimbot-antena"
        case .ffvnBungAntena:
            return "ffvn-bung-antena"
        case .ffvnDragAntena:
            return "ffvn-drag-antena"
        case .ffvnHeadAntena:
            return "ffvn-head-antena"
        case .ffvnMagicAntena:
            return "ffvn-magic-antena"
        case .ffvnNeckAntena:
            return "ffvn-neck-antena"
        case .dinhViDo:
            return "dinh-vi-sung-do"
        case .sungDo:
            return "sung-do"
        case .dinhViMau:
            return "dinh-vi-mau"
        case .modAlok:
            return "mod-alok-ffvn"
        case .modAlokV1:
            return "mod-alok-v1-ffvn"
        case .modAlokV2:
            return "mod-alok-v2-ffvn"
        case .modAlokV3:
            return "mod-alok-v3-ffvn"
        case .modAlokV4:
            return "mod-alok-v4-ffvn"
        case .modAlokV6:
            return "mod-alok-v6-ffvn"
        case .modAlokV7:
            return "mod-alok-v7-ffvn"
        case .modAlokV8:
            return "mod-alok-v8-ffvn"
        case .modAlokV9:
            return "mod-alok-v9-ffvn"
        case .modAlokV10:
            return "mod-alok-v10-ffvn"
        case .modIgnis:
            return "mod-ignis-ffvn"
        }
    }

    /// Tên file `.3105` gốc — dùng để khớp khi người dùng thả file vào app.
    var sourceFileName: String {
        "\(rawValue).3105"
    }

    /// File đích mà patch này ghi vào.
    var targetGroup: PatchTargetGroup {
        switch self {
        case .dinhViDo, .sungDo, .dinhViMau:
            return .shader
        case .modAlok, .modAlokV1, .modAlokV2, .modAlokV3, .modAlokV4,
             .modAlokV6, .modAlokV7, .modAlokV8, .modAlokV9, .modAlokV10,
             .modIgnis:
            return .mod
        default:
            return .assetIndex
        }
    }

    var isUsuallyLocked: Bool {
        false
    }
}

// MARK: - Patch Definition

struct LocalPatchDefinition: Identifiable, Hashable {
    let id: String
    let feature: LocalPatchFeature
    let game: LocalGameVariant
    let resourceName: String
    let fileExtension: String

    var fileName: String {
        feature.sourceFileName
    }

    var displayName: String {
        feature.displayName
    }

    var summary: String {
        feature.summary
    }

    var iconName: String {
        feature.iconName
    }

    var previewImageName: String? {
        feature.previewImageName
    }

    var isBundled: Bool {
        false
    }

    var localDirectoryName: String {
        "Patches/\(game.rawValue)"
    }
}

// MARK: - Local Patch Definitions

enum LocalPatchDefinitions {

    static let bundledFileExtension = "3105"

    static let all: [LocalPatchDefinition] = LocalPatchFeature.allCases.map { feature in
        LocalPatchDefinition(
            id: "ffvn.\(feature.importKey)",
            feature: feature,
            game: .freeFireVN,
            resourceName: feature.rawValue,
            fileExtension: bundledFileExtension
        )
    }

    static func definition(
        for feature: LocalPatchFeature,
        game: LocalGameVariant
    ) -> LocalPatchDefinition? {
        all.first {
            $0.feature == feature &&
            $0.game == game
        }
    }

    static func definitions(
        for game: LocalGameVariant
    ) -> [LocalPatchDefinition] {
        all.filter {
            $0.game == game
        }
    }

    static func definitions(
        for feature: LocalPatchFeature
    ) -> [LocalPatchDefinition] {
        all.filter {
            $0.feature == feature
        }
    }

    static func resourceURL(
        for definition: LocalPatchDefinition
    ) -> URL? {
        PatchAssetLoader.url(for: definition)
    }

    static func appPatchDirectory(
        for game: LocalGameVariant
    ) -> URL {
        let baseDirectory =
            FileManager.default.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            )[0]

        return baseDirectory
            .appendingPathComponent("Patches", isDirectory: true)
            .appendingPathComponent(game.rawValue, isDirectory: true)
    }

    static func appPatchURL(
        for definition: LocalPatchDefinition
    ) -> URL {
        appPatchDirectory(for: definition.game)
            .appendingPathComponent(definition.fileName)
    }

    @discardableResult
    static func installBundledPatch(
        _ definition: LocalPatchDefinition
    ) throws -> URL {
        guard let sourceURL = resourceURL(for: definition) else {
            throw PatchDefinitionError.resourceNotFound(
                definition.fileName
            )
        }

        let destinationDirectory =
            appPatchDirectory(for: definition.game)

        try FileManager.default.createDirectory(
            at: destinationDirectory,
            withIntermediateDirectories: true
        )

        let destinationURL =
            appPatchURL(for: definition)

        if FileManager.default.fileExists(
            atPath: destinationURL.path
        ) {
            try FileManager.default.removeItem(
                at: destinationURL
            )
        }

        try FileManager.default.copyItem(
            at: sourceURL,
            to: destinationURL
        )

        return destinationURL
    }
}

// MARK: - Import Store

enum PatchImportStore {

    static let fileExtension = "3105"

    private static let magic = Data("3105PATCH".utf8)

    static func directory() -> URL {
        let base = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]
        return base
            .appendingPathComponent("Patches", isDirectory: true)
            .appendingPathComponent("Imported", isDirectory: true)
    }

    static func fileURL(for feature: LocalPatchFeature) -> URL {
        directory().appendingPathComponent("\(feature.importKey).\(fileExtension)")
    }

    static func url(for feature: LocalPatchFeature) -> URL? {
        let url = fileURL(for: feature)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return url
    }

    static func exists(_ feature: LocalPatchFeature) -> Bool {
        url(for: feature) != nil
    }

    @discardableResult
    static func importData(_ data: Data, for feature: LocalPatchFeature) throws -> URL {
        let decoded = PatchResourceObfuscator.decode(data)
        guard decoded.starts(with: magic) else {
            throw PatchImportError.notAPatchFile(feature.sourceFileName)
        }

        let dir = directory()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let destination = fileURL(for: feature)
        try data.write(to: destination, options: .atomic)

        guard let readBack = try? Data(contentsOf: destination),
              PatchResourceObfuscator.decode(readBack).starts(with: magic) else {
            throw PatchImportError.writeFailed(feature.sourceFileName)
        }
        return destination
    }

    @discardableResult
    static func importFile(at url: URL, for feature: LocalPatchFeature) throws -> URL {
        let accessing = url.startAccessingSecurityScopedResource()
        defer {
            if accessing { url.stopAccessingSecurityScopedResource() }
        }
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        return try importData(data, for: feature)
    }

    static func remove(_ feature: LocalPatchFeature) {
        let url = fileURL(for: feature)
        try? FileManager.default.removeItem(at: url)
    }

    static func importedCount() -> Int {
        LocalPatchFeature.allCases.filter { exists($0) }.count
    }

    static func match(fileName: String) -> LocalPatchFeature? {
        let target = normalized(fileName)
        guard !target.isEmpty else { return nil }

        for feature in LocalPatchFeature.allCases
        where normalized(feature.sourceFileName) == target || normalized(feature.importKey) == target {
            return feature
        }

        for feature in LocalPatchFeature.allCases {
            let name = normalized(feature.sourceFileName)
            if target.hasPrefix(name + " ") || target.hasPrefix(name) {
                return feature
            }
        }
        return nil
    }

    @discardableResult
    static func scanUserFolders() -> [LocalPatchFeature] {
        let fileManager = FileManager.default
        guard let documents = fileManager.urls(
            for: .documentDirectory,
            in: .userDomainMask
        ).first else { return [] }

        let folders = [
            documents.appendingPathComponent("Patches", isDirectory: true),
            documents
        ]

        var imported: [LocalPatchFeature] = []

        for folder in folders {
            guard let entries = try? fileManager.contentsOfDirectory(
                at: folder,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles, .skipsSubdirectoryDescendants]
            ) else { continue }

            for entry in entries {
                let ext = entry.pathExtension.lowercased()
                guard ext == fileExtension || ext == "dat" else { continue }
                guard let feature = match(fileName: entry.lastPathComponent) else { continue }
                guard let data = try? Data(contentsOf: entry, options: .mappedIfSafe) else { continue }
                guard (try? importData(data, for: feature)) != nil else { continue }
                if !imported.contains(feature) {
                    imported.append(feature)
                }
            }
        }

        return imported
    }

    static func normalized(_ value: String) -> String {
        let stripped = value
            .replacingOccurrences(of: ".\(fileExtension)", with: "", options: [.caseInsensitive])
            .replacingOccurrences(of: ".dat", with: "", options: [.caseInsensitive])
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "D")

        let cleaned = stripped.map { character -> Character in
            if character.isLetter || character.isNumber { return character }
            return " "
        }

        return String(cleaned)
            .split(separator: " ")
            .joined(separator: " ")
            .lowercased()
    }
}

enum PatchImportError: LocalizedError {
    case notAPatchFile(String)
    case writeFailed(String)

    var errorDescription: String? {
        switch self {
        case .notAPatchFile(let name):
            return "File \(name) không phải gói patch .3105 hợp lệ"
        case .writeFailed(let name):
            return "Không ghi được \(name) vào bộ nhớ app"
        }
    }
}

// MARK: - Obfuscation

enum PatchResourceObfuscator {

    private static let key: UInt8 = 0x5A
    private static let magic = Data("3105PATCH".utf8)

    static func decode(_ data: Data) -> Data {
        if data.starts(with: magic) {
            return data
        }
        var output = Data(count: data.count)
        output.withUnsafeMutableBytes { raw in
            data.withUnsafeBytes { source in
                guard let dst = raw.bindMemory(to: UInt8.self).baseAddress,
                      let src = source.bindMemory(to: UInt8.self).baseAddress else { return }
                for index in 0..<data.count {
                    dst[index] = src[index] ^ key
                }
            }
        }
        return output
    }
}

// MARK: - Errors

enum PatchDefinitionError: LocalizedError {

    case resourceNotFound(String)

    var errorDescription: String? {
        switch self {
        case .resourceNotFound(let fileName):
            return "Không tìm thấy patch: \(fileName)"
        }
    }
}
