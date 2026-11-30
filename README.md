# FitLife Hub - CSC12002 Giai đoạn 2

Nhóm ADB.24C03.09 (Clean4rchitecture). SQL Server, ASP.NET Core MVC.

## Hồ sơ tổng kết

Mở [danh mục hồ sơ](docs/nop/README.md) để lấy báo cáo Word, ERD và minh chứng. [Báo cáo tổng kết](docs/nop/FitLifeHub_BaoCao_TongKet.docx) là bản tích hợp hiện tại. Phần cài đặt và số đo của M1–M3 sẽ được điền khi nhóm ghép các phân hệ.

## Trạng thái

| Phần | Trạng thái |
|---|---|
| CSDL tổng 25 bảng, thứ tự sinh dữ liệu | Xong, đã chạy trên SQL Server 2025 Express |
| Mảng Quân: dữ liệu, thủ tục, VĐ5, đo TRƯỚC/SAU | Xong trên dữ liệu tạm |
| Công cụ đo benchmark dùng chung | Xong |
| App, module M4 | Build được và đã chạy thử các trang M4 trên dữ liệu trong SQL Server |
| Dữ liệu và giải pháp mảng Thuận, Phong, Thanh | Chờ các bạn |

## Việc cần các bạn phối hợp

- **Thuận, Phong, Thanh:** thay `sql/tam_thoi/02_TAM_du_lieu_mang_khac.sql` bằng script thật, theo thứ tự ở `docs/THU_TU_SINH_DU_LIEU.md`. File tạm không sinh `check_in`, `cua_kiem_soat`, `thanh_toan`, `loyalty_*`, `danh_gia_hlv`.
- **Thuận:** `00_tao_csdl_tong.sql` tạo `check_in` chưa phân vùng để làm trạng thái TRƯỚC. Partition và `ux_check_in_hv_mo` thuộc VĐ1.
- **Phong:** chỉ mục `ix_buoi_day_pt_hlv_tg` (PT-KT08) đã có trong `sql/06_VD5_ap_giai_phap.sql`, có thêm INCLUDE. Không tạo trùng. `ux_lich_hen_pt_slot` thuộc VĐ2. Thủ tục đặt lịch cần khóa dòng `hlv` bằng UPDLOCK để khớp RB-Q19.
- **Thanh:** khi lập dòng sản phẩm, gọi `dbo.sp_xuat_ban_ton` trong cùng giao dịch hóa đơn. Partition `hoa_don` thuộc VĐ3.
- **Cả nhóm:** đo theo `docs/MAU_DO_BENCHMARK.md`.

## Chạy nhanh

Xem `docs/THU_TU_SINH_DU_LIEU.md`. Sau đó:

```bash
python tools/benchmark.py --nhan TRUOC --sql sql/05_truy_van_mang_quan.sql --ra sql/ket_qua/mang_quan
```

Áp `sql/06_VD5_ap_giai_phap.sql`, đo lại với `--nhan SAU`, rồi `--so-sanh`. Gỡ chỉ mục bằng `sql/06b_VD5_go_giai_phap.sql`. Kết quả và giải thích VĐ5 ở `docs/VD5_GIAI_PHAP_KET_QUA.md`.

## App

```bash
cd app/FitLifeHub.App
dotnet run
```

Cần .NET 8 SDK. Sửa chuỗi kết nối trong `appsettings.json` nếu instance không phải `localhost\SQLEXPRESS`. Module M4 gồm nhân sự, tra cứu theo thời điểm, điều chuyển, tồn kho, thẻ kho, bán chạy, dashboard hoa hồng. M1 đến M3 thêm controller và repository theo cùng mẫu. Khai báo tham số bằng `Data/ThamSo.cs`, không dùng `AddWithValue` cho cột VARCHAR. Với cột `DATETIME2(0)`, viết `CAST(@tham_so AS DATETIME2(0))` trong câu SQL vì SqlClient luôn gửi `datetime2(7)`.

Trên máy thiếu RAM, SQL Server Express có thể chờ `SLEEP_BPOOL_STEAL` và trang tải chậm hoặc hết thời gian chờ 30 giây. Khi demo, nên đóng bớt ứng dụng nặng.
