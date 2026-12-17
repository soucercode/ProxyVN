import Foundation

/// Cầu nối cho các màn hình project patch.
///
/// Trước đây service này ghi vào `Application Support/.../DemoGameData` (chỉ là bản giả
/// trong sandbox của app). Nay **mọi lệnh đều đi vào container thật của game** qua
/// `LocalPatchEngine` và đều được xác minh lại SHA-256 sau khi ghi.
enum DevicePatchService {

    static func applyWithReport(project: PatchProject) throws -> LocalPatchEngine.PatchApplyReport {
        try LocalPatchEngine.applyProject(project)
    }

    static func apply(project: PatchProject) throws -> PatchTransactionReceipt {
        _ = try LocalPatchEngine.applyProject(project)
        guard let receipt = LocalPatchEngine.projectReceipt(projectID: project.id) else {
            throw PatchPackageError.applyFailed
        }
        return receipt
    }

    static func restore(receipt: PatchTransactionReceipt) throws {
        try LocalPatchEngine.restoreProject(projectID: receipt.projectID)
    }

    static func latestReceipt(projectID: UUID) -> PatchTransactionReceipt? {
        LocalPatchEngine.projectReceipt(projectID: projectID)
    }

    static func setRuleState(_ isOn: Bool, rule: PatchRule) throws {
        try LocalPatchEngine.setRuleState(isOn, rule: rule)
    }

    static func currentRuleState(for rule: PatchRule) -> Bool? {
        LocalPatchEngine.ruleState(for: rule)
    }
}
