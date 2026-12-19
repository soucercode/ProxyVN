# KIỂM TRA 3.0 — cái gì đã chạy thật, cái gì chưa

Máy kiểm tra: Linux, **không** Xcode, **không** iPhone. Swift 6.0.3 (Linux) có sẵn để chạy test logic.

---

## 1. Vì sao bản 2.9 làm máy iOS 17–18.7.1 văng

`kexploit_opa334.m` (bản cũ), sau khi `thread_exception_return` thành công:

```c
if (!g_kernel_base) g_kernel_base = KERNEL_BASE;   // = 0xfffffff007004000 (địa chỉ của iOS 16)
if (!resolve_kernel_base()) { ... }
...
g_kernel_base -= PAGE_SIZE;                        // vài lần dò ở địa chỉ không đúng
early_kread64(...)                                 // đọc rác -> iOS panic/respring -> app văng
```

Thiếu 3 thứ: (a) không xác định đúng kernel base theo từng đời iOS, (b) `longjmp` ra ngoài khi
không còn an toàn, (c) không có giới hạn/không có nhánh thoát.

Phía Swift có 2 lỗi phụ:

- `hasSandboxAccess()` đòi đúng `element == 0`; mà ở nhánh MHA-C2 thì `mcm_open_proc` /
  `sandbox_extension_consume` trả **-1** (không lấy được sandbox extension vì đường khác) →
  iOS 26 báo "Chưa bật" dù patch được.
- Với iOS 17–18, điều kiện bật = **kernel R/W sẵn sàng**, không phải sandbox access → app báo
  "Chưa bật" sai.

---

## 2. Đã sửa (3.0)

| File | Sửa |
|---|---|
| `kexploit/kexploit_opa334.m` | `kernel_header_matches()` (đọc `filetype` ở `mach_header_64 +0x8`: `0xc` = MH_FILESET cho 16+, `0x2` = MH_EXECUTE cho ≤15.x, thêm nhánh arm64 không PAC), `resolve_kernel_base()` quét có giới hạn (`KERNEL_SCAN_WINDOW_BYTES 128MB`, `KERNEL_SCAN_MAX_PAGES 16384`), cờ `g_canJmp` chặn `longjmp` ngoài vùng an toàn, đặt `g_kernel_base = KERNEL_BASE` trước khi quét, mã lỗi `-101/-102/-103` |
| `kexploit/kexploit_opa334.h` | thêm `KEXPLOIT_ERR_*`, khai báo `kexploit_last_failure_code()` |
| `helpers/SBX.swift` | `runKernelExploitWithRetry()`: 3 lần, giãn 250 ms; `isActive` đúng theo nhánh (26 = MHA-C2 dựa trên `sAndbox_access`; 17–18 = `krw_is_ready()`); lưu `lastReturnCode` |
| `helpers/SupportPolicy.swift` | iOS 26 lên **26.6.2**; nhãn dải/chặn cập nhật |
| `ContentView.swift` | ô log hiện `KernelExploit.lastReturnCode` + `errorDescription`; nút chạy lại không bị khoá sau khi thất bại; nhãn "Phiên bản" = 3.0 |
| `views/GamePatchesView.swift` | cảnh báo patch: chỉ chặn khi **chưa có kernel R/W** và máy thuộc nhánh kernel |
| `Info.plist` / `build.sh` / `server-vps/server.py` / README | phiên bản 3.0 |

---

## 3. Kết quả chạy thật

### 3.1 Bộ test chính sách iOS (Swift thật)

```bash
cd tests/support_policy_test && bash run.sh
```

```
PASS: 107 · FAIL: 0
```

Bao gồm: 15.x, 16.x, 17.0–17.7.x, 18.0–18.7.1 (18.7.2 = ngoài dải), 26.0–26.6.2 (26.6.3 = ngoài),
27.0 đúng 4 build (chữ hoa/thường), 27.0.1 = ngoài, nhãn dải/chặn, lý do từ chối.

### 3.2 Cú pháp Swift

```
parse OK ContentView.swift
parse OK views/GamePatchesView.swift
parse OK helpers/SBX.swift
parse OK helpers/SupportPolicy.swift
parse OK views/SettingsView.swift
```

### 3.3 Mô phỏng logic tìm kernel base (C, chạy thật)

```
variant 0 (16–18, hdr 0xc00000002) -> found=1  base=0xfffffff007004000
variant 1 (26,    hdr 0xCC0000002) -> found=1  base=0xfffffff007004000
variant 2 (arm64, hdr 0x200000000) -> found=1  base=0xfffffff007004000
variant 3 (không khớp)             -> found=0, dừng đúng biên
SIM PASS
```

→ Tìm đúng địa chỉ khi có header; **không lặp vô hạn**, không quét quá 16384 trang (thực tế bị chặn bởi cửa sổ
128MB và `VM_MIN_KERNEL_ADDRESS`).

### 3.4 File `.m`

- Ngoặc `{}` / `()` cân bằng.
- Không còn đường nào `longjmp` khi `g_canJmp == 0`.

---

## 4. Chưa kiểm được (và lý do)

| Việc | Vì sao |
|---|---|
| Archive ra IPA | cần macOS + Xcode |
| Chạy khai thác trên iPhone 17.x / 18.x | cần thiết bị thật; đây là phần người dùng test |
| Patch thật vào game | cần file game + thiết bị |

Không có kết quả test thiết bị thì mình **không ghi là đã test**. Bạn chạy Kernel R/W trên máy
17–18, nếu vẫn lỗi thì gửi **mã lỗi + 5–10 dòng log cuối** (Cài đặt → Nhật ký), mình sửa đúng
chỗ đó ở bản sau.
