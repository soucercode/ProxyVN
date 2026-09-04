import SwiftUI
import UIKit

/// Patches screen: one bundled .3105 file = one independent feature.
/// The list is generated directly from LocalPatchDefinitions, so adding a
/// new bundled patch only requires adding its definition/resource.
struct GamePatchesView: View {
    let game: RemoteGameSummary
    @ObservedObject var store: PatchProjectStore

    @State private var busyPatchID: String?
    @State private var enabled: [String: Bool] = [:]
    @State private var showUnsupported = false
    @State private var toast: ToastMessage?
    @State private var activeReceipts: [String: PatchTransactionReceipt] = [:]
    @State private var pendingDefinition: LocalPatchDefinition?
    @State private var pendingValue = false
    @State private var showConfirmAlert = false

    private var localGame: LocalGameVariant? {
        LocalGameVariant(rawValue: game.bundleID)
    }

    private var patchesForGame: [LocalPatchDefinition] {
        guard let localGame else { return [] }
        return LocalPatchDefinitions.all.filter { $0.game == localGame }
    }

    var body: some View {
        ZStack {
            TechBackground()
            ScrollView {
                VStack(spacing: 18) {
                    header
                    menuCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
        }
        .navigationTitle(localGame?.displayName ?? game.name)
        .navigationBarTitleDisplayMode(.inline)
        .toast($toast)
        .task { refreshAvailability() }
        .alert("Chưa sẵn sàng", isPresented: $showUnsupported) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("File patch này chưa được đóng vào app hoặc không tìm thấy trong Patches/.")
        }
        .alert("Xác nhận áp dụng patch", isPresented: $showConfirmAlert) {
            Button("Hủy", role: .cancel) { pendingDefinition = nil }
            Button("Áp dụng") {
                if let definition = pendingDefinition {
                    setPatch(definition, pendingValue)
                }
                pendingDefinition = nil
            }
        } message: {
            if let definition = pendingDefinition {
                Text("Bạn có chắc muốn \(pendingValue ? "bật" : "tắt") \(definition.resourceName).3105?\nMỗi file được xử lý độc lập.")
            } else {
                Text("")
            }
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            gameIconView
                .frame(width: 104, height: 104)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

            Text(localGame?.displayName ?? game.name)
                .font(.system(size: 38, weight: .bold))
                .foregroundStyle(.white)

            Text(game.bundleID)
                .font(.system(.body, design: .monospaced))
                .foregroundStyle(.secondary)

            Button { openGame() } label: {
                Label("MỞ GAME", systemImage: "play.fill")
                    .font(.title3.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 62)
                    .background(
                        LinearGradient(
                            colors: [.purple, .blue],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        in: RoundedRectangle(cornerRadius: 24)
                    )
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    @ViewBuilder
    private var gameIconView: some View {
        if let localGame {
            Image(localGame.iconAssetName)
                .resizable()
                .scaledToFit()
                .padding(2)
                .background(Color.black.opacity(0.20), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        } else if let url = game.iconURL {
            CachedAsyncImage(url: url) {
                Image(systemName: "gamecontroller.fill")
                    .resizable()
                    .scaledToFit()
                    .padding(24)
                    .foregroundStyle(.white)
            }
        } else {
            Image(systemName: "gamecontroller.fill")
                .resizable()
                .scaledToFit()
                .padding(24)
                .foregroundStyle(.white)
        }
    }

    private var menuCard: some View {
        VStack(spacing: 10) {
            HStack {
                Label("Patches", systemImage: "shippingbox.fill")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(AppTheme.techGlow)
                Spacer()
                Text("\(patchesForGame.count) FILE")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 6)

            if patchesForGame.isEmpty {
                Text("Không có file .3105 cho game này")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            } else {
                ForEach(patchesForGame) { definition in
                    patchRow(definition)
                }
            }
        }
        .padding(10)
        .techCard()
    }

    private func patchRow(_ definition: LocalPatchDefinition) -> some View {
        let available = PatchAssetLoader.exists(for: definition)
        let isBusy = busyPatchID == definition.id
        let isEnabled = enabled[definition.id] ?? false

        return HStack(spacing: 14) {
            Image(systemName: iconName(for: definition))
                .font(.title3)
                .frame(width: 42, height: 42)
                .background(
                    iconColor(for: definition).opacity(0.18),
                    in: RoundedRectangle(cornerRadius: 12)
                )

            VStack(alignment: .leading, spacing: 4) {
                Text(definition.resourceName)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                HStack(spacing: 6) {
                    Circle()
                        .fill(available ? Color.green : Color.orange)
                        .frame(width: 7, height: 7)
                    Text(available ? "Đã nhúng • .3105" : "Thiếu file .3105")
                        .font(.caption)
                        .foregroundStyle(available ? Color.secondary : Color.orange)
                }
            }

            Spacer()

            if isBusy {
                ProgressView()
            } else {
                Toggle("", isOn: Binding(
                    get: { isEnabled },
                    set: { value in
                        guard available else {
                            showUnsupported = true
                            return
                        }
                        pendingDefinition = definition
                        pendingValue = value
                        showConfirmAlert = true
                    }
                ))
                .labelsHidden()
                .tint(AppTheme.techGlow)
                .disabled(!available)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .background(Color.white.opacity(0.025), in: RoundedRectangle(cornerRadius: 16))
    }

    private func refreshAvailability() {
        for definition in patchesForGame where !PatchAssetLoader.exists(for: definition) {
            enabled[definition.id] = false
        }
    }

    private func setPatch(_ definition: LocalPatchDefinition, _ value: Bool) {
        guard PatchAssetLoader.exists(for: definition) else {
            enabled[definition.id] = false
            showUnsupported = true
            return
        }

        busyPatchID = definition.id

        Task { @MainActor in
            defer { busyPatchID = nil }

            do {
                if value {
                    var error: NSString?
                    guard MCMActivateContainerPath(2, game.bundleID, false, &error) != nil else {
                        let detail = error.map { String($0) } ?? "unknown"
                        throw PatchPackageError.targetAppUnavailable("\(game.bundleID) (MCM: \(detail))")
                    }

                    guard let patchURL = PatchAssetLoader.url(for: definition) else {
                        throw PatchPackageError.invalidProject
                    }

                    let patchData = try Data(contentsOf: patchURL)
                    let summary = try PatchPackageCodec.inspect(patchData)
                    guard !summary.isPasswordProtected else {
                        throw PatchPackageError.invalidPasswordOrCorruptedPackage
                    }

                    let decoded = try PatchPackageCodec.decode(patchData, password: nil)
                    let receipt = try PatchTransaction.apply(
                        project: decoded.project,
                        backupRoot: try PatchProjectLibrary.backupRootURL(),
                        containerResolver: { bundleID in
                            var innerError: NSString?
                            guard let path = MCMActivateContainerPath(2, bundleID, false, &innerError) else {
                                let detail = innerError.map { String($0) } ?? "unknown"
                                throw PatchPackageError.targetAppUnavailable("\(bundleID) (MCM: \(detail))")
                            }
                            return URL(fileURLWithPath: path, isDirectory: true)
                        }
                    )

                    activeReceipts[definition.id] = receipt
                    enabled[definition.id] = true
                    toast = ToastMessage(text: "\(definition.resourceName) • Đã áp dụng")
                } else {
                    guard let receipt = activeReceipts[definition.id] else {
                        throw PatchPackageError.restoreFailed
                    }

                    try PatchTransaction.restore(
                        receipt: receipt,
                        containerResolver: { bundleID in
                            var innerError: NSString?
                            guard let path = MCMActivateContainerPath(2, bundleID, false, &innerError) else {
                                let detail = innerError.map { String($0) } ?? "unknown"
                                throw PatchPackageError.targetAppUnavailable("\(bundleID) (MCM: \(detail))")
                            }
                            return URL(fileURLWithPath: path, isDirectory: true)
                        }
                    )

                    activeReceipts[definition.id] = nil
                    enabled[definition.id] = false
                    toast = ToastMessage(text: "\(definition.resourceName) • Đã khôi phục")
                }
            } catch {
                enabled[definition.id] = false
                let message: String
                if let patchError = error as? PatchPackageError {
                    switch patchError {
                    case .targetAppUnavailable:
                        message = "Không tìm thấy game \(game.bundleID)"
                    case .invalidPasswordOrCorruptedPackage:
                        message = "File \(definition.resourceName).3105 bị hỏng hoặc cần mật khẩu"
                    case .restoreFailed:
                        message = "Không có bản sao để khôi phục \(definition.resourceName)"
                    default:
                        message = "Lỗi: \(patchError.localizationKey)"
                    }
                } else {
                    message = "Không thể xử lý \(definition.resourceName).3105"
                }
                toast = ToastMessage(text: message)
            }
        }
    }

    private func iconName(for definition: LocalPatchDefinition) -> String {
        switch definition.feature {
        case .aimBody, .aimNeckV1, .aimNeckV2, .magicV4, .aimDrag:
            return "bolt.fill"
        case .location:
            return "location.fill"
        }
    }

    private func iconColor(for definition: LocalPatchDefinition) -> Color {
        switch definition.feature {
        case .aimBody: return .orange
        case .aimNeckV1: return .pink
        case .aimNeckV2: return .cyan
        case .magicV4: return .green
        case .aimDrag: return .purple
        case .location: return .gray
        }
    }

    private func openGame() {
        guard let url = URL(string: "\(game.bundleID)://") else { return }
        UIApplication.shared.open(url)
    }
}
