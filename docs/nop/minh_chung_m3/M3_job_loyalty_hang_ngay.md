# Job làm mới loyalty hằng ngày (`loyalty_hang_ngay`)

## Mục đích
Hạng thành viên dựa trên chi tiêu 12 tháng gần nhất. Khi thanh toán hoặc hủy, `sp_thanh_toan` và `sp_huy_hoa_don` cập nhật ngay `loyalty_hoi_vien`. Nhưng một hóa đơn cũ sẽ tự trôi ra khỏi cửa sổ 12 tháng mà không có giao dịch nào xảy ra, nên cần một tác vụ chạy định kỳ tính lại chi tiêu, điểm và hạng cho mọi hội viên.

## Thủ tục
`EXEC dbo.sp_lam_moi_loyalty;` (không tham số = toàn bộ hội viên; truyền `@ma_hv` để làm mới một hội viên).
Với mỗi hội viên, trong một giao dịch:
1. khóa dòng hội viên (`UPDLOCK, ROWLOCK`), cùng thứ tự khóa với thanh toán/hủy để không bế tắc;
2. `tong_chi_tieu_12t` = tổng `tong_thanh_toan` của hóa đơn `da_thanh_toan` có `ngay_lap` trong (hôm nay − 12 tháng, hôm nay];
3. `diem_tich_luy` = tổng `diem_thay_doi` trong `lich_su_diem`;
4. `ma_hang` = hạng có `nguong_chi_tieu_tu` lớn nhất mà không vượt quá chi tiêu;
5. cập nhật (hoặc thêm) dòng `loyalty_hoi_vien`.
Chạy toàn bộ xong thì ghi `loyalty_job('loyalty_hang_ngay').xu_ly_den_ngay = hôm nay`.

## Lịch chạy
SQL Server Express không có SQL Server Agent (Object Explorer ghi "Agent XPs disabled"), nên dùng Windows Task Scheduler gọi `sqlcmd`, chạy 00:05 mỗi ngày (sau nửa đêm để cửa sổ 12 tháng đã sang ngày mới):

```
schtasks /Create /TN "FitLifeHub_LoyaltyHangNgay" /SC DAILY /ST 00:05 ^
  /TR "sqlcmd -S localhost -d FitLifeHub -E -b -Q \"EXEC dbo.sp_lam_moi_loyalty\""
```
Bản Standard/Enterprise thì tạo SQL Server Agent job một bước T-SQL `EXEC dbo.sp_lam_moi_loyalty;` với lịch hằng ngày 00:05.

## Kiểm tra và xử lý lỗi
- Theo dõi `SELECT * FROM dbo.loyalty_job;`: `xu_ly_den_ngay` phải bằng ngày hôm nay sau lần chạy.
- Nếu máy tắt lúc 00:05, bật "Run task as soon as possible after a scheduled start is missed"; thủ tục chạy lại an toàn (idempotent) vì luôn tính lại từ dữ liệu gốc.
- Nếu một hội viên lỗi, giao dịch quay lui toàn bộ (`XACT_ABORT ON`) và `xu_ly_den_ngay` không bị đổi, nên lỗi lộ ra khi đối chiếu bảng job.
