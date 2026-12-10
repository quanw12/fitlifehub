# Chương vật lý và cài đặt: mảng Hóa đơn, Thanh toán, Loyalty

Người thực hiện: Trần Minh Thanh. Phần này để ghép vào báo cáo cuối.

## 1. Điều kiện đo và kết quả trước/sau

CSDL `FitLifeHub_Demo` trên SQL Server 2022 Developer Edition (16.0.1000.6), default instance (`localhost`), dựng đầy đủ bằng `tools/khoi_tao.ps1`. Bản Developer cho phép plan song song (máy đo chạy DOP 8), khác bộ số của nhóm đo trên SQL Server Express (chỉ chạy đơn luồng); xem mục 5. `sqlcmd` của ODBC Driver 17, các công cụ Python kết nối bằng ODBC Driver 18, Windows 11. Ảnh chụp từ SSMS 21 với Actual Execution Plan và `SET STATISTICS IO, TIME ON`, một lượt đo, cache nóng. Truy vấn và baseline lấy nguyên từ `tools/do_tong_ket.py` (VĐ3 lấp đầy dùng định nghĩa gốc của `sp_lap_day` trong `sql/10`, không phải bản tối ưu); chạy lại bằng [sql/17_plan_truoc_sau_m3.sql](../sql/17_plan_truoc_sau_m3.sql). File plan mở được bằng SSMS nằm trong `sql/ket_qua/mang_thanh/plan/` (tiền tố `SSMS_`).

| Vấn đề | Trước | Sau | Ghi chú |
|---|---|---|---|
| VĐ1 quyền vào, `dang_ky_goi` | 133 trang, Clustered Index Scan | 2 trang, Index Seek (`ix_dk_check_in`) |  |
| VĐ3 lấp đầy, `sp_lap_day` CN01 tháng 10 | 991.577 trang (Worktable 964.648, `#log_before` 26.904) | 202.718 trang (`seed.so` 202.355, `check_in` 359) | trung vị 5 lượt 2.047 so với 255 ms (`DO_TONG_KET.csv`) |
| VĐ3 doanh thu CN01 tháng 10 | 9.885 trang (`hoa_don` 1.684, `chi_tiet_hoa_don` 2.774, `goi_dich_vu` 1.152, worktable 4.275) | 5 trang (`doanh_thu_ngay`) |  |
| VĐ4 hạng và điểm, 500 hội viên | 1.677 trang (`hang_thanh_vien` 1.000, `hoa_don` 431, `lich_su_diem` 244) | 7 trang (`loyalty_hoi_vien` 5) |  |

Thời gian trong tab Messages của SSMS gồm cả chi phí dựng Actual Plan nên không dùng để so sánh; thời gian so sánh là trung vị 5 lượt: trên máy này dùng `DO_TONG_KET.csv` (cột Ghi chú), còn bộ chính của báo cáo là `docs/nop/KetQua_VD1_VD5.csv` (Bảng 11).

Ảnh minh chứng (21 ảnh) nằm trong [FitLifeHub_MinhChung_M3_Thanh.zip](nop/FitLifeHub_MinhChung_M3_Thanh.zip); danh mục ảnh ở `README.md` trong gói.

## 2. Giải thích từng vấn đề

**VĐ1.** Truy vấn kiểm quyền vào được chạy hai lần: ép `WITH (INDEX(0))` (quét clustered index của `dang_ky_goi`) và ép `WITH (INDEX(ix_dk_check_in))`. Trước đọc 133 trang vì phải quét cả bảng đăng ký; sau chỉ 2 trang vì chỉ mục khóa `(ma_hv, ma_cn, trang_thai, ngay_het_han)` cho phép tìm thẳng theo hội viên, chi nhánh và trạng thái. Ảnh: `vd1_truoc_*`, `vd1_sau_*`.

