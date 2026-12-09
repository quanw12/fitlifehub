# Đoạn báo cáo VĐ3, VĐ4 (M3) và tự đánh giá cá nhân

Ảnh minh chứng nằm trong `docs/minh_chung_m3/anh/` (mỗi khối có `_plan.png` và `_messages.png`).
Số liệu: một lượt đo, cache nóng, `FitLifeHub_Demo`. Số trang ổn định; ms chỉ tham khảo.

## VĐ3. Báo cáo lấp đầy và doanh thu
**Lấp đầy (ảnh `vd3_lapday_truoc_*`, `vd3_lapday_sau_*`).** Trước tối ưu, `sp_lap_day` quét bảng `check_in` 3.362 trang, vì chỉ có clustered index theo thời gian. Sau khi có chỉ mục theo cửa–thời gian và phân vùng theo tháng, chỉ đọc 360 trang (giảm khoảng 9 lần). Tổng logical reads gần như bằng nhau (205.721 và 202.719) vì cả hai đều quét `seed.so` 202.355 trang để sinh khung giờ; cải thiện chỉ nằm ở bảng `check_in`.

**Doanh thu (ảnh `vd3_doanhthu_*`).** Trước, tính doanh thu CN01 tháng 10 phải đọc 405 hóa đơn, mỗi hóa đơn nối chi tiết và gói (`tvf_tien_dong_hoa_don`): 9.885 trang, plan có Table Spool và Sort. Sau, đọc bảng tổng hợp `doanh_thu_ngay` bằng một Clustered Index Seek: 5 trang. Đổi lại, mỗi thanh toán/hủy phải cập nhật bảng tổng hợp; việc này nằm trong cùng giao dịch và được khóa theo (chi nhánh, ngày).

## VĐ4. Hạng và điểm hội viên
(ảnh `vd4_truoc_*`, `vd4_sau_*`). Trước, với 500 hội viên mẫu, mỗi người phải tính chi tiêu 12 tháng từ `hoa_don` (431 trang), điểm từ `lich_su_diem` (244 trang) và tra `hang_thanh_vien` (1.000 trang, do 500 lần tìm): tổng 1.677 trang, plan có hai Index Scan và hai Hash Match. Sau, tra thẳng `loyalty_hoi_vien` (5 trang), plan chỉ còn Clustered Index Scan một bảng nhỏ và Merge Join với mẫu. Kết quả hai cách khớp từng dòng (500 dòng). Bảng được giữ đúng bởi `sp_thanh_toan`, `sp_huy_hoa_don` và job hằng ngày (xem `M3_job_loyalty_hang_ngay.md`).

## Truy vấn thống kê (ảnh `tk1`–`tk4`)
- TK1 hội viên sắp hết hạn: dữ liệu mẫu kết thúc 31/10/2026 nên mốc "hôm nay" được neo ở đó và danh sách chỉ gồm hội viên sắp hết hạn trong 7 ngày. Nhánh "lâu chưa quay lại hơn 24 ngày" ra 0 dòng vì dữ liệu check-in chỉ có tháng 10/2026, ai cũng vừa vào gần ngày kết thúc.
- TK2 phân bổ hạng: Silver 2.542 (42,35%), Gold 3.165 (52,73%), Platinum 295 (4,92%).
- TK3 top gói theo doanh thu 6 tháng: chỉ có 3 gói PT bán trong dữ liệu mẫu; đứng đầu là GOI08 (PT 36 buổi) 21,62 tỷ.
- TK4 doanh thu 12 chi nhánh tháng 10/2026: cao nhất CN07 (8,95%), thấp nhất CN09 (7,37%); chênh lệch nhỏ vì dữ liệu sinh đều.

## Kiểm thử liên mạng (VĐ2)
Ảnh `vd2_kiem_thu_lien_mang.png`. `tools/kiem_thu_lien_mang.py --server localhost --database FitLifeHub_Demo`: 6/6 đạt, gồm: từ chối thu vượt và hai thanh toán đồng thời không mất điểm/chi tiêu; hủy hóa đơn hỗn hợp hoàn kho và điểm đúng một lần.

## Tự đánh giá cá nhân (Thanh, M3)  [điền/sửa theo thực tế]
- Đóng góp: thiết kế và cài đặt hóa đơn, chi tiết hóa đơn, thanh toán, điểm và hạng, doanh thu tổng hợp; `sp_thanh_toan`, `sp_huy_hoa_don`, `sp_lam_moi_loyalty`; minh chứng plan trước/sau (16 ảnh), 4 truy vấn thống kê, bảng phụ thuộc hàm M3, mô tả job loyalty, bổ sung khối M3 vào ERD chung.
- Kết quả đo: VĐ3 doanh thu 9.885 → 5 trang; VĐ4 1.677 → 7 trang; VĐ2 đạt 6/6 (ảnh `vd2_kiem_thu_lien_mang.png`).
- Hạn chế: số đo là một lượt; dữ liệu check-in chỉ có tháng 10 nên một nhánh TK1 rỗng; ERD M3 cần đối chiếu với ERD chung của nhóm.
