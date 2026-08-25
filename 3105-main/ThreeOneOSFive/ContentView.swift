import SwiftUI
import UIKit

struct ContentView: View {
    var body: some View {
        ProxyShopHomeView()
    }
}

// MARK: - Demo app state

@MainActor
final class ProxyDemoState: ObservableObject {
    @Published var activatedKey: String? = UserDefaults.standard.string(forKey: "proxy.demo.activatedKey")
    @Published var toast: String?

    var hwid: String {
        if let vendor = UIDevice.current.identifierForVendor?.uuidString {
            return vendor.uppercased()
        }
        let key = "proxy.demo.hwid"
        if let saved = UserDefaults.standard.string(forKey: key) { return saved }
        let created = UUID().uuidString.uppercased()
        UserDefaults.standard.set(created, forKey: key)
        return created
    }

    var isActivated: Bool { activatedKey != nil }

    func activate(_ key: String) {
        let cleaned = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count >= 6 else {
            toast = "Key không hợp lệ"
            return
        }
        activatedKey = cleaned
        UserDefaults.standard.set(cleaned, forKey: "proxy.demo.activatedKey")
        toast = "Kích hoạt thành công trên thiết bị này"
    }

    func copyHWID() {
        UIPasteboard.general.string = hwid
        toast = "Đã sao chép HWID"
    }

    func clearCacheDemo() {
        toast = "Đã xóa bộ nhớ đệm demo"
    }
}

// MARK: - Home

struct ProxyShopHomeView: View {
    @StateObject private var state = ProxyDemoState()
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ZStack {
                ProxyBackground()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        deviceSupportCard
                        gameCards

                        if state.isActivated {
                            HStack(spacing: 9) {
                                Image(systemName: "checkmark.seal.fill")
                                Text("License đã kích hoạt trên thiết bị này")
                            }
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.green)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 18)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        GearButton()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Cài Đặt")
                }
            }
            .sheet(isPresented: $showSettings) {
                ProxySettingsView(state: state)
            }
            .tint(.cyan)
            .preferredColorScheme(.dark)
            .overlay(alignment: .top) {
                if let toast = state.toast {
                    ToastPill(text: toast)
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .task {
                            try? await Task.sleep(for: .seconds(1.7))
                            withAnimation { state.toast = nil }
                        }
                }
            }
        }
        .environmentObject(state)
    }

    private var deviceSupportCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            InfoLine(icon: "apple.logo", color: .purple, title: "iOS", value: AppInfo.osVersion)
            InfoLine(icon: "iphone", color: .cyan, title: "Device", value: AppInfo.hardwareDisplayName)
            HStack(spacing: 10) {
                Circle()
                    .fill(isSupported ? Color.green : Color.red)
                    .frame(width: 12, height: 12)
                    .shadow(color: (isSupported ? Color.green : Color.red).opacity(0.7), radius: 8)
                Text(isSupported ? "Có Hỗ Trợ" : "Không Hỗ Trợ")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(isSupported ? .green : .red)
            }
        }
        .padding(20)
        .proxyCard()
    }

    private var gameCards: some View {
        HStack(spacing: 14) {
            GameLauncherCard(
                title: "Free Fire Max",
                imageName: "FreeFireMax",
                accent: Color(red: 0.05, green: 0.52, blue: 1.0)
            )
            GameLauncherCard(
                title: "Free Fire",
                imageName: "FreeFire",
                accent: Color(red: 1.0, green: 0.48, blue: 0.08)
            )
        }
    }

    private var isSupported: Bool {
        let major = AppInfo.versionTuple.major
        return major >= 16 && major <= 26
    }
}

struct GameLauncherCard: View {
    let title: String
    let imageName: String
    let accent: Color
    @State private var showGame = false

