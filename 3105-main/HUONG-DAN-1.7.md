# Proxy SarangHaeo 1.7 — hướng dẫn

## 1. Bản này sửa gì

| Lỗi | Bản 1.7 |
| --- | --- |
| Bật patch xong app báo thành công nhưng vào game không thấy đổi | Không còn đường ghi vào sandbox của app. Mọi lệnh ghi thẳng vào container `com.garena.ffvn`, ghi xong **đọc lại từ đĩa** và so SHA-256 mới báo thành công |
| File đích không có mà app tự tạo file mới rồi báo OK | Không tạo file lạ. Không tìm được file đích trong game thì báo rõ: thư mục nào, đang có file gì |
| Bật patch A rồi bật patch B, gỡ B là hỏng luôn A | Có kho bản gốc dùng chung theo đường dẫn file: bản gốc thật chỉ lưu 1 lần, không bị patch khác ghi đè |
| Trạng thái "ĐÃ BẬT" lấy từ hoá đơn trong app | Trạng thái đọc từ file trong container game: **ĐÃ XÁC MINH / GAME ĐÃ GHI ĐÈ / CHƯA BẬT / KHÔNG ĐỌC ĐƯỢC** |
| Bật 5 chức năng đè lẫn nhau | Chia nhóm theo file đích: `BODY`/`ANTENA`/`NECK` → `assetindex.*`, `Định vị súng` + `Định vị súng (Đỏ)` → `shaders.*`. Bật cái này tự khôi phục cái cùng nhóm đang bật |

Chi tiết kỹ thuật: xem `STATUS.md` (mục 1.7).

## 2. Bộ patch trong app

| Chức năng | File | Ghi vào |
| --- | --- | --- |
| FFVN BODY | `p1.dat` | `assetindex.*` |
| FFVN ANTENA & AIM LOCK | `p2.dat` | `assetindex.*` |
| FFVN NECK | `p3.dat` | `assetindex.*` |
| FFVN Định vị súng | `p4.dat` | `shaders.*` |
| FFVN Định vị súng (Đỏ) | `p5.dat` | `shaders.*` |

File `.dat` là gói `.3105` đã mã hoá, app tự giải mã khi đọc.

## 3. Build IPA

Cách 1 — GitHub Actions (có sẵn workflow trong repo):
1. Đẩy repo lên GitHub (nhánh main).
2. Vào **Actions → Build IPA → Run workflow**.
3. Tải artifact `.ipa` ở cuối lần chạy.

Cách 2 — máy Mac có Xcode:
```bash
open ThreeOneOSFive.xcodeproj
# chọn team ký, target ThreeOneOSFive, Run
# hoặc: xcodebuild -project ThreeOneOSFive.xcodeproj -scheme ThreeOneOSFive \
#        -configuration Release -sdk iphoneos -archivePath build/app.xcarchive archive
```

Ký bằng chứng chỉ **có entitlement container** (`com.apple.mobile.MobileHouseArrest` + entitlement
sandbox extension) — thiếu là app không mở được container game.

## 4. Dùng trên máy

1. Cài IPA, mở app → màn **Free Fire VN**.
2. Bấm **Patches** → danh sách 5 chức năng, trạng thái hiện ngay bên dưới tên.
3. Bật công tắc → app chạy: mở container → tìm file đích → xin quyền ghi → ghi → đọc lại so SHA-256.
4. Kết quả hiện trong sheet:
   - Thành công: `Đã ghi 40.677 byte • SHA-256 75e4…` + container path.
   - Thất bại: lý do thật (chưa cài game / không mở được container / `EPERM` / không có file đích / SHA lệch…).
5. Nút **ống nghe** (cạnh công tắc) chạy 10 bước chẩn đoán và cho sao chép kết quả.
6. Trạng thái dưới tên patch:
   - `ĐÃ XÁC MINH` — file trong game khớp SHA-256 với patch (thật sự đang bật).
   - `GAME ĐÃ GHI ĐÈ` — game đã ghi lại file gốc / cài lại, patch không còn tác dụng.
   - `CHƯA BẬT` — đang là nội dung gốc.

Nếu bật mà báo lỗi, gửi ảnh chụp sheet kết quả hoặc kết quả nút ống nghe — dòng nào đỏ là biết
đang tắc ở bước nào (quyền ghi / file đích / container).

## 5. Giới hạn đã biết

- Build và cài lên iPhone phải làm phía bạn (môi trường soạn code này không có Xcode/thiết bị iOS),
  nên chưa chạy thử trên máy thật. Đã kiểm: cú pháp toàn bộ file sửa, 5 gói patch giải mã đúng,
  2 file mới đã đăng ký trong `project.pbxproj` (thiếu là build lỗi).
- iOS khác nhau trả container ở cấp khác nhau; app đã thử nhiều biến thể và có đường quét dự phòng,
  nhưng máy đặc biệt vẫn có thể chặn — khi đó nút chẩn đoán sẽ chỉ đúng chỗ.
- Game cập nhật làm đổi cấu trúc thư mục: app dò lại file theo tên đã chuẩn hoá (`~3D` / `%3D` / `=`),
  không hard-code một đường dẫn.
