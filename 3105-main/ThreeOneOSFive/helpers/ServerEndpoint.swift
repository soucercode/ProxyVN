import Foundation

/// Địa chỉ máy chủ của shop — **không lưu dạng chữ thường trong app**.
///
/// Vì sao: IPA phát cho khách, ai giải nén cũng `strings` ra được. Nhúng thẳng
/// `IP:cổng` vào `Info.plist`/`ContentView` là lộ IP VPS + cổng license, người ta
/// gọi thẳng API cấp key hoặc quét/DDoS máy chủ. Ở đây lưu dạng byte đã XOR rồi
/// base64, chỉ giải mã trong bộ nhớ lúc chạy — mở file ra chỉ thấy chuỗi vô nghĩa.
///
/// Đổi máy chủ: sửa `hostBlob` + `key` (sinh lại bằng công cụ nội bộ), không cần
/// sửa chỗ nào khác.
enum ServerEndpoint {

    /// Cổng dịch vụ license.
    static let licensePort = 5050

    /// Cổng proxy (cấu hình Wi-Fi / Potatso).
    static let proxyPort = 9999

    /// IP máy chủ (đã giải mã).
    static var host: String {
        decode(hostBlob)
    }

    /// `http://<ip>:5050`
    static var licenseURL: URL {
        // host luôn là IP hợp lệ; nếu vì lý do nào đó giải mã hỏng thì trả về
        // loopback để app báo lỗi kết nối chứ không crash.
        URL(string: "http://\(host):\(licensePort)") ?? URL(string: "http://127.0.0.1:\(licensePort)")!
    }

    /// Cấu hình proxy nạp sẵn cho app VPN.
    static var proxyConfig: String {
        "http://\(host):\(proxyPort)#FFVN%20Proxy"
    }

    // MARK: - Obfuscation

    /// IP đã XOR + base64.
    private static let hostBlob = "awH0vR9bhTZOd3QD9qE="

    /// Khoá XOR.
    private static let key: [UInt8] = [
        0x5A, 0x31, 0xC7, 0x93, 0x2E,
        0x6D, 0xB4, 0x18, 0x7F, 0x41
    ]

    private static func decode(_ blob: String) -> String {
        guard let data = Data(base64Encoded: blob), !key.isEmpty else { return "" }
        var bytes = [UInt8]()
        bytes.reserveCapacity(data.count)
        var index = 0
        for byte in data {
            bytes.append(byte ^ key[index % key.count])
            index += 1
        }
        return String(decoding: bytes, as: UTF8.self)
    }
}