    var body: some View {
        Button { showGame = true } label: {
            VStack(spacing: 0) {
                ZStack {
                    accent
                    Image(imageName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 104, height: 104)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .shadow(color: .black.opacity(0.45), radius: 12, y: 6)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 180)

                Text(title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 22)
            }
            .background(Color.white.opacity(0.045))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(accent.opacity(0.72), lineWidth: 1.4)
            )
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showGame) {
            GameDemoView(title: title, imageName: imageName)
        }
    }
}

// MARK: - Settings

struct ProxySettingsView: View {
    @ObservedObject var state: ProxyDemoState
    @Environment(\.dismiss) private var dismiss
    @State private var showLicense = false
    @State private var showPolicy = false
    @State private var showInfo = false

    var body: some View {
        NavigationStack {
            ZStack {
                ProxyBackground()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        HStack(spacing: 14) {
                            Image(systemName: "gearshape.fill")
                                .font(.system(size: 31))
                                .foregroundStyle(.cyan)
                                .frame(width: 54, height: 54)
                                .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 16))

                            VStack(alignment: .leading, spacing: 3) {
                                Text("Cài Đặt")
                                    .font(.largeTitle.weight(.bold))
                                Text("Proxy SHOP DHP V1.0")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 6)
                        .padding(.bottom, 6)

                        SettingsRow(icon: "globe", color: .cyan, title: "Ngôn Ngữ", subtitle: "Tiếng Việt") {}
                        SettingsRow(icon: "arrow.triangle.2.circlepath", color: .blue, title: "Kiểm Tra Cập Nhật", subtitle: "So sánh với server") {
                            state.toast = "Bạn đang dùng bản demo mới nhất"
                        }
                        SettingsRow(icon: "trash.fill", color: .orange, title: "Xóa Bộ Nhớ Đệm", subtitle: "File tạm + ảnh đã tải") {
                            state.clearCacheDemo()
                        }
                        SettingsRow(icon: "square.and.arrow.up", color: .green, title: "Chia Sẻ Ứng Dụng", subtitle: "Gửi link tải cho bạn bè") {
                            state.toast = "Link demo đã sẵn sàng để chia sẻ"
                        }
                        SettingsRow(icon: "info.circle.fill", color: .purple, title: "Thông Tin Ứng Dụng", subtitle: "Phiên bản · Thiết bị · ID") {
                            showInfo = true
                        }
                        SettingsRow(icon: "key.fill", color: .cyan, title: "License Key", subtitle: state.isActivated ? "Đã kích hoạt" : "Dán key để kích hoạt") {
                            showLicense = true
                        }
                        SettingsRow(icon: "shield.fill", color: .green, title: "Chính Sách & Điều Khoản", subtitle: "Xem quy định sử dụng") {
                            showPolicy = true
                        }
                    }
                    .padding(16)
                    .padding(.top, 8)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: {
                        CircleIcon(systemName: "chevron.left")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showLicense = true } label: { GearButton() }
                }
            }
            .sheet(isPresented: $showLicense) { LicenseKeyView(state: state) }
            .sheet(isPresented: $showPolicy) { PolicyView() }
            .sheet(isPresented: $showInfo) { AppInfoView(state: state) }
            .preferredColorScheme(.dark)
        }
    }
}

struct SettingsRow: View {
    let icon: String
    let color: Color
    let title: String
    let subtitle: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 54, height: 54)
                    .background(color.gradient, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                    .shadow(color: color.opacity(0.35), radius: 10)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
        }
        .buttonStyle(.plain)
        .proxyCard()
    }
}

// MARK: - Game demo screen

struct GameDemoView: View {
    let title: String
    let imageName: String
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTab = 0
    @State private var switches = Array(repeating: false, count: 4)
    @State private var showGuide = false

    private let features = ["Proxy Aim Body", "Proxy Aim Neck V2", "Proxy Aim Neck V1", "Proxy Aim Drag"]

