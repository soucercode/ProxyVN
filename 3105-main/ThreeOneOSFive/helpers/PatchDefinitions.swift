import Foundation

// MARK: - Game Variant

enum LocalGameVariant: String, CaseIterable, Identifiable {
    case freeFire = "com.dts.freefireth"
    case freeFireMax = "com.dts.freefiremax"

    var id: String {
        rawValue
    }

    var displayName: String {
        switch self {
        case .freeFire:
            return "Free Fire"
        case .freeFireMax:
            return "Free Fire Max"
        }
    }

    var iconAssetName: String {
        switch self {
        case .freeFire:
            return "FreeFire"
        case .freeFireMax:
            return "FreeFireMax"
        }
    }
}

// MARK: - Patch Feature

enum LocalPatchFeature: String, CaseIterable, Identifiable {
    case aimBody = "Proxy Aim Body"
    case aimNeckV1 = "Proxy Aim Neck V1"
    case aimNeckV2 = "Proxy Aim Neck V2"
    case magicV4 = "Magic V4"
    case aimDrag = "Proxy Aim Drag"      // THÊM
    case location = "Định Vị"            // THÊM
    case cacheRes = "Cache Res"          // THÊM

    var id: String {
        rawValue
    }
}

// MARK: - Patch Definition

struct LocalPatchDefinition: Identifiable, Hashable {
    let id: String

    /// Tên chức năng hiển thị trên giao diện
    let feature: LocalPatchFeature

    /// Game tương ứng
    let game: LocalGameVariant

    /// Tên resource, không bao gồm extension
    let resourceName: String

    /// Extension của patch
    let fileExtension: String

    /// Tên file hoàn chỉnh
    var fileName: String {
        "\(resourceName).\(fileExtension)"
    }

    /// Thư mục lưu patch bên trong sandbox của chính app
    var localDirectoryName: String {
        "Patches/\(game.rawValue)"
    }
}

// MARK: - Local Patch Definitions

enum LocalPatchDefinitions {

    static let all: [LocalPatchDefinition] = [

        // MARK: Free Fire

        LocalPatchDefinition(
            id: "ffth.body",
            feature: .aimBody,
            game: .freeFire,
            resourceName: "Aim Body FFTH",
            fileExtension: "3105"
        ),

        LocalPatchDefinition(
            id: "ffth.v1",
            feature: .aimNeckV1,
            game: .freeFire,
            resourceName: "Aim Neck V1 FFTH",
            fileExtension: "3105"
        ),

        LocalPatchDefinition(
            id: "ffth.v2",
            feature: .aimNeckV2,
            game: .freeFire,
            resourceName: "Aim Neck V2 FFTH",
            fileExtension: "3105"
        ),

        LocalPatchDefinition(
            id: "ffth.magic",
            feature: .magicV4,
            game: .freeFire,
            resourceName: "Magic V4 FFTH",
            fileExtension: "3105"
        ),

        // MARK: Free Fire Max

        LocalPatchDefinition(
            id: "ffmax.body",
            feature: .aimBody,
            game: .freeFireMax,
            resourceName: "Aim Body FFMAX",
            fileExtension: "3105"
        ),

        LocalPatchDefinition(
            id: "ffmax.v1",
            feature: .aimNeckV1,
            game: .freeFireMax,
            resourceName: "Aim Neck V1 FFMAX",
            fileExtension: "3105"
        ),

        LocalPatchDefinition(
            id: "ffmax.v2",
            feature: .aimNeckV2,
            game: .freeFireMax,
            resourceName: "Aim Neck V2 FFMAX",
            fileExtension: "3105"
        ),

        LocalPatchDefinition(
            id: "ffmax.magic",
            feature: .magicV4,
            game: .freeFireMax,
            resourceName: "Magic V4 FFMAX",
            fileExtension: "3105"
        ),

        // MARK: Cache Res - Dùng file có sẵn

        LocalPatchDefinition(
            id: "ffth.cacheRes",
            feature: .cacheRes,
            game: .freeFire,
            resourceName: "Aim Body FFTH",
            fileExtension: "3105"
        ),

        LocalPatchDefinition(
            id: "ffmax.cacheRes",
            feature: .cacheRes,
            game: .freeFireMax,
            resourceName: "Aim Body FFMAX",
            fileExtension: "3105"
        )
    ]

    // MARK: Lookup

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

    // MARK: Resource Lookup

    static func resourceURL(
        for definition: LocalPatchDefinition
    ) -> URL? {

        Bundle.main.url(
            forResource: definition.resourceName,
            withExtension: definition.fileExtension,
            subdirectory: "Patches"
        )
    }

    // MARK: App-owned Storage

    static func appPatchDirectory(
        for game: LocalGameVariant
    ) -> URL {

        let baseDirectory =
            FileManager.default.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            )[0]

        let directory =
            baseDirectory
                .appendingPathComponent("Patches", isDirectory: true)
                .appendingPathComponent(game.rawValue, isDirectory: true)

        return directory
    }

    static func appPatchURL(
        for definition: LocalPatchDefinition
    ) -> URL {

        appPatchDirectory(for: definition.game)
            .appendingPathComponent(definition.fileName)
    }

    // MARK: Install Resource Into App Storage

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