**VĐ3 lấp đầy.** Baseline là định nghĩa gốc của `sp_lap_day` (`sql/10`) chạy trên bản sao `#log_before` chỉ có clustered index theo thời gian, giống cách `tools/do_tong_ket.py` dựng đối chứng. Bản sau là `dbo.sp_lap_day` đã tối ưu (`sql/14`) trên `check_in` có chỉ mục `ix_check_in_cua_gio` và phân vùng theo tháng. Trước đọc 991.577 trang, phần lớn nằm ở Worktable (964.648 trang) vì thủ tục gốc nối từng khung giờ với các lượt vào qua Table Spool, cộng 26.904 trang đọc `#log_before`. Sau đọc 202.718 trang, trong đó `seed.so` (bảng sinh khung giờ) chiếm 202.355 trang còn `check_in` chỉ 359 trang. Cải thiện đến từ cả hai thay đổi: thủ tục viết lại để tách từng lượt vào thành các khung giờ, và chỉ mục theo cửa–thời gian. Ảnh chụp một lượt cho kết quả cùng hướng với trung vị 5 lượt của `do_tong_ket.py` (2.047 → 255 ms). Ảnh: `vd3_lapday_*`.

**VĐ3 doanh thu.** Trước, `hoa_don` nối `CROSS APPLY tvf_tien_dong_hoa_don` phải tính lại từng hóa đơn của CN01 (405 hóa đơn, mỗi hóa đơn đọc `chi_tiet_hoa_don` và `goi_dich_vu`), tổng 9.885 trang; plan có Table Spool và Sort. Sau chỉ đọc 5 trang trong bảng tổng hợp `doanh_thu_ngay` bằng một Clustered Index Seek, rẻ hơn gần 2.000 lần. Đổi lại, mỗi thanh toán hoặc hủy phải cập nhật bảng tổng hợp; việc này nằm trong cùng giao dịch và được khóa theo (chi nhánh, ngày). Ảnh: `vd3_doanhthu_*`.

**VĐ4.** Trước, mỗi hội viên trong mẫu 500 phải tính chi tiêu 12 tháng từ `hoa_don` (431 trang) và điểm từ `lich_su_diem` (244 trang), rồi tra `hang_thanh_vien` (1.000 trang do 500 lần tìm): tổng 1.677 trang, plan có hai Index Scan và hai Hash Match. Sau chỉ tra khóa trong `loyalty_hoi_vien` (5 trang). Kết quả hai cách khớp từng dòng (500 dòng) khi job loyalty đã chạy trong ngày đo, vì bản trước tính cửa sổ 12 tháng theo hôm nay còn bản sau đọc giá trị của lần làm mới gần nhất; `sql/16` và `sql/17` báo lỗi nếu `loyalty_job.xu_ly_den_ngay` cũ hơn hôm nay (lần đo 09/12/2026: job chạy cùng ngày, lệch 0/500 dòng). Bảng được giữ đúng bởi `sp_thanh_toan`, `sp_huy_hoa_don` và job hằng ngày (mục 4). Ảnh: `vd4_truoc_*`, `vd4_sau_*`.

**VĐ2.** `tools/kiem_thu_lien_mang.py --server localhost --database FitLifeHub_Demo`: 6/6 đạt, gồm từ chối thu vượt, hai thanh toán đồng thời không mất điểm hoặc chi tiêu, hủy hóa đơn hỗn hợp hoàn kho và điểm đúng một lần. Ảnh: `vd2_kiem_thu_lien_mang.png`.

## 3. Truy vấn thống kê

Script [sql/15_truy_van_thong_ke.sql](../sql/15_truy_van_thong_ke.sql), ảnh `tk1`–`tk4`.