    var body: some View {
        NavigationStack {
            ZStack {
                ProxyBackground()
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        Image(imageName)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 118, height: 118)
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .shadow(color: .cyan.opacity(0.22), radius: 18)

                        Text(title)
                            .font(.largeTitle.weight(.bold))
                        Text(title == "Free Fire Max" ? "com.dts.freefiremax" : "com.dts.freefireth")
                            .font(.subheadline.monospaced())
                            .foregroundStyle(.secondary)

                        HStack(spacing: 0) {
                            GameTab(title: "Proxy", icon: "bolt.fill", active: selectedTab == 0) { selectedTab = 0 }
                            GameTab(title: "Định Vị", icon: "location.fill", active: selectedTab == 1) { selectedTab = 1 }
                            GameTab(title: "Mod NV", icon: "person.2.fill", active: selectedTab == 2) { selectedTab = 2 }
                        }
                        .proxyCard()

                        if selectedTab == 0 {
                            featureList
                        } else if selectedTab == 1 {
                            DemoMessageCard(title: "Định Vị", text: "Khu vực demo. Bạn có thể thay prompt/chức năng thật ở bước tiếp theo.", icon: "location.fill")
                        } else {
                            DemoMessageCard(title: "Mod NV", text: "Khu vực demo. Chưa bật chức năng can thiệp game.", icon: "person.2.fill")
                        }
                    }
                    .padding(16)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { CircleIcon(systemName: "chevron.left") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { } label: { GearButton() }
                }
            }
            .sheet(isPresented: $showGuide) {
                DemoMessageCard(title: "Hướng Dẫn Sử Dụng", text: "Đây là giao diện demo. Các thao tác thật có thể được nối vào backend hoặc module riêng sau khi bạn gửi prompt.", icon: "info.circle.fill")
                    .presentationDetents([.medium])
            }
            .preferredColorScheme(.dark)
        }
    }

    private var featureList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("CHỨC NĂNG PROXY")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            ForEach(features.indices, id: \.self) { index in
                HStack(spacing: 12) {
                    Image(systemName: ["scope", "scope", "scope", "sparkles"][index])
                        .foregroundStyle(AppTheme.rowColor(index + 2))
                        .frame(width: 38, height: 38)
                        .background(AppTheme.rowColor(index + 2).opacity(0.16), in: RoundedRectangle(cornerRadius: 11))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(features[index])
                            .font(.headline)
                        Text(["Giúp aim vào thân dễ hơn", "Tăng độ nhạy headshot", "Ổn định, không giật tâm", "Kéo tâm siêu mượt"][index])
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $switches[index])
                        .labelsHidden()
                        .tint(.cyan)
                }
                .padding(12)
                .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 14))
            }

            Button { showGuide = true } label: {
                HStack {
                    Image(systemName: "info.circle.fill")
                    VStack(alignment: .leading) {
                        Text("Hướng Dẫn Sử Dụng").font(.headline)
                        Text("Xem hướng dẫn chi tiết").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                }
                .padding(14)
            }
            .buttonStyle(.plain)
            .proxyCard()
        }
        .padding(14)
        .proxyCard()
    }
}

