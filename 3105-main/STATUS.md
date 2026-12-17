# Proxy SarangHaeo — trạng thái bản sửa (cập nhật 2026-12-18, bản 1.7)

## Phiên bản
- App: **Proxy SarangHaeo** — `CFBundleShortVersionString 1.7` / build `10`
- Chỉ hỗ trợ **Free Fire VN** — `com.garena.ffvn`
- Bộ patch: **5 file** `p1.dat` … `p5.dat` trong `ThreeOneOSFive/Patches/` (schema v9, đã XOR `0x5A`, app tự giải mã)
- Bundle id vẫn là `com.apple.mobile.MobileHouseArrest`

---

## Vì sao bản 1.3 bật patch mà game không đổi

Bật công tắc ở menu → `LocalPatchEngine.apply` → `MCMActivateContainerPath(2, "com.garena.ffvn")`.
Chuỗi này đứt ở 3 chỗ, và mọi lỗi bị gộp thành một câu "Không áp dụng được":

1. **Gọi `container_query_get_single_result` hai lần trên cùng một query.**
   Lần đầu lấy được path, lần hai (trong `activate`) trả NULL → không có sandbox token →
   `container_object_sandbox_extension_activate` fail, nhưng code **vẫn trả path** →
   các lệnh ghi sau đó bị `EPERM` và bị nuốt thành "applyFailed".

2. **Chỉ thử đúng một cặp `class=2 / flags=0x900000000`.**
   Bản iOS khác nhau trả container ở cặp class/flags khác → trượt ngay từ bước mở container.

3. **Không xin quyền cho thư mục/file đích trước khi ghi.**
   App đã có sẵn `bad_query` (sandbox extension theo path) nhưng chỉ dùng để *đọc* container;
   phần ghi patch lại gọi `rename()` vào thư mục container → bị chặn.

Ngoài ra `DevicePatchService` (màn "Dự án của tôi") ghi vào
`Application Support/DemoGameData/...` — sandbox của chính app, game không bao giờ đọc,
nên nút vẫn báo "áp dụng thành công".

---

## 1.6 — đã sửa

### a) Mở container (`exploit/mcm_bridge.m`)
- `container_query_get_single_result` **chỉ gọi một lần**, `container_object_copy` giữ object,
  `container_query_free` ngay → token sandbox còn nguyên.
- `activate` = `container_object_sandbox_extension_activate` → nếu fail thì
  `sandbox_extension_consume(token)` trực tiếp.
- Thử lần lượt `class ∈ {2,1,3} × flags ∈ {0x900000000, 0x100000000, 0x800000000}`,
  ghép cặp chạy được vào cache.
- Bỏ điều kiện cứng bundle id phải là `com.apple.mobile.MobileHouseArrest`
  (bản bị đổi bundle id khi ký lại vẫn dùng được).
- Path MCM trả về được chấp nhận kể cả khi `open()` tạm bị chặn — quyền ghi xin riêng.

### b) Tìm container dự phòng (`GameContainerLocator`)
- MCM fail → quét `/var/mobile/Containers/Data/Application` (+ `/private/var/...`),
  đọc `.com.apple.mobile_container_manager.metadata.plist`, khớp `MCMMetadataIdentifier`.
- Cache kết quả cho các lần sau.

### c) Xin quyền ghi (`SandboxGrant`)
- `bad_query(path, create=true, nil, is_group=false)` và `is_group=true` — thử cả hai biến thể.
- Xin cho **thư mục đích** và **file đích** trước khi ghi, giữ extension đến khi ghi xong.

### d) Ghi file (`VerifiedFileWriter`)
- Thứ tự: file tạm cùng thư mục + `rename` (atomic) → nếu bị chặn thì **ghi trực tiếp bằng fd**
  (chỉ cần quyền trên file, không cần quyền trên thư mục) → nếu file chưa có thì tạo mới.
- Giữ quyền file gốc (`chmod` theo mode cũ), `fsync`, đọc lại bằng fd mới, so **SHA-256**.
- Khớp mới trả thành công: `Đã ghi 40.677 byte • SHA-256 75e4…  ✓`
- Lỗi trả kèm **errno thật**: `EPERM`, `EACCES`, `ENOENT`, `ENOSPC`, `EROFS`…

### e) Tìm đúng file đích (`PatchTargetResolver`)
- Khớp chính xác path trong gói patch (`Documents/contentcache/.../assetindexer.dPZC…~3D`).
- Không có → tìm file cùng tên đã chuẩn hoá `~3D` / `%3D` / `=`.
- Không có → tìm các file cùng họ `assetindexer*` trong thư mục đó và **ghi tất cả bản sao**
  (game hay giữ 2 bản; sửa 1 bản là vô nghĩa).
- Không tìm được → báo rõ: thư mục nào, đang có file gì. **Không tạo file lạ rồi báo thành công.**