- **TK1 hội viên cần liên hệ.** Mỗi cặp (hội viên, chi nhánh) một dòng, vì `sp_check_in` xét quyền vào cửa theo chi nhánh: hội viên còn gói dài hạn ở chi nhánh khác vẫn được nhắc gia hạn gói sắp hết ở chi nhánh này. Trong một chi nhánh, xét gói hết hạn muộn nhất, nên chỉ nhắc khi mọi gói tại đó đều hết hạn trong 7 ngày. Chỉ xét gói có thời hạn; vé lẻ như Spa hết hạn trong ngày nên không bị nhắc. Vắng mặt xét theo hội viên chứ không theo chi nhánh: lần vào gần nhất lấy ở mọi chi nhánh, nên người tập đều ở một chi nhánh không bị gọi vì ít ghé chi nhánh khác. Ngày vắng tính từ ngày muộn hơn giữa lần vào gần nhất và ngày bắt đầu sớm nhất trong các gói còn hiệu lực, nên người vừa mua gói (kể cả người quay lại sau thời gian dài) không bị gọi; người chưa vào lần nào ghi lý do riêng "Chưa vào lần nào". Dữ liệu mẫu kết thúc 31/10/2026 nên mốc "hôm nay" được neo ở đó; kết quả là 621 dòng cho 595 hội viên (26 hội viên có gói sắp hết ở hai chi nhánh), đều thuộc nhóm sắp hết hạn. Nhánh vắng mặt quá 24 ngày ra 0 dòng vì dữ liệu check-in chỉ có tháng 10/2026, ai cũng vừa vào gần ngày kết thúc.
- **TK2 phân bổ hạng** (hội viên đang hoạt động, cùng bộ lọc trạng thái với TK1 nhưng tính cả người không còn gói; đọc `loyalty_hoi_vien` do job tính tới ngày chạy job, không neo theo 31/10/2026). Silver 2.542 (42,35%), Gold 3.165 (52,73%), Platinum 295 (4,92%); dữ liệu mẫu không có hội viên bị khóa trong `loyalty_hoi_vien` nên số không đổi khi thêm bộ lọc. Số này lấy lúc chụp ảnh; chạy lại sau khi đổi dữ liệu có thể lệch vài hội viên.
- **TK3 top gói theo doanh thu 6 tháng.** Dữ liệu mẫu chỉ bán 3 gói PT; đứng đầu là GOI08 (PT 36 buổi) 21,62 tỷ.
- **TK4 doanh thu 12 chi nhánh trong tháng chứa mốc "hôm nay" (10/2026).** Cao nhất CN07 (8,95%), thấp nhất CN09 (7,37%); chênh lệch nhỏ vì dữ liệu sinh đều.

Ngày 09/12/2026 đã chạy lại script sau khi sửa TK1 (mốc trên `<` ngày kế tiếp; mỗi cặp hội viên–chi nhánh một dòng, bỏ `TOP (100)`), TK3 (doanh thu đã phân bổ giảm giá qua `tvf_tien_dong_hoa_don`) và TK4 (`LEFT JOIN` giữ chi nhánh không có doanh thu, đếm hóa đơn từ `hoa_don`, tháng lấy theo `@hom_nay`). Kết quả TK3 và TK4 trùng từng số với ảnh `tk3_top_goi.png` và `tk4_doanh_thu_12_cn.png`, vì dữ liệu mẫu không có giảm giá trên dòng gói và tháng 10 không có hóa đơn hỗn hợp làm lệch số đếm. TK1 đổi kết quả: bản cũ (đếm khi bỏ `TOP (100)`) ra 662 dòng, mỗi gói sắp hết hạn một dòng (656 cặp hội viên–chi nhánh, 627 hội viên); bản mới ra 621 dòng, mỗi cặp một dòng, vì bỏ 35 cặp mà hội viên còn gói dài hạn hơn ở cùng chi nhánh. Bộ lọc vé lẻ không thời hạn không loại dòng nào trong dữ liệu mẫu. Ngày 10/12/2026 đã chạy lại TK1 sau lần review thứ hai; ảnh `tk1_sap_het_han.png` chụp từ bản này. TK2 trong chương và ảnh `tk2_phan_bo_hang.png` là lượt 09/12; chạy lại ngày 10/12 ra Silver 2.544, Gold 3.165, Platinum 295, lệch 2 hội viên Silver so với ảnh.

