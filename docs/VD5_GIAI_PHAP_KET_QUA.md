# VĐ5: Lịch sử điều chuyển và hoa hồng PT

Phụ trách: Nguyễn Kiều Anh Quân. Kịch bản K7. Quy tắc RB-Q01 đến RB-Q05, RB-Q12, RB-Q14, RB-Q19, PT-RB19, PT-RB20.

> **Minh chứng trước tích hợp.** Các số dưới đây thuộc lần đo riêng của M4 trên bộ dữ liệu mô phỏng trước tích hợp. Kết quả chạy lại với dữ liệu liên mảng nằm trong [bảng đo tổng kết](nop/KetQua_VD1_VD5.csv).

## 1. Vấn đề

Một PT đổi chi nhánh giữa tháng. Nếu tính hoa hồng bằng `nhan_vien.ma_cn_hien_tai`, mọi buổi cũ bị tính theo chi nhánh mới, và PT đã nghỉ việc bị mất buổi vì cột này là NULL.

Đo tháng 06/2026, với `ma_cn_hien_tai` tại cuối kỳ mô phỏng (31/10/2026):

| Chỉ số | Giá trị |
|---|---:|
| Buổi đủ điều kiện tính hoa hồng | 7.103 |
| Buổi bị gán sai chi nhánh | 3.557 (50,1%) |
| Trong đó bị mất do PT đã nghỉ | 425 |
| HLV bị ảnh hưởng | 27 |
| Tổng hoa hồng đúng | 708.190.000 đ |
| Tổng hoa hồng theo cách cũ | 669.050.000 đ |
| Tổng chênh lệch tuyệt đối theo từng buổi | 80.820.000 đ |

Tỷ lệ sai phụ thuộc số lượt điều chuyển trong dữ liệu mô phỏng (106 lượt của HLV trong 12 tháng, nằm trong mức 5–15 lượt mỗi tháng của báo cáo GĐ1).

## 2. Giải pháp

**Lược đồ.** `lich_su_cong_tac` lưu từng giai đoạn `[tu_ngay, den_ngay)`. `ma_cn_hien_tai` chỉ là cột dẫn xuất cho tra cứu nhanh QT-F02.

| Đối tượng | Vai trò |
|---|---|
| `ux_lsct_nv_dang_mo` (UNIQUE lọc) | RB-Q01, mỗi nhân viên tối đa một giai đoạn đang mở |
| `trg_lsct_chong_chong_lan` | RB-Q02 chống chồng khoảng; RB-Q12 đồng bộ `ma_cn_hien_tai` |
| `tvf_nv_chi_nhanh_tai_thoi_diem` | RB-Q05, tra một người tại ngày T. Inline TVF nên được gộp vào kế hoạch của câu gọi |
| `sp_dieu_chuyen_nv`, `sp_nghi_viec_nv`, `sp_tao_nhan_vien` | RB-Q03, RB-Q16, RB-Q19 trong một giao dịch, có TRY/CATCH |
| `sp_tinh_hoa_hong_pt` | PT-RB19, hoa hồng theo chi nhánh công tác tại ngày dạy |

**Viết lại truy vấn báo cáo.** Cách tự nhiên là với mỗi buổi dạy, tìm giai đoạn chứa ngày dạy (`CROSS APPLY`). Một tháng có khoảng 7.800 buổi nên có khoảng 7.800 lần seek. Truy vấn được đảo chiều: đi từ vài chục giai đoạn của HLV giao với kỳ, mỗi giai đoạn seek một khoảng thời gian trên `buoi_day_pt`. RB-Q02 bảo đảm mỗi buổi khớp đúng một giai đoạn. Hai cách cho kết quả trùng khít trên cả 7.103 buổi, kiểm tra bằng `EXCEPT` hai chiều.

**Chỉ mục.**

| Chỉ mục | Khóa | INCLUDE | Dung lượng |
|---|---|---|---:|
| `ix_buoi_day_pt_hlv_tg` (PT-KT08) | `ma_nv, thoi_gian_bd_thuc_te` | `ma_cn, ket_qua` | 4.296 KB |
| `ix_lsct_nv_khoang` | `ma_nv, tu_ngay DESC` | `ma_cn, den_ngay, chuc_vu` | 48 KB |
| `ix_nktk_sp_cn_tg` | `ma_sp, ma_cn, thoi_gian_gd` | `loai_gd, so_luong_thay_doi, don_gia, ma_hd` | 5.544 KB |
| `ix_nktk_xuat_ban_tg` (lọc `xuat_ban`, `hoan_huy`) | `thoi_gian_gd` | `ma_cn, ma_sp, so_luong_thay_doi, don_gia` | 3.528 KB |
| `ix_nhan_vien_cn_hien_tai` (lọc) | `ma_cn_hien_tai` | `ho_ten, chuc_vu, sdt` | 40 KB |
| `ix_ton_kho_cn` | `ma_cn` | `so_luong, muc_canh_bao` | 40 KB |

`nhat_ky_ton_kho` không phân vùng: mức tăng thật 8.000–15.000 dòng mỗi tháng, chỉ mục đã đủ thu hẹp theo kỳ.

## 3. Kết quả đo

Điều kiện: SQL Server 2025 Express, RAM 8 GB (lúc đo còn trống dưới 1 GB). Mỗi truy vấn đo 5 lần, cold cache, lấy trung vị thời gian. `buoi_day_pt` 84.284 dòng, `nhat_ky_ton_kho` 77.626 dòng, `lich_su_cong_tac` 532 dòng. Số liệu gốc ở `sql/ket_qua/mang_quan/`, plan mở bằng SSMS ở thư mục `plan/`.

