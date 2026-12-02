# Thứ tự tạo bảng và sinh dữ liệu theo khóa ngoại

Script `sql/00_tao_csdl_tong.sql` tạo 25 bảng đúng theo thứ tự dưới đây. Sinh dữ liệu theo cùng thứ tự thì không vi phạm khóa ngoại.

| Tầng | Bảng | Phụ trách sinh dữ liệu |
|---|---|---|
| 1 | `chi_nhanh`, `dich_vu`, `san_pham` | Quân |
| 1 | `hoi_vien`, `goi_dich_vu` | Thuận |
| 1 | `hang_thanh_vien`, `loyalty_job` | Thanh |
| 2 | `chi_nhanh_dich_vu`, `nhan_vien`, `ton_kho` | Quân |
| 2 | `cua_kiem_soat` | Thuận |
| 2 | `loyalty_hoi_vien`, `doanh_thu_ngay` | Thanh |
| 3 | `lich_su_cong_tac` | Quân |
| 3 | `hlv` | Phong |
| 3 | `hoa_don` | Thanh |
| 4 | `chi_tiet_hoa_don`, `thanh_toan`, `lich_su_diem` | Thanh |
| 4 | `nhat_ky_ton_kho` (cần cặp `ton_kho` đã tạo, `hoa_don` và `chi_tiet_hoa_don` để sinh dữ liệu bán) | Quân |
| 4 | `dang_ky_goi` (cần `chi_tiet_hoa_don`), `check_in` | Thuận |
| 5 | `lich_hen_pt`, `buoi_day_pt`, `danh_gia_hlv` | Phong |

## Chạy từ đầu

| Bước | File | Ghi chú |
|---|---|---|
| 1 | `sql/00_tao_csdl_tong.sql` | Xóa và tạo lại CSDL `FitLifeHub` |
| 2 | `sql/01_du_lieu_nen_nhan_su_kho.sql` | Chi nhánh, nhân sự, sản phẩm |
| 3 | `sql/tam_thoi/02_TAM_du_lieu_mang_khac.sql` | **Tạm thời.** Thay bằng script của Thuận, Phong, Thanh khi có |
| 4 | `sql/03_sinh_nhat_ky_ton_kho.sql` | Chạy sau khi đã có hóa đơn. Chạy lại được khi hóa đơn đổi |
| 5 | `sql/04_doi_tuong_nhan_su_kho.sql` | Trigger, hàm, thủ tục |
| 6 | `sql/10_m1_hoi_vien.sql` | Ánh xạ gói theo chi nhánh, tạo cửa và thủ tục hội viên |
| 7 | `sql/11_vd1_phan_vung.sql` | Phân vùng log check-in theo tháng |
| 8 | `sql/20_m3_hoa_don.sql` | Lập hóa đơn, thanh toán, hoàn hủy, doanh thu và loyalty |
| 9 | `sql/21_vd3_phan_vung_hoa_don.sql` | Phân vùng bảng hóa đơn theo ngày lập |
| 10 | `sql/22_du_lieu_m3.sql` | Bù thanh toán, lịch sử điểm, hạng và doanh thu cho dữ liệu mô phỏng |
| 11 | `sql/99_kiem_tra_toan_ven.sql` | Mọi dòng `so_loi` phải bằng 0 |

Trigger `trg_lsct_chong_chong_lan` được tạo ở bước 5, sau khi nạp dữ liệu, để nạp hàng loạt không bị chậm. Bước 6 kiểm tra lại các quy tắc mà trigger sẽ bảo vệ.

Nếu đang dùng CSDL từ bản trước, có thể chạy riêng bước 5 để thêm khóa ngoại ghép `QT_FK04_nk_ton`. SQL Server kiểm tra các bản ghi nhật ký hiện có trước khi thay hai khóa ngoại riêng. Nếu kiểm tra lỗi, đối chiếu các cặp `(ma_sp, ma_cn)` của nhật ký với `ton_kho` rồi chạy lại bước 5.

## Lệnh chạy

```bash
sqlcmd -S localhost\SQLEXPRESS -E -C -f 65001 -b -i sql/00_tao_csdl_tong.sql
```

Tham số `-f 65001` bắt buộc để giữ đúng tiếng Việt.

Sau bước 7, chạy `sql/12_kiem_thu_m1.sql` để kiểm check-in đúng/sai chi nhánh, lượt vào đang mở, báo cáo lấp đầy và bảo lưu. Các ca quay lui dữ liệu sau khi chạy xong.

Sau bước 10, chạy `sql/23_kiem_thu_m3.sql`. Để làm mới chi tiêu 12 tháng, chạy `EXEC dbo.sp_lam_moi_loyalty;` mỗi ngày ngoài giờ cao điểm. Khi tra cứu từng hội viên, ứng dụng làm mới bản ghi nếu ngày cập nhật đã cũ. Màn hình thanh toán ghi kết quả thao tác tại quầy, gồm cả mã giao dịch ngoài để kiểm thử chống ghi lặp.

## Quy ước khi viết script sinh dữ liệu

Dùng `seed.rng('khoa', n)` thay cho `NEWID()` để mọi máy sinh ra cùng dữ liệu, số đo so sánh được giữa các thành viên. Dùng `seed.so` làm bảng số. Không sinh dãy số bằng cross join `sys.all_objects` vì trên SQL Server Express câu lệnh có thể chờ cấp bộ nhớ rất lâu. Bảng tạm khai báo tay phải có `COLLATE DATABASE_DEFAULT` ở cột chuỗi.
