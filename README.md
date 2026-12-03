# FitLife Hub

Đồ án CSC12002 · Nhóm ADB.24C03.09 · Clean4rchitecture. Hạn Moodle **23:00 ngày 13/12/2026**.

- M1 quản lý hội viên, bảo lưu gói, check-in/check-out và báo cáo lấp đầy.
- M2 quản lý khung làm việc, đặt/hủy lịch, kết quả buổi PT và đánh giá.
- M3 lập hóa đơn, ghi thanh toán, hoàn hủy, tính điểm, xếp hạng và báo cáo doanh thu.
- M4 quản lý nhân sự, điều chuyển, tồn kho, thẻ kho và hoa hồng HLV.

[Xem báo cáo Word, ERD, mã nguồn và minh chứng](docs/nop/README.md).

## Chạy thử

Cần SQL Server 2025, sqlcmd và .NET 8 SDK. Từ thư mục repo, chạy PowerShell:

~~~powershell
.\tools\khoi_tao.ps1 -Database FitLifeHub_Demo
$env:ConnectionStrings__FitLifeHub = 'Server=localhost\SQLEXPRESS;Database=FitLifeHub_Demo;Trusted_Connection=True;TrustServerCertificate=True'
dotnet run --project app/FitLifeHub.App --urls http://127.0.0.1:5199
~~~

Mở http://127.0.0.1:5199. Dùng tên CSDL mới khi dựng lại. Thêm `-Nho` để sinh ít dữ liệu khi thử giao diện. [Thứ tự các script](docs/THU_TU_SINH_DU_LIEU.md) · [Kịch bản demo K1–K8](docs/KICH_BAN_DEMO.md).

## Kiểm thử và đo

~~~powershell
.\tools\khoi_tao.ps1 -Database FitLifeHub_Demo -ChiKiemTra
python -m pip install pyodbc
python tools/do_tong_ket.py --database FitLifeHub_Demo --output benchmark.csv
python tools/kiem_thu_lien_mang.py --database FitLifeHub_Demo
~~~

Cài ODBC Driver 18 để chạy hai công cụ Python. Dùng bộ dữ liệu đầy đủ khi đo benchmark. Kiểm thử liên mảng tạo giao dịch mô phỏng trên CSDL thử. Số đo tổng kết nằm trong [bảng kết quả](docs/nop/KetQua_VD1_VD5.csv). [Giải pháp và minh chứng VĐ5](docs/VD5_GIAI_PHAP_KET_QUA.md).