> Bảng dưới là lần đo trước; lần đo lại ngày 30/11 dùng trong báo cáo M4 và Bảng 13 của báo cáo tổng kết chuẩn mẫu là QM03 30→2, QM04 38→9, QM07B 71→48, QM08 59→37 ms.

| Mã | Truy vấn | TRƯỚC ms | SAU ms | TRƯỚC reads | SAU reads | Giảm reads |
|---|---|---:|---:|---:|---:|---:|
| QM01 | Tồn kho một chi nhánh | 3 | 2 | 8 | 5 | 37,5% |
| QM02 | Nhân sự đang làm tại chi nhánh | 1 | 1 | 8 | 2 | 75,0% |
| QM03 | Thẻ kho một sản phẩm trong tháng | 33 | 1 | 837 | 5 | 99,4% |
| QM04 | Top 10 bán chạy trong tháng | 40 | 9 | 939 | 43 | 95,4% |
| QM05 | Doanh thu hàng hóa trong quý, optimizer tự chọn | 86 | 88 | 837 | 693 | 17,2% |
| QM05H | Như QM05, ép chỉ mục lọc | 86 | 48 | 837 | 112 | 86,6% |
| QM06 | Một PT thuộc chi nhánh nào tại ngày T | 1 | 1 | 4 | 2 | 50,0% |
| QM07A | Hoa hồng theo cách cũ, **kết quả sai** | 58 | 55 | 769 | 565 | 26,5% |
| QM07B | Hoa hồng đúng, đi từ giai đoạn công tác | 75 | 43 | 768 | 240 | 68,8% |
| QM07C | Hoa hồng đúng, CROSS APPLY từng buổi | 219 | 128 | 29.195 | 14.767 | 49,4% |
| QM08 | Đối soát buổi lệch chi nhánh | 65 | 36 | 766 | 238 | 68,9% |

## 4. Giải thích

**QM03, QM04.** Trước khi có chỉ mục, cả hai quét toàn bộ cụm `nhat_ky_ton_kho` (837 trang). Sau đó đọc đúng khoảng cần tìm, và chỉ mục đã bao phủ các cột nên không có Key Lookup.

**QM07.** Từ cách viết `CROSS APPLY` chưa có chỉ mục (29.195 reads) sang cách đảo chiều có chỉ mục (240 reads) giảm 99,2%, thời gian từ 219 ms xuống 43 ms. Riêng việc thêm chỉ mục vào cách `CROSS APPLY` chỉ giảm 49,4%, vì số lần seek vẫn bằng số buổi dạy. Cải thiện chính đến từ việc viết lại truy vấn. Trên cùng cách viết đảo chiều, chỉ mục giảm từ 768 xuống 240 reads.

**QM07A nhanh không có nghĩa là đúng.** Lỗi của VĐ5 là lỗi đúng đắn trước khi là lỗi hiệu năng.

**QM05.** Optimizer dừng sớm với lý do `GoodEnoughPlanFound` và chọn quét toàn bộ `ix_nktk_sp_cn_tg`, thời gian không cải thiện. Ép chỉ mục lọc đưa về Index Seek, 112 reads. Báo cáo này chỉ chạy 1–2 lần mỗi tháng nên hint là đánh đổi chấp nhận được, nhưng hint sẽ làm truy vấn lỗi nếu chỉ mục bị xóa.

**QM01, QM02, QM06.** Bảng quá nhỏ (720, 300, 532 dòng) nên chênh lệch chỉ vài trang và không đáng kể về thời gian. `ix_ton_kho_cn` có `so_luong` trong INCLUDE nên mỗi lần bán phải cập nhật thêm chỉ mục này; có thể bỏ nếu nhóm muốn giảm chi phí ghi.

**Đánh đổi.** Sáu chỉ mục chiếm khoảng 13,4 MB. Chi phí ghi chưa được đo. Theo tần suất ở GĐ1 (150–400 buổi dạy và 200–400 dòng xuất kho mỗi ngày), số lần ghi thêm vào chỉ mục là nhỏ.

**Về thời gian đo.** Máy thiếu RAM trong lúc đo, thời gian của cùng một truy vấn dao động giữa các đợt (QM03 TRƯỚC đo được 12 ms và 33 ms ở hai đợt). Vì vậy logical reads là chỉ số chính.

## 5. Kiểm thử nghiệp vụ

`sql/07_kiem_thu_nghiep_vu.sql` hiện đạt 25/25 ca, gồm kịch bản ở mục 2.4.6 báo cáo GĐ1. Buổi ngày 10 tính cho chi nhánh cũ, buổi ngày 20 tính cho chi nhánh mới. Điều chuyển bị từ chối khi còn lịch PT `da_dat` và giai đoạn cũ giữ nguyên. Bộ ca hiện tại còn kiểm khóa ngoại ghép của nhật ký, phiếu điều chuyển, kiểm kê và chứng từ xuất bán.

`tools/test_ban_dong_thoi.sh` (K8, hai quầy cùng bán món cuối) đạt 10/10 vòng: đúng một phiên thành công, tồn về 0, một dòng nhật ký.

`sql/99_kiem_tra_toan_ven.sql`: lúc đo M4 (30/11) toàn bộ 12 phép kiểm có 0 lỗi; bản tích hợp có 23 phép kiểm, đều trả 0 lỗi.
