# Chương vật lý và cài đặt: mảng Hóa đơn, Thanh toán, Loyalty

Người thực hiện: Trần Minh Thanh. Phần này để ghép vào báo cáo cuối.

## 1. Điều kiện đo và kết quả trước/sau

CSDL `FitLifeHub_Demo` trên SQL Server default instance (`localhost`), dựng đầy đủ bằng `tools/khoi_tao.ps1`. ODBC Driver 17, Windows 11. Ảnh chụp từ SSMS 21 với Actual Execution Plan và `SET STATISTICS IO, TIME ON`, một lượt đo, cache nóng. Truy vấn và baseline lấy nguyên từ `tools/do_tong_ket.py` (VĐ3 lấp đầy dùng định nghĩa gốc của `sp_lap_day` trong `sql/10`, không phải bản tối ưu); chạy lại bằng [sql/17_plan_truoc_sau_m3.sql](../sql/17_plan_truoc_sau_m3.sql). File plan mở được bằng SSMS nằm trong `sql/ket_qua/mang_thanh/plan/` (tiền tố `SSMS_`).

| Vấn đề | Trước | Sau | Ghi chú |
|---|---|---|---|
| VĐ1 quyền vào, `dang_ky_goi` | 133 trang, Clustered Index Scan | 2 trang, Index Seek (`ix_dk_check_in`) | 1 ms so với 0 ms |
| VĐ3 lấp đầy, `sp_lap_day` CN01 tháng 10 | 991.577 trang (Worktable 964.648, `#log_before` 26.904) | 202.718 trang (`seed.so` 202.355, `check_in` 359) | 2.513 ms so với 377 ms; trung vị 5 lượt 2.047 so với 255 ms (`DO_TONG_KET.csv`) |
| VĐ3 doanh thu CN01 tháng 10 | 9.885 trang (`hoa_don` 1.684, `chi_tiet_hoa_don` 2.774, `goi_dich_vu` 1.152, worktable 4.275) | 5 trang (`doanh_thu_ngay`) | 26 ms so với 0 ms |
| VĐ4 hạng và điểm, 500 hội viên | 1.677 trang (`hang_thanh_vien` 1.000, `hoa_don` 431, `lich_su_diem` 244) | 7 trang (`loyalty_hoi_vien` 5) | 76 ms so với 1 ms |

Ảnh minh chứng (21 ảnh) nằm trong [FitLifeHub_MinhChung_M3_Thanh.zip](nop/FitLifeHub_MinhChung_M3_Thanh.zip); danh mục ảnh ở `README.md` trong gói.

## 2. Giải thích từng vấn đề

**VĐ1.** Truy vấn kiểm quyền vào được chạy hai lần: ép `WITH (INDEX(0))` (quét clustered index của `dang_ky_goi`) và ép `WITH (INDEX(ix_dk_check_in))`. Trước đọc 133 trang vì phải quét cả bảng đăng ký; sau chỉ 2 trang vì chỉ mục khóa `(ma_hv, ma_cn, trang_thai, ngay_het_han)` cho phép tìm thẳng theo hội viên, chi nhánh và trạng thái. Ảnh: `vd1_truoc_*`, `vd1_sau_*`.

**VĐ3 lấp đầy.** Baseline là định nghĩa gốc của `sp_lap_day` (`sql/10`) chạy trên bản sao `#log_before` chỉ có clustered index theo thời gian, giống cách `tools/do_tong_ket.py` dựng đối chứng. Bản sau là `dbo.sp_lap_day` đã tối ưu (`sql/14`) trên `check_in` có chỉ mục `ix_check_in_cua_gio` và phân vùng theo tháng. Trước đọc 991.577 trang, phần lớn nằm ở Worktable (964.648 trang) vì thủ tục gốc nối từng khung giờ với các lượt vào, cộng 26.904 trang đọc `#log_before`; chạy 2.513 ms. Sau đọc 202.718 trang, trong đó `seed.so` (bảng sinh khung giờ) chiếm 202.355 trang còn `check_in` chỉ 359 trang; chạy 377 ms. Cải thiện đến từ cả hai thay đổi: thủ tục viết lại để tách từng lượt vào thành các khung giờ, và chỉ mục theo cửa–thời gian. Ảnh chụp một lượt cho kết quả cùng hướng với trung vị 5 lượt của `do_tong_ket.py` (2.047 → 255 ms). Ảnh: `vd3_lapday_*`.

