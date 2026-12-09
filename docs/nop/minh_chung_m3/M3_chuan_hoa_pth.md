# Mục 5 (phần M3): phụ thuộc hàm, khóa và dạng chuẩn

Nguồn: `sql/00_tao_csdl_tong.sql`, `sql/20_m3_hoa_don.sql`. Viết cho 8 bảng M3; các bảng M1, M2, M4 do thành viên khác phụ trách.
Quy ước: `→` là phụ thuộc hàm; khóa dự tuyển (KDT) gồm khóa chính và các ràng buộc UNIQUE.

## 1. Bảng rà soát

| Bảng | Khóa chính | Khóa dự tuyển khác | Phụ thuộc hàm (toàn bộ) | Dạng chuẩn |
|---|---|---|---|---|
| `hoa_don` | `ma_hd` | không | `ma_hd → ngay_lap, ma_hv, ma_cn, ma_nv, tong_tien, giam_gia, tong_thanh_toan, trang_thai, ly_do_huy, thoi_gian_huy` | BCNF (vế trái là khóa) |
| `chi_tiet_hoa_don` | `ma_cthd` | `(ma_hd, stt)` | `ma_cthd → mọi cột`; `(ma_hd, stt) → ma_cthd`; `(so_luong, don_gia) → thanh_tien` (xem 2.2) | Đạt 2NF; vi phạm 3NF/BCNF có chủ đích do cột dẫn xuất `thanh_tien` (xem 2.2) |
| `thanh_toan` | `ma_thanh_toan` | `ma_giao_dich_ngoai` (khi khác NULL) | `ma_thanh_toan → ma_hd, hinh_thuc, so_tien, thoi_gian_thanh_toan, trang_thai, ma_giao_dich_ngoai`; `ma_giao_dich_ngoai → ma_thanh_toan` | BCNF |
| `hang_thanh_vien` | `ma_hang` | `ten_hang`, `nguong_chi_tieu_tu` | `ma_hang ↔ ten_hang ↔ nguong_chi_tieu_tu` | BCNF (ba cột đều là khóa dự tuyển) |
| `lich_su_diem` | `ma_ls_diem` | `(ma_hd, ly_do)` | `ma_ls_diem → ma_hv, ma_hd, diem_thay_doi, ly_do, thoi_gian`; `(ma_hd, ly_do) → ma_ls_diem` | BCNF |
| `loyalty_hoi_vien` | `ma_hv` | không | `ma_hv → tong_chi_tieu_12t, diem_tich_luy, ma_hang, thoi_gian_cap_nhat` | BCNF; chứa dữ liệu dẫn xuất (xem 2.3) |
| `doanh_thu_ngay` | `(ma_cn, ngay_doanh_thu, loai_dich_vu)` | không | `(ma_cn, ngay_doanh_thu, loai_dich_vu) → tong_doanh_thu, so_hoa_don` | BCNF; bảng tổng hợp (xem 2.4) |
| `loyalty_job` | `ten_job` | không | `ten_job → xu_ly_den_ngay` | BCNF |

7/8 bảng đạt BCNF vì vế trái của mọi phụ thuộc hàm đều là khóa dự tuyển (nên cũng đạt 3NF). Ngoại lệ duy nhất là `chi_tiet_hoa_don` do cột dẫn xuất `thanh_tien`, được giữ có chủ đích và bảo vệ bằng `CHECK`. Các bảng `hoa_don`, `loyalty_hoi_vien`, `doanh_thu_ngay` chứa dữ liệu dẫn xuất ở mức giá trị (không tạo phụ thuộc hàm vi phạm trong chính bảng) nhưng vẫn được nêu ở mục 2 vì là chủ đích tối ưu.

## 2. Chỗ phi chuẩn hóa có chủ đích

### 2.1 `hoa_don.tong_tien`, `tong_thanh_toan`
`tong_tien` bằng tổng `thanh_tien` các dòng chi tiết; `tong_thanh_toan = tong_tien - giam_gia` (ràng buộc `HD_CK02`). Hai cột này là dữ liệu dẫn xuất nhưng được giữ để truy vấn chi tiêu hội viên (VĐ4) và đối soát thanh toán không phải cộng lại chi tiết mỗi lần. Tính nhất quán được bảo vệ bằng `CHECK` và các thủ tục `sp_tao_hoa_don`, `sp_thanh_toan`, `sp_huy_hoa_don`.

### 2.2 `chi_tiet_hoa_don.thanh_tien`
`thanh_tien = so_luong * don_gia` (ràng buộc `HD_CK08`). Cột dẫn xuất, giữ để cộng nhanh và để `don_gia` lưu giá tại thời điểm bán (giá gói có thể đổi sau đó, nên `don_gia` không thể suy từ bảng giá hiện tại). Đây là phụ thuộc hàm `(so_luong, don_gia) → thanh_tien` mà vế trái không phải khóa, nên bảng vi phạm 3NF/BCNF; chấp nhận vì ràng buộc `CHECK` giữ nhất quán.

### 2.3 `loyalty_hoi_vien` (bảng tổng hợp hạng và điểm, VĐ4)
`tong_chi_tieu_12t`, `diem_tich_luy`, `ma_hang` đều tính được từ `hoa_don`, `lich_su_diem` và `hang_thanh_vien`. Giữ lại để tra hạng bằng một lần đọc khóa (7 trang thay cho 1.677 trang, xem `ket_qua_plan.md`). Đồng bộ bằng `sp_thanh_toan`/`sp_huy_hoa_don` (tích và hoàn ngay trong giao dịch) và job `sp_lam_moi_loyalty` hằng ngày để đẩy các hóa đơn trôi ra khỏi cửa sổ 12 tháng. `ma_hang → nguong_chi_tieu_tu` đã nằm ở bảng `hang_thanh_vien`, nên không lặp ngưỡng trong bảng này.

### 2.4 `doanh_thu_ngay` (bảng tổng hợp doanh thu, VĐ3)
`tong_doanh_thu` và `so_hoa_don` tính được từ `hoa_don` + `chi_tiet_hoa_don` (qua `tvf_tien_dong_hoa_don`, phân bổ giảm giá theo phần dư lớn nhất). Giữ để báo cáo doanh thu chi nhánh theo tháng chỉ đọc 5 trang thay cho 9.885 trang. `sp_cong_doanh_thu` cộng/trừ trong cùng giao dịch thanh toán và hủy, có khóa `sp_getapplock` theo (chi nhánh, ngày) để tránh cập nhật chồng nhau.

### 2.5 `hoa_don.ma_cn` và `lich_su_diem.ma_hv`
`ma_cn` lưu thẳng trên hóa đơn (không suy từ hội viên) vì hội viên có thể đổi chi nhánh còn hóa đơn lịch sử phải giữ chi nhánh lúc lập. `lich_su_diem.ma_hv` có thể suy từ `hoa_don.ma_hv` khi `ma_hd` khác NULL, nhưng dòng `dieu_chinh_tay` không có hóa đơn nên cột này cần giữ.
