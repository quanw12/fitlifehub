# Lược đồ logic tích hợp

Các khóa và ràng buộc có thể kiểm lại trong DDL. DDL khai báo 46 FK trên 27 bảng dbo. Riêng tham chiếu logic dong_goi → goi_chi_nhanh không có FK trực tiếp: sp_tao_hoa_don kiểm khi lập dòng và CSDL chặn ở bước kích hoạt (HV_FK_dk_goi_cn, trg_dang_ky_dung_chung_tu). Các quy tắc khác không biểu diễn được bằng FK được thi hành bằng trigger hoặc stored procedure như ghi ở từng dòng.

| Quan hệ | Khóa và ràng buộc |
|---|---|
| Gói và chi nhánh | `goi_dich_vu.ma_dv` tham chiếu dịch vụ. `goi_chi_nhanh` có PK `(ma_cn, ma_goi)` và lưu `gia_ban`, `dang_ban` theo cặp. Hai FK ghép bảo đảm gói thuộc dịch vụ và chi nhánh cung cấp dịch vụ đó. `chi_nhanh_dich_vu.ngay_bat_dau` ghi ngày bắt đầu cung cấp, có thể để trống khi chưa có mốc cho bản ghi cũ. |
| Đăng ký và lượt vào | `dang_ky_goi.ma_cthd` duy nhất, liên kết dòng gói đã thanh toán. FK `(ma_cn, ma_goi)` tham chiếu gói tại chi nhánh. Trigger kiểm hội viên, chi nhánh, gói và quyền lợi khớp hóa đơn. Cửa xác định chi nhánh của lượt check-in. |
| Khung PT | `khung_pt.ma_khung` định danh khung, duy nhất theo HLV, ngày và giờ bắt đầu. Giờ kết thúc suy từ giờ bắt đầu cộng 60 phút. Trigger kiểm khung mở đúng giờ chi nhánh và giai đoạn công tác. Khi HLV điều chuyển hoặc nghỉ việc, khung tương lai chưa được đặt ở chi nhánh cũ được đóng. |
| Lịch hẹn và kết quả | `lich_hen_pt` tham chiếu khung bằng FK ghép để HLV, chi nhánh và thời gian lưu cùng lịch luôn khớp. Chỉ mục lọc bảo đảm một lịch đang đặt mỗi khung; trigger kiểm lễ tân đặt hộ và quyền lợi gói cho lịch đang đặt. `buoi_day_pt.ma_lich` duy nhất. `danh_gia_hlv.ma_hv` lưu hội viên gửi đánh giá và được đối chiếu với người đứng tên đăng ký cùng kết quả hoàn thành. |
| Chi tiết hóa đơn | Khóa thay thế `ma_cthd`, khóa dự tuyển `(ma_hd, stt)`. Cột `loai_dong` và CHECK thi hành chuyên biệt hóa loại trừ giữa dòng gói và dòng sản phẩm. Đơn giá gói lấy giá tại chi nhánh lúc lập hóa đơn và được lưu trên dòng. |
| Tồn kho | `(ma_sp, ma_cn)` là PK của tồn và FK ghép ở nhật ký. Số tồn lưu để kiểm nhanh và đối soát theo tổng biến động. Một chứng từ xuất/hoàn dùng chi nhánh và nhân viên của chính hóa đơn; phép kiểm toàn vẹn còn so tổng số lượng xuất/hoàn với dòng sản phẩm theo từng hóa đơn. |
| Nhân sự | `lich_su_cong_tac` có PK `ma_ls`, khóa dự tuyển `(ma_nv, tu_ngay)`. Trigger chống chồng khoảng và lưu lại chi nhánh hiện tại để tra nhanh. |
| Hạng và doanh thu | `loyalty_hoi_vien` lưu kết quả tính từ hóa đơn và lịch sử điểm. `doanh_thu_ngay` có PK `(ma_cn, ngay_doanh_thu, loai_dich_vu)`. Các thủ tục đồng bộ cùng giao dịch thanh toán và hủy. |

Ở mức logic, quan hệ kết hợp dùng khóa ghép để ngăn hai bản ghi cho cùng cặp. Trong SQL, `goi_chi_nhanh.ma_dv` phụ thuộc vào mã gói và giúp kiểm hai FK ghép. HLV, chi nhánh và giờ trong lịch hẹn phụ thuộc vào mã khung, dù một khung có thể có nhiều lịch hủy. Hai cấu trúc giữ các cột lặp có kiểm soát để cưỡng chế ràng buộc và dùng được các truy vấn hiện có. FK ghép giữ các giá trị này đồng bộ.

Nguồn SQL theo [thứ tự dựng](THU_TU_SINH_DU_LIEU.md). Xem [ERD quan niệm](nop/ERD_FitLifeHub_HieuChinh.pdf) và [các phép đối soát](../sql/99_kiem_tra_toan_ven.sql).
