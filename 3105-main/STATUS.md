# ProxyVN — trạng thái bản sửa (cập nhật 2026-12-17, bản 1.5)

## Phiên bản
- App: **ProxyVN SHOP DHP** — `CFBundleShortVersionString 1.5` / build `8`
- Chỉ hỗ trợ **Free Fire VN** — `com.garena.ffvn`
- Bộ patch: **3 file** trong `ThreeOneOSFive/Patches/` (schema v9), cùng ghi vào
  `Documents/contentcache/Compulsory/ios/gameassetbundles/avatar/assetindexer.dPZCmLmuumo4oaLW5H6oNbHz1EI~3D`
- Bundle id giữ nguyên **`com.apple.mobile.MobileHouseArrest`** — đổi là mất quyền vào container game.

---

## 1.5 — sửa đúng chỗ "bật patch mà game không đổi"

### a) Bỏ hẳn đường ghi giả
`DevicePatchService` (màn Patch Projects) trước đây ghi vào
`Application Support/.../DemoGameData` — file nằm trong sandbox của chính app, game không bao giờ đọc.
Từ 1.4 service này chỉ còn là cầu nối gọi `LocalPatchEngine` → ghi vào container thật.
Bản 1.5 rà lại toàn bộ source: **không còn lệnh ghi nào ra ngoài container game**.

### b) Mở container: dò lớp × cờ × loại container (mới)
`mcm_bridge.m` trước đây gọi cứng `class = 2`, `flags = 0x900000000`, `group = NO`.
Sai một hằng số là `container_query_get_single_result` trả NULL → app báo "không mở được game"
hoặc (tệ hơn) mở được đường dẫn nhưng **không có quyền ghi**.

Bản 1.5:
- Thử lần lượt **class 2 → 1 → 3 … 13**, **flags 0x900000000 → 0x100000000 → 0x800000000 → 0x200000000 → 0x400000000 → 0**, cả **data container** và **group container**.
- Đường dẫn trả về phải là container thật (`/Containers/...`), nếu không thì bỏ.
- Kết hợp nào lấy được container **và** kích hoạt được sandbox extension thì cache lại.
- Lỗi được mô tả bằng số tổ hợp đã thử + posix errno, không còn "unknown".

### c) Kích hoạt sandbox extension: sửa lỗi gọi 2 lần + thêm đường dự phòng
- Lỗi cũ: `container_query_get_single_result()` bị gọi **hai lần** trên cùng một query
  (một lần lấy path, một lần trong `activate`) → lần hai thường trả NULL → không có token →
  mọi lệnh ghi vào container bị `EPERM`. Nay query + object được giữ và **chỉ lấy một lần**.
- Thứ tự kích hoạt: `container_object_sandbox_extension_activate(obj, false)` →
  `(obj, true)` → nếu vẫn thất bại thì **`sandbox_extension_consume(token)`** trực tiếp
  (nhiều bản iOS trả token hợp lệ nhưng từ chối hàm activate của MCM).
- Extension được giữ đến khi app thoát (lease giữ query + object + handle).

### d) Ghi vào **mọi bản sao** của file đích (mới)
Game đôi khi giữ cùng một asset ở nhiều thư mục (`contentcache` và cache tạm).
Trước đây chỉ ghi đúng 1 đường dẫn trong gói patch → game vẫn đọc bản còn lại → "patch không có tác dụng".
Nay app quét container, gom tất cả file cùng tên (tối đa 4 bản sao + bản chính) và ghi hết,
mỗi bản đều được backup riêng và xác minh riêng.

### e) Kiểm tra quyền ghi đúng thư mục đích (mới)
Trước đây chỉ ghi thử ở **gốc container**. Gốc ghi được nhưng thư mục asset thì không (hoặc ngược lại)
→ lỗi xảy ra sau khi đã backup. Nay ghi thử ngay trong **thư mục chứa file đích** trước khi làm gì khác.

### f) Ghi + xác minh thật
- Ghi ra file tạm cùng thư mục → `fsync` → `rename`; nếu `rename` bị chặn thì ghi trực tiếp bằng fd
  (`O_WRONLY|O_CREAT|O_TRUNC`) rồi `fsync`, giữ nguyên quyền file gốc.