struct GameTab: View {
    let title: String
    let icon: String
    let active: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                Text(title).font(.footnote.weight(.semibold))
            }
            .foregroundStyle(active ? .cyan : .secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(active ? Color.cyan.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - License

struct LicenseKeyView: View {
    @ObservedObject var state: ProxyDemoState
    @Environment(\.dismiss) private var dismiss
    @State private var key = ""
    @State private var showPolicy = false

    var body: some View {
        NavigationStack {
            ZStack {
                ProxyBackground()
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        deviceSupportCard

                        VStack(alignment: .leading, spacing: 14) {
                            Text("License Key")
                                .font(.title2.weight(.bold))
                            Text("Dán key để kích hoạt.")
                                .foregroundStyle(.secondary)

                            Text("Thiết bị này:")
                                .font(.headline)
                                .padding(.top, 10)

                            HStack {
                                Text(state.hwid)
                                    .font(.footnote.monospaced())
                                    .foregroundStyle(.secondary)
                                    .textSelection(.enabled)
                                Spacer()
                                Button { state.copyHWID() } label: {
                                    Image(systemName: "doc.on.doc")
                                }
                            }
                            .padding(16)
                            .proxyCard()

                            HStack {
                                TextField("Nhập / dán key...", text: $key)
                                    .textInputAutocapitalization(.characters)
                                    .autocorrectionDisabled()
                                Button { key = UIPasteboard.general.string ?? "" } label: {
                                    Image(systemName: "doc.on.clipboard")
                                }
                            }
                            .padding(16)
                            .proxyCard()

                            Button {
                                state.activate(key)
                            } label: {
                                Text(state.isActivated ? "Đã Kích Hoạt" : "Kích hoạt")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                                    .background(LinearGradient(colors: [.purple, .cyan], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 18))
                            }
                            .buttonStyle(.plain)

                            Button { state.copyHWID() } label: {
                                Text("Sao chép UDID / HWID")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 15)
                                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
                            }
                            .buttonStyle(.plain)

                            Button { showPolicy = true } label: {
                                HStack {
                                    Image(systemName: "checkmark.shield.fill")
                                        .foregroundStyle(.cyan)
                                    VStack(alignment: .leading) {
                                        Text("Chính sách sử dụng")
                                            .font(.headline)
                                        Text("Vui lòng đọc kỹ trước khi sử dụng dịch vụ")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .foregroundStyle(.secondary)
                                }
                                .padding(15)
                            }
                            .buttonStyle(.plain)
                            .proxyCard()
                        }
                        .padding(16)
                        .proxyCard()
                    }
                    .padding(16)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { CircleIcon(systemName: "chevron.left") }
                }
            }
            .sheet(isPresented: $showPolicy) { PolicyView() }
            .preferredColorScheme(.dark)
        }
    }

    private var deviceSupportCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            InfoLine(icon: "apple.logo", color: .purple, title: "iOS", value: AppInfo.osVersion)
            InfoLine(icon: "iphone", color: .cyan, title: "Device", value: AppInfo.hardwareDisplayName)
            HStack(spacing: 10) {
                Circle().fill(.green).frame(width: 12, height: 12)
                Text("Có Hỗ Trợ").font(.title3.weight(.bold)).foregroundStyle(.green)
            }
        }
        .padding(18)
        .proxyCard()
    }
}

// MARK: - Policy

struct PolicyView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ZStack {
                ProxyBackground()
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        Image(systemName: "shield.fill")
                            .font(.system(size: 42))
                            .foregroundStyle(.cyan)
                            .padding(.top, 8)
                        Text("CHÍNH SÁCH & ĐIỀU KHOẢN\nSỬ DỤNG")
                            .font(.title2.weight(.bold))
                            .multilineTextAlignment(.center)
                        Text("Vui lòng đọc kỹ trước khi sử dụng dịch vụ")
                            .foregroundStyle(.secondary)

                        VStack(alignment: .leading, spacing: 14) {
                            PolicySection(icon: "key.fill", color: .cyan, title: "Quy Định License Key & HWID", text: "Mỗi License Key được gắn với một HWID của ứng dụng. Key demo chỉ dùng để kiểm thử giao diện. Hệ thống server thật có thể được nối ở bước sau.")
                            PolicySection(icon: "exclamationmark.shield.fill", color: .orange, title: "Tuyên Bố Miễn Trừ Trách Nhiệm", text: "Người dùng tự chịu trách nhiệm khi sử dụng ứng dụng và phải tuân thủ điều khoản của dịch vụ liên quan.")
                            PolicySection(icon: "lock.fill", color: .green, title: "Hướng Dẫn An Toàn & Bảo Mật", text: "Không chia sẻ License Key hoặc thông tin thiết bị cho người khác. Không đưa secret/server key trực tiếp vào mã nguồn public.")
                        }
                        .padding(16)
                        .proxyCard()