**VĐ3 doanh thu.** Trước, `hoa_don` nối `CROSS APPLY tvf_tien_dong_hoa_don` phải tính lại từng hóa đơn của CN01 (405 hóa đơn, mỗi hóa đơn đọc `chi_tiet_hoa_don` và `goi_dich_vu`), tổng 9.885 trang; plan có Table Spool và Sort. Sau chỉ đọc 5 trang trong bảng tổng hợp `doanh_thu_ngay` bằng một Clustered Index Seek, rẻ hơn gần 2.000 lần. Đổi lại, mỗi thanh toán hoặc hủy phải cập nhật bảng tổng hợp; việc này nằm trong cùng giao dịch và được khóa theo (chi nhánh, ngày). Ảnh: `vd3_doanhthu_*`.

**VĐ4.** Trước, mỗi hội viên trong mẫu 500 phải tính chi tiêu 12 tháng từ `hoa_don` (431 trang) và điểm từ `lich_su_diem` (244 trang), rồi tra `hang_thanh_vien` (1.000 trang do 500 lần tìm): tổng 1.677 trang, plan có hai Index Scan và hai Hash Match. Sau chỉ tra khóa trong `loyalty_hoi_vien` (5 trang). Kết quả hai cách khớp từng dòng (500 dòng). Bảng được giữ đúng bởi `sp_thanh_toan`, `sp_huy_hoa_don` và job hằng ngày (mục 4). Ảnh: `vd4_truoc_*`, `vd4_sau_*`.

**VĐ2.** `tools/kiem_thu_lien_mang.py --server localhost --database FitLifeHub_Demo`: 6/6 đạt, gồm từ chối thu vượt, hai thanh toán đồng thời không mất điểm hoặc chi tiêu, hủy hóa đơn hỗn hợp hoàn kho và điểm đúng một lần. Ảnh: `vd2_kiem_thu_lien_mang.png`.

## 3. Truy vấn thống kê

Script [sql/15_truy_van_thong_ke.sql](../sql/15_truy_van_thong_ke.sql), ảnh `tk1`–`tk4`.

- **TK1 hội viên sắp hết hạn.** Dữ liệu mẫu kết thúc 31/10/2026 nên mốc "hôm nay" được neo ở đó, và danh sách chỉ gồm hội viên sắp hết hạn trong 7 ngày. Nhánh "lâu chưa quay lại hơn 24 ngày" ra 0 dòng vì dữ liệu check-in chỉ có tháng 10/2026, ai cũng vừa vào gần ngày kết thúc.
- **TK2 phân bổ hạng.** Silver 2.542 (42,35%), Gold 3.165 (52,73%), Platinum 295 (4,92%). Số này lấy lúc chụp ảnh; chạy lại sau khi đổi dữ liệu có thể lệch vài hội viên.
- **TK3 top gói theo doanh thu 6 tháng.** Dữ liệu mẫu chỉ bán 3 gói PT; đứng đầu là GOI08 (PT 36 buổi) 21,62 tỷ.
- **TK4 doanh thu 12 chi nhánh tháng 10/2026.** Cao nhất CN07 (8,95%), thấp nhất CN09 (7,37%); chênh lệch nhỏ vì dữ liệu sinh đều.

## 4. Làm mới loyalty hằng ngày (job `loyalty_hang_ngay`)

Hạng thành viên dựa trên chi tiêu 12 tháng gần nhất. Khi thanh toán hoặc hủy, `sp_thanh_toan` và `sp_huy_hoa_don` cập nhật ngay `loyalty_hoi_vien`. Nhưng một hóa đơn cũ tự trôi ra khỏi cửa sổ 12 tháng mà không có giao dịch nào xảy ra, nên cần một tác vụ chạy định kỳ tính lại chi tiêu, điểm và hạng cho mọi hội viên.

