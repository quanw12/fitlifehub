# Mẫu đo benchmark dùng chung

Cả nhóm đo theo cùng một cách để bảng so sánh cuối cùng ghép được với nhau.

## 1. Khai báo truy vấn

Tạo một file SQL. Mỗi truy vấn mở đầu bằng dòng `--@id`, kết thúc bằng `GO`:

```sql
--@id QP01 | Cao, 500-1.000 lần/ngày (PT-F02) | Xem lịch trống của HLV trong ngày
SELECT ...
GO
```

Tiền tố mã: `QM` Quân, `QP` Phong, `QT` Thuận, `QH` Thanh. Một mã phải có cùng câu SQL ở lần đo TRƯỚC và SAU.

## 2. Đo

```bash
python tools/benchmark.py --nhan TRUOC --sql sql/<file>.sql --ra sql/ket_qua/<mang>
```

Áp giải pháp rồi đo lại với `--nhan SAU`, sau đó tạo bảng so sánh:

```bash
python tools/benchmark.py --so-sanh sql/ket_qua/<mang>
```

Công cụ chạy mỗi truy vấn 5 lần. Trước mỗi lần, công cụ xóa buffer pool và plan cache nên số đo là cold cache. Cần quyền sysadmin trên SQL Server cục bộ. Không cần cài thêm thư viện Python.

## 3. Điều kiện đo phải ghi vào báo cáo

| Mục | Giá trị của lần đo |
|---|---|
| Máy, RAM | |
| Phiên bản SQL Server | |
| Số dòng các bảng liên quan | |
| Số lần đo, cách lấy số | 5 lần, trung vị, cold cache |
| Trạng thái TRƯỚC | Chỉ có PK, UNIQUE, FK, CHECK của mức logic |
| Trạng thái SAU | Liệt kê chỉ mục, partition, thủ tục đã áp dụng |

## 4. Mẫu kết quả cho từng truy vấn

| Mục | TRƯỚC | SAU |
|---|---|---|
| Thời gian trung vị (ms), lấy từ `.csv` | | |
| CPU (ms) | | |
| Logical reads | | |
| Toán tử chính | | |
| Ảnh execution plan | `plan/TRUOC_<id>.sqlplan` | `plan/SAU_<id>.sqlplan` |

Phần giải thích cần trả lời ba câu: toán tử nào đổi, vì sao chỉ mục làm đổi, đánh đổi ở thao tác ghi và dung lượng là gì.

## 5. Chụp ảnh execution plan

Mở file `.sqlplan` trong SSMS, chụp toàn bộ sơ đồ, lưu vào `docs/hinh/<id>_TRUOC.png` và `docs/hinh/<id>_SAU.png`.

## 6. Cách đọc số

Logical reads là chỉ số chính vì ổn định giữa các lần chạy và giữa các máy. Thời gian phụ thuộc RAM còn trống và tải máy lúc đo, nên chỉ so sánh số đo được đo trên cùng một máy, trong cùng một đợt.