## 4. Làm mới loyalty hằng ngày (job `loyalty_hang_ngay`)

Hạng thành viên dựa trên chi tiêu 12 tháng gần nhất. Khi thanh toán hoặc hủy, `sp_thanh_toan` và `sp_huy_hoa_don` cập nhật ngay `loyalty_hoi_vien`. Nhưng một hóa đơn cũ tự trôi ra khỏi cửa sổ 12 tháng mà không có giao dịch nào xảy ra, nên cần một tác vụ chạy định kỳ tính lại chi tiêu, điểm và hạng cho mọi hội viên.

`EXEC dbo.sp_lam_moi_loyalty;` (không tham số là toàn bộ hội viên; truyền `@ma_hv` để làm mới một hội viên). Cả lượt chạy nằm trong **một** giao dịch (`sql/20_m3_hoa_don.sql`); thủ tục duyệt từng hội viên và với mỗi người:
1. khóa dòng hội viên (`UPDLOCK, ROWLOCK`), cùng thứ tự khóa với thanh toán và hủy để không bế tắc; khóa giữ tới khi cả lượt `COMMIT`, nên trong lúc job chạy, thanh toán, hủy và cả quẹt thẻ vào cửa (`sp_check_in` cũng khóa `UPDLOCK` dòng `hoi_vien`) của hội viên đã được xử lý phải chờ. Vì vậy job đặt lúc thấp điểm (00:05), không chạy tay trong giờ mở cửa;
2. `tong_chi_tieu_12t` là tổng `tong_thanh_toan` của hóa đơn `da_thanh_toan` có `ngay_lap` trong (hôm nay − 12 tháng, hôm nay];
3. `diem_tich_luy` là tổng `diem_thay_doi` trong `lich_su_diem`;
4. `ma_hang` là hạng có `nguong_chi_tieu_tu` lớn nhất mà không vượt quá chi tiêu;
5. cập nhật (hoặc thêm) dòng `loyalty_hoi_vien`.

Chạy xong toàn bộ thì ghi `loyalty_job('loyalty_hang_ngay').xu_ly_den_ngay = hôm nay`.

**Lịch chạy.** SQL Server Express không có SQL Server Agent (Object Explorer ghi "Agent XPs disabled"), nên dùng Windows Task Scheduler gọi `sqlcmd`, chạy 00:05 mỗi ngày (sau nửa đêm để cửa sổ 12 tháng đã sang ngày mới):

```
schtasks /Create /TN "FitLifeHub_LoyaltyHangNgay" /SC DAILY /ST 00:05 ^
  /TR "sqlcmd -S localhost\SQLEXPRESS -d FitLifeHub -E -C -b -Q \"EXEC dbo.sp_lam_moi_loyalty\""
```
`localhost\SQLEXPRESS` là instance Express trong README; máy dùng default instance thì đổi thành `-S localhost`. `-C` tin chứng chỉ tự ký, giống `tools/khoi_tao.ps1` và `tools/benchmark.py`. `FitLifeHub` là tên mặc định của `tools/khoi_tao.ps1` (CSDL vận hành); với CSDL demo của chương này thì thay `-d FitLifeHub_Demo`. Bản Standard hoặc Enterprise thì tạo SQL Server Agent job một bước T-SQL `EXEC dbo.sp_lam_moi_loyalty;` với lịch hằng ngày 00:05. Khi demo có thể chạy thủ công.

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

