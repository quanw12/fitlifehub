# Kịch bản demo hiệu quả giải pháp

Hiện có phần M4 (Quân). Khi M1 đến M3 ghép xong, thêm kịch bản K2 (check-in), K3 (đặt lịch đồng thời), K5 (thanh toán) theo cùng khung.

## Chuẩn bị

- Đóng bớt ứng dụng nặng. Máy thiếu RAM làm SQL Server Express tải chậm.
- CSDL đã nạp theo `docs/THU_TU_SINH_DU_LIEU.md`.
- Chạy app, mở `http://localhost:5199`:

```bash
"$LOCALAPPDATA/Microsoft/dotnet/dotnet.exe" run --project app/FitLifeHub.App --urls http://localhost:5199
```

## Demo 1. K7: PT đổi chi nhánh, hoa hồng đúng theo ngày dạy (VĐ5)

| Bước | Thao tác | Kết quả cần thấy |
|---|---|---|
| 1 | Trang Điều chuyển, nhập `NV0007` | NV0007 có 3 giai đoạn, đổi chi nhánh ngày 27/11/2025 và 30/06/2026 |
| 2 | Trang NV tại thời điểm, `NV0007`, ngày 15/06/2026 | CN08 Hải Châu, không phải chi nhánh hiện tại |
| 3 | Dashboard, tháng 01/06/2026 | Tổng hoa hồng theo đúng chi nhánh công tác; 98 buổi lệch được liệt kê để đối soát |
| 4 | Nêu số so sánh | Cách cũ gán sai 3.557 trên 7.103 buổi, chênh 80,82 triệu đồng |

## Demo 2. Hiệu năng TRƯỚC và SAU

Chạy trong SSMS với Include Actual Execution Plan, dùng truy vấn QM07C và QM07B trong `sql/05_truy_van_mang_quan.sql`.

| Bước | Thao tác | Số đã đo |
|---|---|---|
| 1 | Chạy `sql/06b_VD5_go_giai_phap.sql`, chạy QM07C | 29.195 logical reads, 219 ms |
| 2 | Chạy `sql/06_VD5_ap_giai_phap.sql`, chạy QM07B | 240 logical reads, 43 ms |
| 3 | Mở `sql/ket_qua/mang_quan/plan` để so sánh plan | Từ seek theo từng buổi sang seek theo từng giai đoạn |

Thời gian có thể khác khi demo. Logical reads ổn định hơn.

## Demo 3. Ràng buộc nghiệp vụ

| Bước | Thao tác | Kết quả cần thấy |
|---|---|---|
| 1 | Trang Điều chuyển, chọn đúng chi nhánh hiện tại | Báo chi nhánh đích trùng chi nhánh hiện tại, không đổi dữ liệu |
| 2 | Chạy `sql/07_kiem_thu_nghiep_vu.sql` | 21/21 ca DAT, gồm từ chối điều chuyển nhân sự khi còn lịch PT, bộ khóa ghép của nhật ký và số tồn khi chuyển hàng bị từ chối |
| 3 | Chạy `bash tools/test_ban_dong_thoi.sh` (K8) | 10/10 vòng, đúng một quầy bán được món cuối |

## Kiểm thử app đã thực hiện

Đã kiểm qua HTTP tám tuyến GET của M4 và ba ca POST. Form chặn ngày sai định dạng, báo lỗi nếu chọn chi nhánh đang công tác và cập nhật được hai giai đoạn khi điều chuyển thành công. Kiểm thử liên phân hệ được thực hiện sau khi ghép M1, M2 và M3.