`EXEC dbo.sp_lam_moi_loyalty;` (không tham số là toàn bộ hội viên; truyền `@ma_hv` để làm mới một hội viên). Với mỗi hội viên, trong một giao dịch:
1. khóa dòng hội viên (`UPDLOCK, ROWLOCK`), cùng thứ tự khóa với thanh toán và hủy để không bế tắc;
2. `tong_chi_tieu_12t` là tổng `tong_thanh_toan` của hóa đơn `da_thanh_toan` có `ngay_lap` trong (hôm nay − 12 tháng, hôm nay];
3. `diem_tich_luy` là tổng `diem_thay_doi` trong `lich_su_diem`;
4. `ma_hang` là hạng có `nguong_chi_tieu_tu` lớn nhất mà không vượt quá chi tiêu;
5. cập nhật (hoặc thêm) dòng `loyalty_hoi_vien`.

Chạy xong toàn bộ thì ghi `loyalty_job('loyalty_hang_ngay').xu_ly_den_ngay = hôm nay`.

**Lịch chạy.** SQL Server Express không có SQL Server Agent (Object Explorer ghi "Agent XPs disabled"), nên dùng Windows Task Scheduler gọi `sqlcmd`, chạy 00:05 mỗi ngày (sau nửa đêm để cửa sổ 12 tháng đã sang ngày mới):

```
schtasks /Create /TN "FitLifeHub_LoyaltyHangNgay" /SC DAILY /ST 00:05 ^
  /TR "sqlcmd -S localhost -d FitLifeHub -E -b -Q \"EXEC dbo.sp_lam_moi_loyalty\""
```
Bản Standard hoặc Enterprise thì tạo SQL Server Agent job một bước T-SQL `EXEC dbo.sp_lam_moi_loyalty;` với lịch hằng ngày 00:05. Khi demo có thể chạy thủ công.

**Kiểm tra và xử lý lỗi.**
- Theo dõi `SELECT * FROM dbo.loyalty_job;`: `xu_ly_den_ngay` phải bằng ngày hôm nay sau lần chạy.
- Nếu máy tắt lúc 00:05, bật "Run task as soon as possible after a scheduled start is missed"; thủ tục chạy lại an toàn (idempotent) vì luôn tính lại từ dữ liệu gốc, không trừ trùng.
- Nếu một hội viên lỗi, giao dịch quay lui toàn bộ (`XACT_ABORT ON`) và `xu_ly_den_ngay` không bị đổi, nên lỗi lộ ra khi đối chiếu bảng job.

## 5. Benchmark cache lạnh (mã QH01–QH04)

Script [sql/16_benchmark_m3_truoc.sql](../sql/16_benchmark_m3_truoc.sql) và [sql/16_benchmark_m3_sau.sql](../sql/16_benchmark_m3_sau.sql), kết quả trong `sql/ket_qua/mang_thanh/` (`TRUOC.csv`, `SAU.csv`, `SO_SANH.md`), tổng hợp trong [TONG_HOP_BENCHMARK_NHOM.md](TONG_HOP_BENCHMARK_NHOM.md). Cần quyền sysadmin vì công cụ xóa buffer pool, và `sqlcmd` trong PATH. Chạy trong thư mục gốc repo:

```
python tools\benchmark.py --server localhost --db FitLifeHub_Demo --nhan TRUOC --sql sql\16_benchmark_m3_truoc.sql --ra sql\ket_qua\mang_thanh
python tools\benchmark.py --server localhost --db FitLifeHub_Demo --nhan SAU --sql sql\16_benchmark_m3_sau.sql --ra sql\ket_qua\mang_thanh
python tools\benchmark.py --so-sanh sql\ket_qua\mang_thanh
python tools\tong_hop_benchmark.py
```

QH02 chỉ đo riêng phần đọc bảng `check_in` của báo cáo lấp đầy (cách ly chi phí đọc bảng), không phải cả thủ tục; cả thủ tục đo ở bảng mục 1. Số của `benchmark.py` lệch nhẹ so với số chụp trong SSMS: QH03 trước 7.457 trang so với 9.885, QH04 sau 13 trang so với 7, QH02 trước 3.916 so với 3.914. Chênh lệch QH04 do cách dựng mẫu: bản SSMS lấy 500 hội viên từ bảng tạm `#mau`, còn `sql/16` lấy bằng CTE `TOP (500)` từ `hoi_vien`, nên reads cộng thêm các trang của `hoi_vien`. Chênh lệch QH03 và QH02 chưa được kiểm tra riêng; hai bộ cũng khác nhau về cache (lạnh so với nóng) và số lượt đo (trung vị 5 lượt so với một lượt). Xu hướng không đổi: truy vấn trước đọc hàng nghìn trang, truy vấn sau chỉ vài chục trang. Báo cáo cần nêu số nào đến từ bộ đo nào, không trộn hai bộ trong cùng một bảng.