QH02 chỉ đo riêng phần đọc bảng `check_in` của báo cáo lấp đầy (cách ly chi phí đọc bảng), không phải cả thủ tục; cả thủ tục đo ở bảng mục 1. Vì `check_in` đã phân vùng theo tháng (`sql/11`), bản trước của QH02 vẫn được loại trừ phân vùng (plan `TRUOC_QH02` chỉ đọc 3/26 phân vùng), nên 3.916 → 361 trang chỉ phản ánh tác dụng của chỉ mục `ix_check_in_cua_gio`, không phải cả giải pháp VĐ3. Mức cải thiện của cả giải pháp (thủ tục gốc trên bản sao chưa phân vùng) là số VĐ3 lấp đầy ở mục 1. QH01 chọn hội viên bằng cùng điều kiện với `sql/17` và `tools/do_tong_ket.py` (bỏ người đang có lượt vào chưa ra), nên hai bộ đo cùng một hội viên. Số của `benchmark.py` lệch nhẹ so với số chụp trong SSMS: QH03 trước 7.457 trang so với 9.885, QH04 sau 13 trang so với 7, QH02 trước 3.916 so với 3.914. Chênh lệch QH04 do cách dựng mẫu: bản SSMS lấy 500 hội viên từ bảng tạm `#mau`, còn `sql/16` lấy bằng CTE `TOP (500)` từ `hoi_vien`, nên reads cộng thêm các trang của `hoi_vien`. Chênh lệch QH03 và QH02 chưa được kiểm tra riêng; hai bộ cũng khác nhau về cache (lạnh so với nóng) và số lượt đo (trung vị 5 lượt so với một lượt). Xu hướng không đổi: cả bốn truy vấn giảm khoảng 90–100% số trang (QH01 133 → 2, QH02 3.916 → 361, QH03 7.457 → 3, QH04 1.683 → 13). Báo cáo cần nêu số nào đến từ bộ đo nào, không trộn hai bộ trong cùng một bảng.

**Hai bộ số cho cùng bốn truy vấn trong báo cáo chính.** Bộ của nhóm ([KetQua_Plan_VD1_VD4.md](nop/KetQua_Plan_VD1_VD4.md), CSDL `FitLifeHub_PrPlan`) là trung vị 5 lần đo và là bảng số chính. Bộ trong chương này là một lượt đo trên máy của Thanh, dùng làm ảnh minh họa Messages (số trang từng bảng). Hai bộ khớp ở số trang VĐ1 (133 → 2), VĐ3 doanh thu (9.885 so với 9.884 → 3 hoặc 5) và VĐ4 (1.670 so với 1.677 → 7). VĐ3 lấp đầy lệch: bộ nhóm ghi 284.741 → 202.714 trang (17.410 → 449 ms), chương này ghi 991.577 → 202.718 trang (2.513 → 377 ms). Phần sau khớp nhau. Phần trước lệch vì hai máy chọn plan khác mức song song, không phải do cách cộng số: cả `tools/chup_plan_vd.py` (hàm `tong_logical_reads`) lẫn SSMS đều cộng mọi dòng `logical reads`, kể cả Worktable. Đối chiếu hai file plan đã lưu:

- Bộ nhóm (`docs/nop/plan/VD3_lap_day_truoc.sqlplan`, SQL Server 2025 Express) ghi `NonParallelPlanReason="NoParallelPlansInDesktopOrExpressEdition"`: plan đơn luồng, Table Spool dựng một lần (1 rebind, 743 rewind) và đọc 284.737 trang, `#log_before` đọc một lần.
- Bộ của chương này (`SSMS_vd3_lapday_truoc.sqlplan`, SQL Server 2022 Developer) chạy DOP 8: mỗi luồng dựng lại Spool (8 rebind, 964.648 trang) và quét `#log_before` riêng (3.472.000 dòng = 434.000 × 8, 26.896 trang). Đây là bộ đếm theo toán tử trong plan; `STATISTICS IO` ghi Worktable 964.648 và `#log_before` 26.904, tổng 991.577; hai bộ đếm chỉ lệch 8 trang ở `#log_before`, không ảnh hưởng kết luận. Song song làm tăng số trang nhưng giảm thời gian (2.513 ms so với 17.410 ms).

