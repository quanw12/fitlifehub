# Dựng dữ liệu và kiểm tra FitLife Hub

Chạy từ thư mục repo bằng PowerShell. SQL Server 2025 Express, sqlcmd và Windows Authentication là môi trường đã kiểm chứng. Đặt một tên CSDL mới để giữ các bản đang dùng.

~~~powershell
.\tools\khoi_tao.ps1 -Database FitLifeHub_Demo
.\tools\khoi_tao.ps1 -Database FitLifeHub_Demo -ChiKiemTra
~~~

| Thứ tự | Script | Dữ liệu và đối tượng |
|---|---|---|
| 1 | `00_tao_csdl_tong.sql`, `01_du_lieu_nen_nhan_su_kho.sql` | Bảng gốc, dữ liệu chi nhánh, nhân sự, sản phẩm |
| 2 | `02_du_lieu_lien_mang.sql` | Hội viên, hóa đơn, đăng ký và lịch PT cùng chi nhánh |
| 3 | `03_sinh_nhat_ky_ton_kho.sql`, `04_doi_tuong_nhan_su_kho.sql` | Nhật ký, dữ liệu và thủ tục M4 |
| 4 | `10_m1_hoi_vien.sql`, `11_vd1_phan_vung.sql`, `13_du_lieu_check_in.sql`, `14_vd3_lap_day.sql` | Gói tại chi nhánh, cửa, log check-in và báo cáo lấp đầy |
| 5 | `20_m3_hoa_don.sql`, `21_vd3_phan_vung_hoa_don.sql`, `22_du_lieu_m3.sql`, `24_gia_goi_chi_nhanh.sql` | Hóa đơn, thanh toán, phân vùng, điểm, doanh thu và giá gói theo chi nhánh |
| 6 | `30_m2_lich_pt.sql`, `31_m2_toan_ven.sql`, `32_du_lieu_danh_gia.sql`, `06_VD5_ap_giai_phap.sql` | Khung, lịch, ràng buộc M2, đánh giá và chỉ mục VĐ5 |

Bộ dữ liệu đầy đủ mô phỏng tối đa 14.000 lượt/ngày trong tháng 10/2026. Nhiều lượt trong ngày của cùng một hội viên là dữ liệu sinh để kiểm tra báo cáo lấp đầy. Phép đo tải ở mức CSDL được mô tả riêng trong [hồ sơ tổng kết](nop/README.md).

Với CSDL đã dựng từ bản tích hợp cũ, chạy riêng `24_gia_goi_chi_nhanh.sql`. Nếu CSDL mang tên khác, đổi dòng `USE FitLifeHub` sang tên đó trước khi chạy. Script chuyển giá và trạng thái mở bán cũ đến từng cặp chi nhánh–gói rồi cập nhật thủ tục lập hóa đơn trong cùng một giao dịch. Giá trên các hóa đơn đã lập được giữ theo chứng từ. Ngày bắt đầu cung cấp chưa biết được để trống.

Mỗi ngày ngoài giờ cao điểm, chạy `EXEC dbo.sp_lam_moi_loyalty` để cập nhật mốc chi tiêu 12 tháng. Màn hình tra cứu tự làm mới từng hội viên nếu bản ghi của người đó đã cũ. Khi sang năm tiếp theo, bổ sung mốc phân vùng tháng cho check-in và hóa đơn để tiếp tục tách dữ liệu theo tháng.

Kiểm tra bằng các script `12_kiem_thu_m1.sql`, `23_kiem_thu_m3.sql`, `07_kiem_thu_nghiep_vu.sql` và `99_kiem_tra_toan_ven.sql`. Script 99 báo lỗi nếu có chỉ tiêu khác 0. Kiểm thử đồng thời dùng CSDL mô phỏng `FitLifeHub_...` vì phát sinh hồ sơ và giao dịch thật trong cơ sở dữ liệu đó.

Với CSDL đã chạy `30_m2_lich_pt.sql` từ bản cũ, chạy lại `04_doi_tuong_nhan_su_kho.sql`, rồi chạy riêng `31_m2_toan_ven.sql`; không chạy lại `30_m2_lich_pt.sql` vì bước tạo bảng không lặp được. Script 31 điền hội viên đánh giá từ đăng ký, đóng khung tương lai không còn đúng nơi công tác và báo lỗi nếu dữ liệu cũ trái quy tắc PT. Sao lưu CSDL trước khi nâng cấp.
