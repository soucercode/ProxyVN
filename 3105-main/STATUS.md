# ProxyVN — trạng thái bản sửa (cập nhật 2026-12-16, bản 1.3)

## Phiên bản
- App: **ProxyVN SHOP DHP** — `CFBundleShortVersionString 1.3` / build `6`
- Chỉ hỗ trợ **Free Fire VN** — `com.garena.ffvn`
- Bộ patch: **3 file** trong `ThreeOneOSFive/Patches/` (schema v9)
- Bundle id **giữ nguyên `com.apple.mobile.MobileHouseArrest`** — đổi là mất quyền vào container game.

---

## 1.3 — thay đổi so với 1.2

### a) Build GitHub nhanh hơn (nguyên nhân chậm)
| Trước (1.2) | Sau (1.3) |
| --- | --- |
| `xcodebuild archive` (chạy cả bước Archive, tạo dSYM, ký) | `xcodebuild build` — bỏ hẳn bước archive/dSYM |
| Không cache gì | Cache `DerivedData` theo hash source (build lần 2 gần như chỉ link) |
| `COMPILER_INDEX_STORE` bật (index cả project) | Tắt index store + dSYM |
| Bấm build nhiều lần → xếp hàng chạy song song | `concurrency` + `cancel-in-progress` → bản mới huỷ bản cũ |
| Dùng Xcode mặc định của runner | Chọn Xcode mới nhất có trên runner |
| `pip install cryptography` mỗi lần | Chỉ cài khi thiếu |
| `timeout-minutes: 40` | `30` (fail sớm, không treo lãng phí) |

Ghi chú: thời gian chờ **máy ảo macOS khởi động + xếp hàng runner** (~2–5 phút) là phía GitHub,
không phải do code. Build lần đầu vẫn lâu hơn lần sau vì cache chưa có.

### b) iOS — mọi bản từ 16.0 trở lên
- `ExploitSupportPolicy.isCurrentOSSupported = major >= 16` → **không còn chặn theo danh sách build**
  (trước đây iOS 26.7 / 27.5 bị chặn oan ở màn hình đầu).
- `IPHONEOS_DEPLOYMENT_TARGET = 16.0`, `MinimumOSVersion = 16.0`, `TARGETED_DEVICE_FAMILY = 1,2` (iPhone + iPad).
- Màn hình "không hỗ trợ" chỉ còn hiện khi máy **thấp hơn iOS 16**, nội dung đã sửa cho đúng.
- Nhãn xanh `iOS đã xác minh` / cam `Chưa xác minh — vẫn dùng được` chỉ để hiển thị, **không khoá app**.

### c) Patch
- `PatchPackageCodec.supportedSchemaVersions = [1, 3, 9]`, AAD `3105PATCH/v9/payload/<packageID>`.
- Đọc đúng 3 file, đúng tên, đúng đường dẫn đích lấy từ chính gói patch.
- Mỗi lần chỉ bật 1 patch (3 patch cùng ghi 1 file asset) — bật cái khác tự khôi phục cái trước.

---

## Kiểm tra đã chạy trong bản này

| Hạng mục | Kết quả |
| --- | --- |
| magic `3105PATCH\0` cả 3 gói | OK |
| schemaVersion | 9 / 9 / 9 (đã nằm trong danh sách đọc) |
| `keyFingerprint == SHA256(publicContentKey)` | OK cả 3 |
| Giải mã AES-GCM bằng **đúng** AAD v9 + UUID viết HOA như `UUID.uuidString` của Swift | OK cả 3 |
| SHA-256 từng `replacementData` khớp `replacementDigests` | OK cả 3 |
| `bundleID` | `com.garena.ffvn` (khớp game duy nhất còn hỗ trợ) |
| `relativePath` | `Documents/contentcache/Compulsory/ios/gameassetbundles/avatar/assetindexer.dPZCmLmuumo4oaLW5H6oNbHz1EI~3D` — hợp lệ với `PatchPathValidator` (không `..`, không `//`, không ký tự điều khiển) |
| `originalData` trong gói | không có → app backup file gốc từ máy trước khi ghi (đúng thiết kế) |
| 3 file patch có trong Resources của `.xcodeproj` | OK (3 `PBXBuildFile` + group `Patches`) |
| CI nhúng lại + verify trong IPA | OK (có bước kiểm tra số lượng) |
| `python3 tools/verify_patch_packages.py Patches/*.3105` | PASS |

**Chưa kiểm được ở đây**: cài lên iPhone thật (môi trường này không có Xcode/thiết bị iOS).
Bước cuối phụ thuộc máy: mở được container `com.garena.ffvn` hay không (MCM). Nếu không mở được,
app báo `Không mở được com.garena.ffvn — kiểm tra game đã cài`.

---

## Cách chạy
1. Push source lên repo → tab **Actions** → *Build ProxySHOPDHP unsigned IPA* → **Run workflow**.
2. Tải artifact `ProxySHOPDHP-unsigned-IPA`.
3. Ký bằng ESign / Sideloadly / Feather — **giữ nguyên bundle id `com.apple.mobile.MobileHouseArrest`**.
4. Cài → mở app → nhập key → vào mục game → bật 1 patch.
5. **Thoát hẳn Free Fire** (đuổi khỏi đa nhiệm) rồi mở lại.

## Còn lại
- Build IPA phải chạy trên macOS/GitHub Actions (Linux không có Xcode).
- Muốn thay bộ patch: sửa đồng thời `LocalPatchFeature`, `LocalPatchDefinitions.all`,
  và resource trong `ThreeOneOSFive.xcodeproj` (CI kiểm tra đúng 3 file `.3105`).
- Gói `FFVN BODY.3105` bên trong có `project.name = "FFVN NECK"` (người tạo gói đặt nhầm) —
  app hiển thị theo **tên file** nên giao diện vẫn đúng là BODY.