Đã kiểm chứng trên máy của Thanh: chạy lại baseline với `OPTION (MAXDOP 1)` cho Worktable 281.378 trang, `#log_before` 3.363 trang, tổng khoảng 284.750 trang, gần trùng số của nhóm (284.741). Số 3.362 trang / 569 ms ở bản nháp cũ (còn sót trong báo cáo chuẩn mẫu và slide trước khi sửa) là số đọc `#log_before` khi chạy nhầm bản `sp_lap_day` đã tối ưu (`sql/14`) trên bản sao, nên không dùng làm baseline. Khi đưa vào báo cáo, ghi rõ số nào thuộc bộ đo nào và máy chạy đơn luồng hay song song.

**Đối chiếu với CSV của nhóm.** `sql/ket_qua/mang_thanh/DO_TONG_KET.csv` là kết quả `tools/do_tong_ket.py` trên máy này, so với [KetQua_VD1_VD5.csv](nop/KetQua_VD1_VD5.csv) của nhóm. Thời gian lệch do khác máy; số trang ổn định.

## 6. Quyết định thiết kế đã chốt

1. **Hạng thành viên.** Mức logic để `ma_hang` ở `hoi_vien` (mục 5.1); mức vật lý tách sang bảng `loyalty_hoi_vien` để tra hạng bằng một lần đọc khóa (VĐ4: 1.677 → 7 trang). Đã ghi ở mục 5.4 của báo cáo chính, không cần sửa ERD.
2. **Người lập hóa đơn.** `hoa_don.ma_nv` tham chiếu `nhan_vien`. Hệ thống không giới hạn người lập hóa đơn ở vai trò lễ tân, vì quản lý hoặc nhân viên bán hàng cũng có thể lập hóa đơn. Ràng buộc "chỉ lễ tân" chỉ áp dụng cho người đặt hộ lịch PT (trigger `trg_lich_pt_le_tan`, `sql/31_m2_toan_ven.sql`).

## 7. Dạng chuẩn

Bảng rà soát phụ thuộc hàm cho 27 quan hệ và bảng phi chuẩn hóa có chủ đích nằm trong [FitLifeHub_ChuanHoa_Muc5.docx](nop/FitLifeHub_ChuanHoa_Muc5.docx), kết luận khớp mục 5.2 của báo cáo chính (25 quan hệ BCNF, 2 quan hệ 2NF: `nhat_ky_ton_kho`, `lich_su_diem`).

## 8. Tự đánh giá cá nhân (Thanh, M3)

- Đóng góp: thiết kế và cài đặt hóa đơn, chi tiết hóa đơn, thanh toán, điểm và hạng, doanh thu tổng hợp; `sp_thanh_toan`, `sp_huy_hoa_don`, `sp_lam_moi_loyalty`; minh chứng plan trước/sau (16 ảnh), 4 truy vấn thống kê, bảng rà soát phụ thuộc hàm cho 27 quan hệ, số đo benchmark mảng M3 (QH01–QH04), mô tả job loyalty.
- Kết quả đo: VĐ3 doanh thu 9.885 → 5 trang; VĐ4 1.677 → 7 trang; VĐ2 đạt 6/6.
- Hạn chế: số đo SSMS là một lượt; dữ liệu check-in chỉ có tháng 10 nên một nhánh TK1 rỗng; job loyalty chạy một giao dịch cho toàn bộ hội viên nên giữ khóa tới cuối lượt, chặn cả check-in của hội viên đã xử lý (nên commit theo từng lô nhỏ; code `sql/20` thuộc phần Quân); khối ERD M3 do tôi thêm vào bản draw.io chỉ để đối chiếu, nhóm chốt không sửa ERD và ràng buộc thêm.