                        Button { dismiss() } label: {
                            Text("✓ Tôi Đã Hiểu và Đồng Ý")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 17)
                                .background(LinearGradient(colors: [.purple, .cyan], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 20))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(18)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { CircleIcon(systemName: "chevron.left") }
                }
            }
            .preferredColorScheme(.dark)
        }
    }
}

struct PolicySection: View {
    let icon: String
    let color: Color
    let title: String
    let text: String
    var bodyView: some View { Text(text).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: icon).foregroundStyle(color).frame(width: 40, height: 40).background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                Text(title).font(.headline)
            }
            bodyView
        }
        .padding(.bottom, 8)
    }
}

// MARK: - App info

struct AppInfoView: View {
    @ObservedObject var state: ProxyDemoState
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ZStack {
                ProxyBackground()
                VStack(spacing: 14) {
                    InfoLine(icon: "app.fill", color: .purple, title: "Ứng dụng", value: "Proxy SHOP DHP")
                    InfoLine(icon: "number", color: .cyan, title: "Phiên bản", value: "1.0")
                    InfoLine(icon: "iphone", color: .cyan, title: "Thiết bị", value: AppInfo.hardwareDisplayName)
                    InfoLine(icon: "apple.logo", color: .purple, title: "iOS", value: AppInfo.osVersion)
                    InfoLine(icon: "person.crop.circle", color: .green, title: "HWID", value: state.hwid)
                    Spacer()
                }
                .padding(18)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { CircleIcon(systemName: "chevron.left") }
                }
            }
            .preferredColorScheme(.dark)
        }
    }
}

// MARK: - Reusable UI

struct ProxyBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.035, green: 0.025, blue: 0.11), Color.black], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Color.purple.opacity(0.20), .clear], center: .center, startRadius: 0, endRadius: 460)
            GridOverlay().stroke(Color.white.opacity(0.035), lineWidth: 1)
        }
        .ignoresSafeArea()
    }
}

struct GridOverlay: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let spacing: CGFloat = 28
        stride(from: 0, through: rect.width, by: spacing).forEach { x in
            p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: rect.height))
        }
        stride(from: 0, through: rect.height, by: spacing).forEach { y in
            p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: rect.width, y: y))
        }
        return p
    }
}

struct InfoLine: View {
    let icon: String
    let color: Color
    let title: String
    let value: String
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(color).frame(width: 24)
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75)
        }
    }
}

struct GearButton: View {
    var body: some View {
        Image(systemName: "gearshape.fill")
            .font(.system(size: 22, weight: .semibold))
            .foregroundStyle(.cyan)
            .frame(width: 52, height: 52)
            .background(Color.white.opacity(0.07), in: Circle())
            .overlay(Circle().stroke(Color.white.opacity(0.18), lineWidth: 1))
            .shadow(color: .cyan.opacity(0.15), radius: 12)
    }
}

struct CircleIcon: View {
    let systemName: String
    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 46, height: 46)
            .background(Color.white.opacity(0.06), in: Circle())
            .overlay(Circle().stroke(Color.white.opacity(0.18), lineWidth: 1))
    }
}

struct DemoMessageCard: View {
    let title: String
    let text: String
    let icon: String
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 30)).foregroundStyle(.cyan)
            Text(title).font(.title3.weight(.bold))
            Text(text).multilineTextAlignment(.center).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(28)
        .proxyCard()
    }
}

struct ToastPill: View {
    let text: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            Text(text).font(.footnote.weight(.semibold))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.12)))
    }
}

private struct ProxyCardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.13), lineWidth: 1))
            .shadow(color: .purple.opacity(0.08), radius: 18)
    }
}

extension View {
    func proxyCard() -> some View { modifier(ProxyCardModifier()) }
}
