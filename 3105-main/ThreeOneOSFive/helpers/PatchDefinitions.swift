import Foundation

// MARK: - Game Variant

/// Chỉ còn Free Fire VN (com.garena.ffvn).
/// Free Fire Max (com.dts.freefiremax) và Free Fire TH (com.dts.freefireth) đã được bỏ.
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

// MARK: - Patch Feature

/// Tên chức năng trùng khớp 1:1 với tên file patch được nhúng trong app.
///
/// Thư mục `Patches/` có đúng 3 file, mỗi file là 1 chức năng:
/// - `FFVN BODY.3105`
/// - `FFVN ANTENA.3105`
/// - `FFVN NECK.3105`
///
/// Thêm / bớt file patch thì phải sửa đúng 3 nơi: enum này, `LocalPatchDefinitions.all`
/// và danh sách resource trong `ThreeOneOSFive.xcodeproj` (CI cũng nhúng lại theo tên file).
enum LocalPatchFeature: String, CaseIterable, Identifiable {
    case body = "FFVN BODY"
    case antena = "FFVN ANTENA"
    case neck = "FFVN NECK"

    var id: String {
        rawValue
    }

    var displayName: String {
        rawValue
    }

    /// Mô tả ngắn hiển thị ngay dưới tên patch trên giao diện tối.
    var summary: String {
        switch self {
        case .body:
            return "Full đỏ toàn thân"
        case .antena:
            return "Magic Antena"
        case .neck:
            return "Neck — cổ ít lộ"
        }
    }

    /// SF Symbol của từng chức năng (iOS 16+).
    var iconName: String {
        switch self {
        case .body:
            return "figure.stand"
        case .antena:
            return "antenna.radiowaves.left.and.right"
        case .neck:
            return "person.crop.square"
        }
    }

    /// File patch tương ứng có đang được đặt mật khẩu hay không.
    /// Giá trị này chỉ là gợi ý trên giao diện; trạng thái thật vẫn đọc từ chính file patch.
    var isUsuallyLocked: Bool {
        false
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

    /// Tên hiển thị = đúng tên file patch
    var displayName: String {
        feature.displayName
    }

    /// Mô tả ngắn của chức năng
    var summary: String {
        feature.summary
    }

    /// Tên icon SF Symbol
    var iconName: String {
        feature.iconName
    }

    /// Thư mục lưu patch bên trong sandbox của chính app
    var localDirectoryName: String {
        "Patches/\(game.rawValue)"
    }
}

// MARK: - Local Patch Definitions

enum LocalPatchDefinitions {

    /// Extension duy nhất của bộ patch hiện tại.
    static let bundledFileExtension = "3105"

    static let all: [LocalPatchDefinition] = [

        LocalPatchDefinition(
            id: "ffvn.body",
            feature: .body,
            game: .freeFireVN,
            resourceName: "FFVN BODY",
            fileExtension: bundledFileExtension
        ),

        LocalPatchDefinition(
            id: "ffvn.antena",
            feature: .antena,
            game: .freeFireVN,
            resourceName: "FFVN ANTENA",
            fileExtension: bundledFileExtension
        ),

        LocalPatchDefinition(
            id: "ffvn.neck",
            feature: .neck,
            game: .freeFireVN,
            resourceName: "FFVN NECK",
            fileExtension: bundledFileExtension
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

        PatchAssetLoader.url(for: definition)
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
