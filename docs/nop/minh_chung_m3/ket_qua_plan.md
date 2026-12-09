# Minh chứng vật lý M3: execution plan trước/sau

CSDL `FitLifeHub_Demo` trên `localhost` (default instance), dựng đầy đủ bằng `tools/khoi_tao.ps1`.
Truy vấn lấy nguyên từ `tools/do_tong_ket.py`; chạy bằng `plan_truoc_sau.sql` (cùng thư mục).
Mỗi lượt đo một lần, cache nóng, `SET STATISTICS IO, TIME ON`. File plan thật (mở bằng SSMS) và Messages nằm trong `plan/`.

| Vấn đề | Trước | Sau | Ghi chú |
|---|---|---|---|
| VĐ1 quyền vào, `dang_ky_goi` | 133 trang, Clustered Index Scan | 2 trang, Index Seek (`ix_dk_check_in`) | 1 ms so với 0 ms |
| VĐ3 lấp đầy, bảng `check_in` | 3.362 trang | 360 trang | tổng thể 569 ms so với 365 ms |
| VĐ3 doanh thu CN01 tháng 10 | 9.885 trang (`hoa_don` 1.684, `chi_tiet_hoa_don` 2.774, `goi_dich_vu` 1.152, worktable 4.275) | 5 trang (`doanh_thu_ngay`) | 26 ms so với 0 ms |
| VĐ4 hạng và điểm, 500 hội viên | 1.677 trang (`hang_thanh_vien` 1.000, `hoa_don` 431, `lich_su_diem` 244) | 7 trang (`loyalty_hoi_vien` 5) | 76 ms so với 1 ms |

## Giải thích dùng cho báo cáo

**VĐ1.** Truy vấn kiểm quyền vào được chạy hai lần: ép `WITH (INDEX(0))` (quét clustered index của `dang_ky_goi`) và ép `WITH (INDEX(ix_dk_check_in))`. Trước đọc 133 trang vì phải quét cả bảng đăng ký; sau chỉ 2 trang vì chỉ mục khóa `(ma_hv, ma_cn, trang_thai, ngay_het_han)` cho phép tìm thẳng theo hội viên, chi nhánh và trạng thái.

**VĐ3 lấp đầy.** `sp_lap_day 'CN01'` tháng 10 chạy trên bản sao `#log_before` chỉ có clustered index theo thời gian, rồi chạy trên `check_in` thật. Trên bảng `check_in`, trước đọc 3.362 trang, sau 360 trang (giảm khoảng 9 lần) nhờ chỉ mục cửa–thời gian và phân vùng theo tháng. Tổng logical reads của thủ tục gần như bằng nhau (205.721 và 202.719) vì cả hai đều quét `seed.so` 202.355 trang để sinh các khung giờ, nên khi báo cáo phải nêu số trang theo bảng `check_in`, không dùng tổng.

**VĐ3 doanh thu.** Trước, `hoa_don` nối `CROSS APPLY tvf_tien_dong_hoa_don` phải tính lại từng hóa đơn của CN01 (405 hóa đơn, mỗi hóa đơn đọc `chi_tiet_hoa_don` và `goi_dich_vu`), tổng 9.885 trang. Sau chỉ đọc 5 trang trong bảng tổng hợp `doanh_thu_ngay`, nên rẻ hơn gần 2.000 lần. Đổi lại phải duy trì bảng tổng hợp khi có hóa đơn mới.

**VĐ4.** Trước, mỗi hội viên trong mẫu 500 phải tính chi tiêu 12 tháng từ `hoa_don` và điểm từ `lich_su_diem`, rồi tra `hang_thanh_vien`, tổng 1.677 trang. Sau chỉ tra khóa trong `loyalty_hoi_vien` (5 trang). Kết quả hai cách giống nhau từng dòng (500 dòng).

**VĐ2.** Đã chạy `tools/kiem_thu_lien_mang.py --server localhost --database FitLifeHub_Demo`: 6/6 mục đạt.

## Lưu ý khi trình bày
- Số trên là một lượt đo; `KetQua_VD1_VD5.csv` của nhóm là trung vị 5 lượt, nên thời gian ms có thể lệch, số trang thì ổn định.
- Cấu hình máy: SQL Server default instance `MSSQLSERVER`, ODBC Driver 17, Windows 11.
