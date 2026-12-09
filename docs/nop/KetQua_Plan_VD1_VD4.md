# Kết quả actual execution plan: VĐ1, VĐ3 (lấp đầy, doanh thu), VĐ4

CSDL: `FitLifeHub_PrPlan` trên `localhost\SQLEXPRESS` (Windows auth, chỉ đọc; bảng tạm `#` là đối chứng).

Phương pháp: một lần khởi động nóng; một lần chạy có `SET STATISTICS XML ON` và `SET STATISTICS IO ON` để lấy plan thực tế và logical reads (tổng mọi bảng/bảng tạm trong lần chạy); sau đó 5 lần đo xen kẽ, không bật STATISTICS, lấy trung vị (ms). Cache nóng.

| Mã | Truy vấn | Trước ms | Sau ms | Trước reads | Sau reads | Toán tử chính trước | Toán tử chính sau |
|---|---|---:|---:|---:|---:|---|---|
| VĐ1 | Đọc quyền vào (WITH INDEX(0) vs ix_dk_check_in) | 2.79 | 0.36 | 133 | 2 | Clustered Index Scan (dang_ky_goi.HV_KT01_dk), 100% chi phí toán tử | Nested Loops, 50% chi phí toán tử |
| VĐ3-LĐ | Lấp đầy CN01 tháng 10 | 17409.55 | 449.17 | 284,741 | 202,714 | Nested Loops, 95% chi phí toán tử | Hash Match, 38% chi phí toán tử |
| VĐ3-DT | Doanh thu CN01 tháng 10 | 26.82 | 0.50 | 9,884 | 3 | Clustered Index Seek (hoa_don.cx_hoa_don_ngay), 42% chi phí toán tử | Sort, 78% chi phí toán tử |
| VĐ4 | Hạng và điểm 500 hội viên | 67.55 | 2.46 | 1,670 | 7 | Index Scan (hoa_don.ix_hoa_don_hv_ngay), 44% chi phí toán tử | Clustered Index Scan (loyalty_hoi_vien.HD_KT09), 45% chi phí toán tử |

Số dòng bảng liên quan (COUNT từ CSDL):

| Bảng | Số dòng |
|---|---:|
| check_in | 434,000 |
| dang_ky_goi | 8,400 |
| hoi_vien | 6,000 |
| hoa_don | 58,400 |
| lich_su_diem | 57,506 |
| hang_thanh_vien | 3 |
| loyalty_hoi_vien | 6,000 |
| doanh_thu_ngay | 4,812 |

File plan:

- `VD1_truoc.sqlplan` / `.png`: 1 XML plan, toán tử 4
- `VD1_sau.sqlplan` / `.png`: 1 XML plan, toán tử 7
- `VD3_lap_day_truoc.sqlplan` / `.png`: 2 XML plan, toán tử 14
- `VD3_lap_day_sau.sqlplan` / `.png`: 2 XML plan, toán tử 16
- `VD3_doanh_thu_truoc.sqlplan` / `.png`: 1 XML plan, toán tử 30
- `VD3_doanh_thu_sau.sqlplan` / `.png`: 1 XML plan, toán tử 3
- `VD4_truoc.sqlplan` / `.png`: 1 XML plan, toán tử 16
- `VD4_sau.sqlplan` / `.png`: 1 XML plan, toán tử 4

## Nhận xét số liệu

Chỉ nêu toán tử thấy trong plan và số đo ở trên; thời gian là trung vị 5 lần, cache nóng, trên máy chạy thử (SQL Server Express), có thể khác khi chạy lại.

- **VĐ1**: 2.79 → 0.36 ms (khoảng 7.8 lần), reads 133 → 2. Trước: Clustered Index Scan trên `dang_ky_goi` (`HV_KT01_dk`), đúng với hint `INDEX(0)`. Sau: Index Seek trên `dang_ky_goi.ix_dk_check_in`. Lưu ý: bảng trong plan là `dang_ky_goi`, không phải `check_in` như ví dụ trong yêu cầu.
- **VĐ3 lấp đầy**: 17409.55 → 449.17 ms (khoảng 38.8 lần), reads 284,741 → 202,714 (giảm khoảng 29%, trong khi thời gian giảm khoảng 97%). Trước: Clustered Index Seek trên bảng tạm `#log_before.c` trả về 434,000 dòng (toàn bảng), nằm trong Nested Loops. Sau: Index Seek trên `check_in.ix_check_in_cua_gio`, kết hợp Hash Match. Reads gồm cả các câu lệnh bên trong thủ tục; plan lưu là plan có chi phí gốc lớn nhất trong 2 XML trả về mỗi bên.
- **VĐ3 doanh thu**: 26.82 → 0.50 ms (khoảng 53.6 lần), reads 9,884 → 3. Trước: 30 toán tử (Nested Loops, Table Spool, Clustered Index Seek trên `hoa_don.cx_hoa_don_ngay`, `chi_tiet_hoa_don`, `goi_dich_vu`). Sau: 3 toán tử, gồm Clustered Index Seek trên `doanh_thu_ngay.HD_KT13`, Sort, Stream Aggregate.
- **VĐ4**: 67.55 → 2.46 ms (khoảng 27.5 lần), reads 1,670 → 7. Trước: 16 toán tử, gồm Index Scan trên `hoa_don.ix_hoa_don_hv_ngay`, Index Seek trên `lich_su_diem.ix_diem_hv`, 2 Hash Match. Sau: 4 toán tử, gồm Clustered Index Scan trên `loyalty_hoi_vien.HD_KT09`, Merge Join, Sort và Table Scan trên bảng tạm `#mau`.
