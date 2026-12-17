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

// MARK: - Patch Feature

/// Tên chức năng trùng khớp 1:1 với file patch được nhúng trong app.
///
/// Từ bản 1.7 file patch **không còn** nằm dạng `FFVN BODY.3105` dễ đọc trong app
/// bundle nữa: chúng được mã hoá XOR và đổi tên thành `p1.dat` … `p5.dat`, nên mở
/// file IPA ra cũng không thấy danh sách patch (chống copy / chống soi).
///
/// Thêm / bớt patch thì sửa đúng 3 nơi: enum này, `LocalPatchDefinitions.all`,
/// và danh sách resource trong `ThreeOneOSFive.xcodeproj`.
enum LocalPatchFeature: String, CaseIterable, Identifiable {
    case body = "FFVN BODY"
    case antena = "FFVN ANTENA — AIM LOCK CỔ"
    case neck = "FFVN NECK"
    case dinhViThuong = "FFVN ĐỊNH VỊ SÚNG"
    case dinhViDo = "FFVN ĐỊNH VỊ SÚNG — ĐỎ"

    var id: String {
        rawValue
    }

    /// Tên hiển thị trên giao diện.
    var displayName: String {
        rawValue
    }

    /// Mô tả ngắn hiển thị ngay dưới tên patch trên giao diện tối.
    var summary: String {
        switch self {
        case .body:
            return "Full đỏ toàn thân"
        case .antena:
            return "Antena + khoá đầu"
        case .neck:
            return "Neck — cổ ít lộ"
        case .dinhViThuong:
            return "Định vị súng — bản thường"
        case .dinhViDo:
            return "Định vị súng — bản đỏ"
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
        case .dinhViThuong, .dinhViDo:
            return "scope"
        }
    }

    /// Ảnh xem trước nội dung patch (asset catalog). `nil` = không có ảnh.
    var previewImageName: String? {
        switch self {
        case .dinhViThuong:
            return "PatchDinhViThuong"
        case .dinhViDo:
            return "PatchDinhViDo"
        case .body, .antena, .neck:
            return nil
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

    /// Tên resource, không bao gồm extension (tên đã mã hoá, ví dụ `p1`)
    let resourceName: String

    /// Extension của patch
    let fileExtension: String

    /// Tên file hoàn chỉnh
    var fileName: String {
        "\(resourceName).\(fileExtension)"
    }

    /// Tên hiển thị = tên chức năng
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

    /// Ảnh xem trước (nếu có)
    var previewImageName: String? {
        feature.previewImageName
    }

    /// Thư mục lưu patch bên trong sandbox của chính app
    var localDirectoryName: String {
        "Patches/\(game.rawValue)"
    }
}

// MARK: - Local Patch Definitions

enum LocalPatchDefinitions {

    /// Extension duy nhất của bộ patch hiện tại (đã mã hoá).
    static let bundledFileExtension = "dat"

    static let all: [LocalPatchDefinition] = [

        LocalPatchDefinition(
            id: "ffvn.body",
            feature: .body,
            game: .freeFireVN,
            resourceName: "p1",
            fileExtension: bundledFileExtension
        ),

        LocalPatchDefinition(
            id: "ffvn.antena",
            feature: .antena,
            game: .freeFireVN,
            resourceName: "p2",
            fileExtension: bundledFileExtension
        ),

        LocalPatchDefinition(
            id: "ffvn.neck",
            feature: .neck,
            game: .freeFireVN,
            resourceName: "p3",
            fileExtension: bundledFileExtension
        ),

        LocalPatchDefinition(
            id: "ffvn.dinhvithuong",
            feature: .dinhViThuong,
            game: .freeFireVN,
            resourceName: "p4",
            fileExtension: bundledFileExtension
        ),

        LocalPatchDefinition(
            id: "ffvn.dinhvido",
            feature: .dinhViDo,
            game: .freeFireVN,
            resourceName: "p5",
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

// MARK: - Obfuscation

/// Giải mã file patch đã bị mã hoá trong app bundle.
///
/// File `.dat` nhúng trong app = nội dung gói `.3105` XOR từng byte với `key`.
/// Nhờ vậy giải nén IPA ra chỉ thấy `p1.dat` … `p5.dat` vô nghĩa, không lộ tên
/// và cũng không dùng lại được nếu copy sang app khác.
enum PatchResourceObfuscator {

    /// Khoá XOR. Đổi số này thì phải mã hoá lại toàn bộ file trong `Patches/`.
    private static let key: UInt8 = 0x5A

    private static let magic = Data("3105PATCH".utf8)

    static func decode(_ data: Data) -> Data {
        // File gốc chưa mã hoá (người dùng tự thêm) thì dùng luôn.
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
