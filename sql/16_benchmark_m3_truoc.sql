/* Benchmark mảng Thanh (M3), trạng thái TRƯỚC. Chạy bằng tools/benchmark.py, xem docs/CHUONG_VAT_LY_MANG_THANH.md, mục 5.
   Mã QH01–QH04 có cùng id ở hai file; chỉ khác câu SQL (gợi ý chỉ mục hoặc bảng tổng hợp). */
--@id QH01 | Cao, mỗi lượt quét thẻ vào cửa (VĐ1) | Kiểm quyền vào cửa của một hội viên
/* Chọn hội viên giống sql/17 và tools/do_tong_ket.py (bỏ người đang có lượt vào chưa ra) để hai bộ đo cùng một hội viên. */
DECLARE @hv VARCHAR(20), @cn VARCHAR(20);
SELECT TOP (1) @hv = d.ma_hv, @cn = MIN(d.ma_cn)
FROM dbo.dang_ky_goi d JOIN dbo.hoi_vien h ON h.ma_hv = d.ma_hv
WHERE d.trang_thai = 'con_hieu_luc' AND h.trang_thai = 'hoat_dong'
  AND CONVERT(DATE, SYSDATETIME()) BETWEEN d.ngay_bat_dau AND d.ngay_het_han
  AND NOT EXISTS (SELECT 1 FROM dbo.check_in c WHERE c.ma_hv = d.ma_hv AND c.ket_qua = 'hop_le' AND c.thoi_gian_ra IS NULL)
GROUP BY d.ma_hv ORDER BY d.ma_hv;
IF @hv IS NULL THROW 50001, N'Không còn hội viên có gói hiệu lực tại ngày chạy (CONVERT(DATE, SYSDATETIME())); dựng lại dữ liệu hoặc đổi mốc ngày trước khi đo.', 1;
/* benchmark.py chỉ lấy plan cuối của batch (câu EXISTS bên dưới), nên câu chọn tham số ở trên không cộng vào số đo;
   xóa bộ đệm sau khi chọn tham số để câu được đo bắt đầu với cache lạnh. */
CHECKPOINT; DBCC DROPCLEANBUFFERS WITH NO_INFOMSGS;
SELECT CONVERT(INT, CASE WHEN EXISTS (
    SELECT 1 FROM dbo.dang_ky_goi d WITH (INDEX(0))
    WHERE d.ma_hv = @hv AND d.ma_cn = @cn AND d.trang_thai = 'con_hieu_luc'
      AND CONVERT(DATE, SYSDATETIME()) BETWEEN d.ngay_bat_dau AND d.ngay_het_han
) THEN 1 ELSE 0 END);
GO

--@id QH02 | Thấp, xem báo cáo lấp đầy theo tháng (VĐ3) | Đọc lượt check-in của một chi nhánh trong tháng (phần đọc bảng check_in của sp_lap_day)
/* check_in đã phân vùng theo tháng (sql/11), nên bản TRƯỚC vẫn được loại trừ phân vùng (đọc 3/26 phân vùng):
   QH02 chỉ đo tác dụng của chỉ mục ix_check_in_cua_gio. Baseline đầy đủ (thủ tục gốc trên bản sao chưa phân vùng)
   là VĐ3 lấp đầy trong sql/17. */
DECLARE @ma_cn VARCHAR(20) = 'CN01', @tu DATE = '2026-10-01', @den DATE = '2026-11-01';
SELECT so_luot = COUNT(*), dau = MIN(i.thoi_gian_vao),
       cuoi = MAX(COALESCE(i.thoi_gian_ra, CONVERT(DATETIME2(0), DATEADD(DAY, 1, CONVERT(DATE, i.thoi_gian_vao)))))
FROM dbo.check_in i WITH (INDEX(cx_check_in)) JOIN dbo.cua_kiem_soat c ON c.ma_cua = i.ma_cua
WHERE c.ma_cn = @ma_cn AND i.ket_qua = 'hop_le'
  AND i.thoi_gian_vao >= DATEADD(DAY, -1, CONVERT(DATETIME2(0), @tu)) AND i.thoi_gian_vao < @den;
GO

--@id QH03 | Thấp, báo cáo doanh thu chi nhánh theo tháng (VĐ3) | Doanh thu CN01 tháng 10 theo loại dịch vụ
SELECT t.loai, SUM(t.tien), COUNT(DISTINCT h.ma_hd)
FROM dbo.hoa_don h CROSS APPLY dbo.tvf_tien_dong_hoa_don(h.ma_hd) t
WHERE h.trang_thai = 'da_thanh_toan' AND h.ma_cn = 'CN01' AND h.ngay_lap >= '2026-10-01' AND h.ngay_lap < '2026-11-01'
GROUP BY t.loai ORDER BY t.loai;
GO

--@id QH04 | Trung bình, xét hạng thành viên (VĐ4) | Chi tiêu 12 tháng, điểm và hạng của 500 hội viên
/* Bản TRƯỚC tính cửa sổ 12 tháng theo hôm nay, bản SAU đọc loyalty_hoi_vien: chỉ so được khi job loyalty đã chạy hôm nay. */
IF NOT EXISTS (SELECT 1 FROM dbo.loyalty_job WHERE ten_job = 'loyalty_hang_ngay' AND xu_ly_den_ngay >= CONVERT(DATE, SYSDATETIME()))
    THROW 50002, N'loyalty_hoi_vien chưa làm mới hôm nay: chạy EXEC dbo.sp_lam_moi_loyalty; trước khi đo để hai bên QH04/VĐ4 cùng mốc ngày.', 1;
WITH mau AS (SELECT TOP (500) ma_hv FROM dbo.hoi_vien ORDER BY ma_hv)
SELECT m.ma_hv, t.chi_tieu, p.diem, k.ma_hang FROM mau m
CROSS APPLY (SELECT COALESCE(SUM(tong_thanh_toan), 0) chi_tieu FROM dbo.hoa_don
    WHERE ma_hv = m.ma_hv AND trang_thai = 'da_thanh_toan'
      AND ngay_lap > DATEADD(MONTH, -12, CONVERT(DATE, SYSDATETIME())) AND ngay_lap <= CONVERT(DATE, SYSDATETIME())) t
CROSS APPLY (SELECT COALESCE(SUM(diem_thay_doi), 0) diem FROM dbo.lich_su_diem WHERE ma_hv = m.ma_hv) p
CROSS APPLY (SELECT TOP (1) ma_hang FROM dbo.hang_thanh_vien WHERE nguong_chi_tieu_tu <= t.chi_tieu ORDER BY nguong_chi_tieu_tu DESC) k
ORDER BY m.ma_hv;
GO