**Hai bộ số cho cùng bốn truy vấn trong báo cáo chính.** Bộ của nhóm ([KetQua_Plan_VD1_VD4.md](nop/KetQua_Plan_VD1_VD4.md), CSDL `FitLifeHub_PrPlan`) là trung vị 5 lần đo và là bảng số chính. Bộ trong chương này là một lượt đo trên máy của Thanh, dùng làm ảnh minh họa Messages (số trang từng bảng). Hai bộ khớp ở số trang VĐ1 (133 → 2), VĐ3 doanh thu (9.885 so với 9.884 → 3 hoặc 5) và VĐ4 (1.670 so với 1.677 → 7). VĐ3 lấp đầy lệch: bộ nhóm ghi 284.741 → 202.714 trang (17.410 → 449 ms), chương này ghi 991.577 → 202.718 trang (2.513 → 377 ms). Phần sau khớp nhau; phần trước lệch nhiều và chưa đối chiếu được nguyên nhân (có thể do cách `chup_plan_vd.py` cộng reads, ví dụ có tính Worktable hay không). Cần nêu rõ số nào của bộ đo nào khi đưa vào báo cáo.

**Đối chiếu với CSV của nhóm.** `sql/ket_qua/mang_thanh/DO_TONG_KET.csv` là kết quả `tools/do_tong_ket.py` trên máy này, so với [KetQua_VD1_VD5.csv](nop/KetQua_VD1_VD5.csv) của nhóm. Thời gian lệch do khác máy; số trang ổn định.

## 6. Quyết định thiết kế đã chốt

1. **Hạng thành viên.** Mức logic để `ma_hang` ở `hoi_vien` (mục 5.1); mức vật lý tách sang bảng `loyalty_hoi_vien` để tra hạng bằng một lần đọc khóa (VĐ4: 1.677 → 7 trang). Đã ghi ở mục 5.4 của báo cáo chính, không cần sửa ERD.
2. **Người lập hóa đơn.** `hoa_don.ma_nv` tham chiếu `nhan_vien`. Hệ thống không giới hạn người lập hóa đơn ở vai trò lễ tân, vì quản lý hoặc nhân viên bán hàng cũng có thể lập hóa đơn. Ràng buộc "chỉ lễ tân" chỉ áp dụng cho người đặt hộ lịch PT (trigger `trg_lich_pt_le_tan`, `sql/31_m2_toan_ven.sql`).

## 7. Dạng chuẩn

Bảng rà soát phụ thuộc hàm cho 27 quan hệ và bảng phi chuẩn hóa có chủ đích nằm trong [FitLifeHub_ChuanHoa_Muc5.docx](nop/FitLifeHub_ChuanHoa_Muc5.docx), kết luận khớp mục 5.2 của báo cáo chính (25 quan hệ BCNF, 2 quan hệ 2NF: `nhat_ky_ton_kho`, `lich_su_diem`).

## 8. Tự đánh giá cá nhân (Thanh, M3)

- Đóng góp: thiết kế và cài đặt hóa đơn, chi tiết hóa đơn, thanh toán, điểm và hạng, doanh thu tổng hợp; `sp_thanh_toan`, `sp_huy_hoa_don`, `sp_lam_moi_loyalty`; minh chứng plan trước/sau (16 ảnh), 4 truy vấn thống kê, bảng rà soát phụ thuộc hàm cho 27 quan hệ, số đo benchmark mảng M3 (QH01–QH04), mô tả job loyalty.
- Kết quả đo: VĐ3 doanh thu 9.885 → 5 trang; VĐ4 1.677 → 7 trang; VĐ2 đạt 6/6.
- Hạn chế: số đo SSMS là một lượt; dữ liệu check-in chỉ có tháng 10 nên một nhánh TK1 rỗng; khối ERD M3 do tôi thêm vào bản draw.io chỉ để đối chiếu, nhóm chốt không sửa ERD và ràng buộc thêm.