- Sau khi ghi: **mở fd mới đọc lại từ đĩa**, so SHA-256 với nội dung patch. Khớp mới trả về thành công.
  Không khớp → `writeDenied`/`applyFailed` kèm errno, **không có thông báo thành công giả**.
- `fsync` cả thư mục sau khi rename.

### g) Trạng thái hiển thị đọc từ file thật
- `ĐÃ BẬT • ĐÃ XÁC MINH` — file trong game đúng SHA-256 của bản patch.
- `GAME ĐÃ GHI ĐÈ` — từng patch nhưng nội dung hiện tại đã khác (game update / tự tải lại asset).
- `CHƯA BẬT` — chưa patch.
- Không có "đang bật" dựa trên biến lưu trong app nữa.

### h) Cảnh báo game còn chạy
Đọc `KERN_PROC_ALL` để biết Free Fire còn trong bộ nhớ. Nếu còn, app nhắc
"thoát hẳn game (vuốt khỏi đa nhiệm) rồi mở lại" — vì game đang chạy sẽ ghi đè file khi thoát.

### i) Nút chẩn đoán trong màn Patch
Một nút (icon ống nghe) chạy đủ 8 bước và chỉ ra **đúng bước đang tắc**:
1. File patch có trong app bundle
2. Giải mã gói (schema, SHA-256 từng rule)
3. Mở container game (đường dẫn thật)
4. `MCM / sandbox`: thư viện nào nạp được, symbol nào thiếu
5. Quyền ghi ở gốc container
6. Game còn đang chạy hay không
7. File đích có trong game + số bản sao khác
8. Quyền ghi thư mục đích + SHA-256 hiện tại so với bản patch

---

## Kiểm tra đã chạy trong bản này

| Hạng mục | Kết quả |
| --- | --- |
| `python3 tools/verify_patch_packages.py Patches/*.3105` | PASS — 3 gói, schema v9, 1 rule/gói |
| Đường dẫn đích trong cả 3 gói | `Documents/contentcache/.../assetindexer.dPZCmLmuumo4oaLW5H6oNbHz1EI~3D` |
| Parse toàn bộ file Swift bằng parser tree-sitter | 0 lỗi cú pháp (42 file) |
| Parse `mcm_bridge.m` / `.h` bằng parser ObjC | 0 lỗi cú pháp |
| Cân bằng ngoặc / khai báo hàm mới trong header | OK |
| `MCMResolveContainerPath`, `MCMDebugSummary`, `MCMGameProcessRunning` | khai báo trong header + có trong .m |

**Chưa kiểm được ở đây**: cài lên iPhone thật. Môi trường này không có Xcode lẫn thiết bị iOS,
nên **chưa build, chưa ký, chưa chạy trên máy**. Bước build/ký phải làm phía bạn
(GitHub Actions có sẵn workflow, hoặc máy Mac).

---

## Cách chạy
1. Push source lên repo → tab **Actions** → *Build ProxySHOPDHP unsigned IPA* → **Run workflow**.
2. Tải artifact `ProxySHOPDHP-unsigned-IPA`.
3. Ký bằng ESign / Sideloadly / Feather — **giữ nguyên bundle id `com.apple.mobile.MobileHouseArrest`**,
   và bật quyền `container` nếu trình ký hỏi.
4. Cài → mở app → **thoát hẳn Free Fire** → bật 1 patch.
5. Mở game.

## Đọc kết quả
- Toast `Đã ghi N KB • SHA-256 khớp ✓` = file trong container game đã đúng bản patch.
- Nếu toast báo `Không ghi được vào container game: ...` → mở nút chẩn đoán, xem dòng nào đỏ.
- Nếu trạng thái là `GAME ĐÃ GHI ĐÈ` → game tự tải lại asset; patch đã ghi nhưng bị thay thế.

## Còn lại
- Build IPA phải chạy trên macOS/GitHub Actions.
- Muốn thay bộ patch: sửa đồng thời `LocalPatchFeature`, `LocalPatchDefinitions.all`,
  và resource trong `.xcodeproj` (CI kiểm tra đúng 3 file `.3105`).
- Gói `FFVN BODY.3105` bên trong có `project.name = "FFVN NECK"` (người tạo gói đặt nhầm) —
  app hiển thị theo **tên file** nên giao diện vẫn đúng là BODY.
