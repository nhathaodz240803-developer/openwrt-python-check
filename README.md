# check_python — OpenWRT Package for Raspberry Pi 4B

Một tiện ích viết bằng C, phát hiện Python 3.9 trong hệ thống, in version ra terminal và ghi log vào file. Toàn bộ quá trình build, test và đóng gói `.ipk` chạy trong Docker — không cần cài gì thêm trên máy host ngoài Docker và Git.

---

## Mục lục

1. [Yêu cầu hệ thống](#yêu-cầu-hệ-thống)
2. [Cấu trúc project](#cấu-trúc-project)
3. [Thiết lập môi trường](#thiết-lập-môi-trường)
4. [Build và chạy ứng dụng](#build-và-chạy-ứng-dụng)
5. [Đóng gói OpenWRT .ipk](#đóng-gói-openwrt-ipk)
6. [Giả lập Raspberry Pi 4B](#giả-lập-raspberry-pi-4b)
7. [Git workflow](#git-workflow)
8. [Giải thích source code](#giải-thích-source-code)
9. [Makefile targets](#makefile-targets)
10. [Troubleshooting](#troubleshooting)

---

## Yêu cầu hệ thống

| Công cụ | Phiên bản tối thiểu |
|---------|---------------------|
| Docker  | 20.10+              |
| Git     | bất kỳ              |
| Make    | bất kỳ              |

Không cần cài GCC, Python hay OpenWRT SDK trực tiếp trên máy host.

---

## Cấu trúc project

```
openwrt-python-check/
├── Dockerfile            # Ubuntu 22.04 + Python 3.9 + OpenWRT SDK bcm2711
├── Dockerfile.pi4        # Alpine ARM64 — giả lập Raspberry Pi 4B
├── Makefile              # Điểm vào chính: wrap các lệnh docker run
├── README.md
├── openwrt/
│   └── Makefile          # Package definition cho OpenWRT SDK
└── src/
    ├── check_python.c    # Logic chính: detect Python 3.9, in version, ghi log
    └── Makefile          # Compile C — nhận CC/CFLAGS từ bên ngoài
```

---

## Thiết lập môi trường

### Bước 1 — Khởi tạo Git repository

```bash
mkdir openwrt-python-check
cd openwrt-python-check
git init
git checkout -b feature/python-version-check
mkdir src openwrt
```

Branch riêng tách biệt code đang phát triển khỏi `main`, theo đúng Git Flow.

### Bước 2 — Build Docker image

```bash
make build-image
```

Lần đầu mất 15–30 phút do tải OpenWRT SDK (~500MB). Docker image bao gồm:

- Ubuntu 22.04 LTS làm base
- Python 3.9 từ PPA deadsnakes (Ubuntu 22.04 mặc định chỉ có Python 3.10)
- `python3-distutils` — yêu cầu bắt buộc của OpenWRT SDK build system
- OpenWRT SDK 23.05.2 cho target `bcm27xx/bcm2711` (Raspberry Pi 4B)

---

## Build và chạy ứng dụng

### Compile binary

```bash
make
```

Chạy `gcc` bên trong container, compile `src/check_python.c` thành binary `src/check_python`.

### Chạy thử

```bash
make run
```

Output mong đợi:

```
Detected Python Version: Python 3.9.25
```

File log được ghi vào `/tmp/python_ver.log` bên trong container.

### Xóa file build

```bash
make clean
```

---

## Đóng gói OpenWRT .ipk

```bash
make package
```

Quá trình thực hiện 5 bước trong một shell session bên trong container:

1. Copy `src/` và `openwrt/Makefile` vào đúng vị trí OpenWRT SDK yêu cầu
2. Chạy `make clean` để xóa binary cũ — tránh SDK bỏ qua cross-compile do tưởng binary đã up-to-date
3. `make defconfig` — sinh file `.config` mặc định cho SDK
4. Cross-compile bằng `aarch64-openwrt-linux-musl-gcc` với flag `-static`
5. Copy file `.ipk` về thư mục project trên host qua volume mount

Kết quả xuất hiện tại thư mục gốc:

```
check_python_1.0-1_aarch64_cortex-a72.ipk
```

> **Lưu ý:** Flag `-static` trong `src/Makefile` là bắt buộc khi test bằng Docker ARM64 emulation. Binary static không phụ thuộc vào dynamic linker — tránh lỗi `ld-musl-aarch64.so.1: No such file or directory` khi chạy qua QEMU.

---

## Giả lập Raspberry Pi 4B

Dùng Docker + QEMU để giả lập môi trường ARM64 ngay trên máy x86_64, không cần board thật.

### Bước 1 — Kích hoạt QEMU ARM64

```bash
docker run --privileged --rm tonistiigi/binfmt --install all
```

Kiểm tra kích hoạt thành công:

```bash
ls /proc/sys/fs/binfmt_misc/ | grep aarch64
# Phải thấy: qemu-aarch64
```

Cần chạy lại sau mỗi lần reboot máy.

### Bước 2 — Tạo Dockerfile.pi4

```dockerfile
FROM --platform=linux/arm64 alpine:latest

WORKDIR /tmp
COPY check_python_1.0-1_aarch64_cortex-a72.ipk /tmp/

RUN tar -xvf check_python_1.0-1_aarch64_cortex-a72.ipk && \
    tar -xvf data.tar.gz && \
    cp ./usr/bin/check_python /usr/bin/ && \
    apk update && apk add python3 musl && \
    ln -sf /usr/bin/python3 /usr/bin/python3.9

CMD ["/bin/sh"]
```

File `.ipk` thực chất là archive tar lồng nhau. Giải nén thủ công hoàn toàn tương đương `opkg install` trên router thật vì Alpine không có `opkg`.

Symlink `python3.9` cần thiết vì binary gọi `which python3.9` theo tên cụ thể trong code C.

### Bước 3 — Build và chạy container ARM64

```bash
docker build -f Dockerfile.pi4 -t my-openwrt-pi4-image .
docker run -dit --name my-pi4-container my-openwrt-pi4-image
docker exec -it my-pi4-container /bin/sh
```

### Bước 4 — Test bên trong container

```sh
# Chạy binary aarch64
check_python
# Output: Detected Python Version: Python 3.x.x

# Kiểm tra log
cat /tmp/python_ver.log
# Output: Python 3.x.x

# Kiểm tra exit code
check_python; echo "Exit code: $?"
# Output: Exit code: 0
```

---

## Git workflow

Project dùng **Conventional Commits** để lịch sử Git có ý nghĩa và hỗ trợ sinh CHANGELOG tự động.

```bash
git add .
git commit -m "feat: implement check_python logic, multi-layer makefiles and docker integration"

# Annotated tag — lưu tác giả, ngày giờ, message (khác lightweight tag)
git tag -a v1.0-python-check -m "Release finalized version 1.0 for evaluation"
```

| Thành phần | Giá trị |
|-----------|---------|
| Branch | `feature/python-version-check` |
| Tag | `v1.0-python-check` |
| Format commit | `feat:` / `fix:` / `docs:` |

---

## Giải thích source code

### `src/check_python.c` — Logic chính

**Kiểm tra python3.9 tồn tại trong PATH:**

```c
int check_exist = system("which python3.9 > /dev/null 2>&1");
if (check_exist != 0) {
    fprintf(stderr, "Error: Python 3.9 not found\n");
    return 1;
}
```

`system()` dùng ở đây vì chỉ cần biết exit code (có/không), không cần đọc output. Lỗi được in ra `stderr` — chuẩn Unix để tách error khỏi output bình thường. `return 1` cho phép shell script bắt được lỗi.

**Lấy chuỗi version:**

```c
FILE *fp = popen("python3.9 --version 2>&1", "r");
```

`popen()` dùng thay `system()` vì cần đọc text output. `2>&1` cần thiết vì một số phiên bản Python in version ra stderr.

**In ra terminal và ghi log:**

```c
printf("Detected Python Version: %s\n", version_output);

FILE *log_file = fopen("/tmp/python_ver.log", "w");
if (log_file != NULL) {
    fprintf(log_file, "%s\n", version_output);
    fclose(log_file);
}
return 0;
```

Ghi log thất bại chỉ in Warning, không fail toàn bộ chương trình — đây là tính năng phụ.

### `src/Makefile` — Compile linh hoạt

```makefile
$(TARGET): $(OBJS)
	$(CC) $(LDFLAGS) -static $(OBJS) -o $(TARGET)
```

Không hardcode compiler. Nhận `CC`/`CFLAGS`/`LDFLAGS` từ bên ngoài — hoạt động được cả khi gọi bởi `gcc` (local) lẫn `aarch64-openwrt-linux-musl-gcc` (cross-compile).

### `openwrt/Makefile` — Package definition

```makefile
define Build/Prepare
	mkdir -p $(PKG_BUILD_DIR)
	$(CP) $(CURDIR)/src/* $(PKG_BUILD_DIR)/
	$(MAKE) -C $(PKG_BUILD_DIR) clean
endef
```

Bước `clean` trong `Build/Prepare` là bắt buộc. Nếu không có, SDK thấy binary đã tồn tại từ `make all` trước đó → bỏ qua cross-compile → đóng gói nhầm binary x86_64.

---

## Makefile targets

| Lệnh | Mô tả |
|------|-------|
| `make build-image` | Build Docker image `openwrt-dev:v1` |
| `make` hoặc `make all` | Compile binary trong container bằng gcc |
| `make run` | Chạy app, in version ra terminal + ghi log |
| `make package` | Cross-compile + đóng gói `.ipk` cho `aarch64_cortex-a72` |
| `make clean` | Xóa object files và binary |

Thứ tự đúng: `build-image` → `all` → `run` → `package`.

---

## Troubleshooting

| Lỗi | Nguyên nhân | Cách xử lý |
|-----|-------------|------------|
| `stat ./check_python: no such file or directory` | Chưa compile trước khi chạy | Chạy `make all` trước `make run` |
| `python3-distutils check failed` | Thiếu package trong Docker image | Thêm `python3-distutils` vào Dockerfile, rebuild |
| `missing dependencies: libc.so.6` | Binary x86 bị đóng gói thay vì aarch64 | Thêm `$(MAKE) -C $(PKG_BUILD_DIR) clean` vào `Build/Prepare` |
| `ld-musl-aarch64.so.1: No such file or directory` | Binary dynamic, QEMU không resolve linker | Thêm `-static` vào link step trong `src/Makefile` |
| `exec format error` khi build Pi4 | QEMU binfmt chưa kích hoạt | Chạy lại `docker run tonistiigi/binfmt --install all` |
| Container tên bị trùng | Container cũ chưa xóa | `docker rm -f my-pi4-container` |
| `make[3]: is up to date` rồi fail | Binary cũ không bị xóa trước khi package | Đảm bảo có bước `clean` trong `Build/Prepare` |

---

## Thông tin phiên bản

| Yếu tố | Giá trị |
|--------|---------|
| Docker Image | `openwrt-dev:v1` (Ubuntu 22.04) |
| OpenWRT SDK | 23.05.2 — `bcm27xx/bcm2711` |
| Target Platform | Raspberry Pi 4B (`aarch64_cortex-a72`) |
| Cross Compiler | `aarch64-openwrt-linux-musl-gcc 12.3.0` |
| Git Branch | `feature/python-version-check` |
| Git Tag | `v1.0-python-check` |

---

## Link GitHub

https://github.com/nhathaodz240803-developer/openwrt-python-check.git