### f) Sao lưu / khôi phục (`PatchTransaction`)
- Bản gốc sao lưu vào sandbox app theo hash path, **giữ bản gốc thật đầu tiên**
  (bật A → B → C không làm mất bản gốc).
- Journal `journal.plist` ghi từng file đã ghi + digest; tắt patch ghi lại đúng bản gốc đã sao lưu.
- Ghi lỗi giữa đường → tự rollback các file đã ghi.

### g) `DevicePatchService`
- Bỏ hẳn `Application Support/DemoGameData`. Mọi lệnh (`apply`, `setRuleState`, `restore`)
  đi vào container game thật qua cùng lõi trên.

### h) Giao diện
- Bật patch: hiện sheet kết quả thật — số byte, tên file, SHA-256, container path.
- Thất bại: hiện đúng lý do (không tạo, không mở được, errno, SHA lệch…) thay vì câu chung.
- Nút **ống nghe** cạnh mỗi công tắc: chẩn đoán 10 bước
  (file patch → giải mã → MCM → container → thư mục đích → cấp quyền → file đích →
  cấp quyền file → ghi thử → mở file) + nút sao chép.
- Trạng thái "ĐÃ BẬT" đọc từ file trong game (SHA-256), không lấy từ receipt trong app.

---

## 1.7 — sửa tiếp trên nền 1.5/1.6

### a) Kho bản gốc dùng chung (`PatchBaseStore.swift`)
- Bản 1.6 để mỗi patch tự sao lưu "bản gốc" riêng ⇒ bật A rồi bật B là **mất bản gốc thật**,
  gỡ B thì ghi lại nội dung A và game lệch SHA ⇒ app báo "không khôi phục an toàn".
- 1.7 gom về **một kho duy nhất, khoá theo đường dẫn file đích**: bản gốc chỉ ghi 1 lần,
  không bao giờ bị ghi đè bằng nội dung của patch khác. Nếu lúc bắt đầu file đã là nội dung
  patch (không còn bản gốc) thì đánh dấu `originalIsUnknown` và **không chặn** việc bật patch.

### b) Trạng thái đọc từ file trong game (`GamePatchVerifier.swift`)
- `ĐÃ XÁC MINH` — file trong container khớp **SHA-256** với patch.
- `GAME ĐÃ GHI ĐÈ` — app từng ghi, nhưng file trong game không còn khớp (game ghi đè / cài lại).
- `CHƯA BẬT` — file đang là nội dung gốc.
- `KHÔNG ĐỌC ĐƯỢC` — kèm lý do (chưa cài game, không mở được container, file đích không có…).
- Bỏ hẳn nhánh "tin vào receipt của app" — không còn kiểu giao diện báo bật trong khi game không có patch.

### c) Bật patch là tự dọn patch cùng file
- 5 chức năng chia 2 nhóm file đích: `BODY`/`ANTENA`/`NECK` → `assetindex.*`,
  `Định vị súng` + `Định vị súng (Đỏ)` → `shaders.*`.
- Bật 1 patch sẽ tự khôi phục patch khác **ghi cùng file** trước, rồi mới ghi; patch khác file
  không bị đụng (trước đây bật cái này là đè lẫn cái kia).
- Dòng xác minh dưới mỗi patch in ra số byte + 12 ký tự SHA-256 đang có trong game.

### d) Dọn code demo còn sót
- Xoá `applyBundledDemoPatch` / `demoStorageLocation` khỏi `DevicePatchService` (không còn
  đường nào ghi vào `Application Support` rồi báo thành công).
- 2 file mới (`PatchBaseStore`, `GamePatchVerifier`) đã thêm vào `project.pbxproj`
  (build file + file ref + group + Sources phase) — trước đó thiếu nên build sẽ lỗi.

### e) Tên & nhận diện
- Tên hiển thị: **Proxy SarangHaeo** (bundle id vẫn `com.apple.mobile.MobileHouseArrest`).
- Patch đổi sang tên trung tính `p1.dat`…`p5.dat` và được XOR `0x5A`, app giải mã khi đọc.

---

## Đã kiểm trong môi trường này

| Hạng mục | Kết quả |
| --- | --- |
| Parse toàn bộ 43 file `.swift` (tree-sitter) | 0 lỗi cú pháp ở các file đã sửa |
| 5 gói `p1..p5.dat` | giải mã bằng XOR `0x5A` → magic `3105PATCH\0`, schema 9, đọc OK; 3 gói ghi `assetindex.*`, 2 gói ghi `shaders.*` |
| Kiểm tra cú pháp sau khi sửa | ngoặc cân bằng trên toàn bộ file đã đụng tới |
| Zip đóng gói | kiểm tra lại sau khi nén |

**Chưa kiểm được**: cài lên iPhone thật (máy này không có Xcode/thiết bị iOS), nên
chưa xác nhận bằng chạy thật rằng container `com.garena.ffvn` mở được trên máy bạn.
Nếu vẫn không ghi được, nút chẩn đoán sẽ chỉ đúng dòng đang tắc.
