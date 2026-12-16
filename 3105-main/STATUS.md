# ProxyVN — trạng thái bản sửa (2026-12-16)

## Phiên bản
- Bản nguồn: `ProxyVN-main.zip` (người dùng tải lên 2026-12-16)
- App: **ProxyVN SHOP DHP** — `CFBundleShortVersionString 1.2` / build `5`
- Chỉ hỗ trợ **Free Fire VN** — `com.garena.ffvn`
- Bộ patch hiện tại: **3 file** trong `ThreeOneOSFive/Patches/`

## Thay đổi trong bản này

### 1. Nạp được 3 file patch mới (nguyên nhân gốc)
- 3 file `FFVN BODY.3105`, `FFVN ANTENA.3105`, `FFVN NECK.3105` được tạo bằng
  **envelope schema v9**, trong khi code cũ chỉ khai báo đọc `[1, 3]`.
- `PatchPackageCodec.supportedSchemaVersions` nay là `[1, 3, 9]`.
  AAD tương ứng `3105PATCH/v9/payload/<packageID>`, `AADVersion = 9`.
- Trước khi sửa: mở màn hình Patch báo "Thiếu file" / "File lỗi" dù file có trong app.
  Sau khi sửa: cả 3 patch hiện đúng tên, đúng dung lượng, kèm đường dẫn đích.

### 2. Tên chức năng = tên file patch
`LocalPatchFeature` rút còn đúng 3 mục, trùng khít tên file:

| Chức năng | File | Đích ghi trong container game |
| --- | --- | --- |
| `FFVN BODY` | `FFVN BODY.3105` | `Documents/contentcache/Compulsory/ios/gameassetbundles/avatar/assetindexer.dPZCmLmuumo4oaLW5H6oNbHz1EI~3D` |
| `FFVN ANTENA` | `FFVN ANTENA.3105` | (cùng đường dẫn trên) |
| `FFVN NECK` | `FFVN NECK.3105` | (cùng đường dẫn trên) |

- Đường dẫn **không hard-code**: `LocalPatchEngine` đọc `relativePath` từ chính gói patch,
  tự tạo thư mục cha nếu game chưa có, rồi ghi vào container `com.garena.ffvn`.
- Cả 3 patch cùng ghi 1 file asset ⇒ **mỗi lần chỉ bật 1 patch**; bật patch khác sẽ tự
  khôi phục patch đang bật trước đó (backup + rollback qua `PatchTransaction`).

### 3. Giao diện tối, nạp patch mượt
- `GamePatchesView` viết lại: card tối, icon riêng từng chức năng, pill trạng thái
  (`ĐÃ BẬT` / `CHƯA BẬT` / `CẦN MẬT KHẨU` / `THIẾU FILE`), dung lượng, đường dẫn đích.
- Đọc/giải mã patch chạy ở **background task** (`Task.detached`), không chặn main thread.
- Kết quả giải mã được **cache** theo `definition.id` ⇒ mở lại màn hình hiện ngay.
- Có nút ↻ làm mới (xoá cache `PatchAssetLoader` + `LocalPatchEngine`), kéo để refresh.
- Trong lúc đang ghi patch: khoá toàn bộ công tắc khác + hiện vòng xoay tại dòng đang xử lý.

### 4. IPA dùng được trên mọi iOS 16+
- `ExploitSupportPolicy` không còn chặn cứng theo danh sách build:
  `isCurrentOSSupported = major >= 16` (mọi bản iOS từ 16.0 trở lên).
- Danh sách đã kiểm chứng vẫn hiển thị dưới dạng nhãn: xanh `iOS đã xác minh`
  / cam `Chưa xác minh — vẫn dùng được` (không khoá app).
- `TARGETED_DEVICE_FAMILY = "1,2"` (iPhone + iPad) + `UISupportedInterfaceOrientations~ipad`.
- `IPHONEOS_DEPLOYMENT_TARGET = 16.0` (giữ nguyên — `NavigationStack` yêu cầu iOS 16).

### 5. CI GitHub Actions
- `workflows/build-ipa.yml` (và bản copy `.github/workflows/build-ipa.yml`):
  - Kiểm tra **đúng 3 file `.3105`**, magic `3105PATCH\0`, `plutil -lint` phần bplist,
    `schemaVersion ∈ {1,3,9}` — fail sớm trước khi build.
  - `xcodebuild archive` `ARCHS=arm64 ONLY_ACTIVE_ARCH=NO`, không ký.
  - Nhúng lại 3 file patch vào `Payload/*.app/Patches/` (dự phòng) và verify lại trong IPA.
  - Upload `ProxySHOPDHP-unsigned-IPA` (giữ 14 ngày).

## Còn lại
- Build IPA **không chạy được trên Linux** (cần Xcode/macOS). Dùng GitHub Actions hoặc Xcode.
- Muốn đổi bộ patch: sửa đồng thời 3 nơi — `LocalPatchFeature`, `LocalPatchDefinitions.all`,
  và danh sách resource trong `ThreeOneOSFive.xcodeproj` (CI kiểm tra số lượng khớp).
- Patch có mật khẩu: app hỏi mật khẩu và lưu trong Keychain (`PatchPasswordStore`).
