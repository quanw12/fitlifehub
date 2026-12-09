/* Chụp execution plan trước/sau cho VĐ1, VĐ3 (lấp đầy, doanh thu), VĐ4.
   Cách dùng trong SSMS: kết nối localhost, mở file này, Ctrl+M (Include Actual Execution Plan),
   rồi chạy TỪNG KHỐI (bôi đen một khối giữa hai dòng ====, bấm F5). Chụp tab Execution plan và tab Messages.
   Truy vấn lấy nguyên từ tools/do_tong_ket.py nên số khớp KetQua_VD1_VD5.csv. */
USE FitLifeHub_Demo;
GO
SET NOCOUNT ON;
SET STATISTICS IO, TIME ON;
GO

/* ===== CHUẨN BỊ (chạy một lần, cùng một cửa sổ truy vấn với các khối sau) ===== */
DECLARE @def NVARCHAR(MAX) = OBJECT_DEFINITION(OBJECT_ID('dbo.sp_lap_day'));
IF OBJECT_ID('tempdb..#log_before') IS NOT NULL DROP TABLE #log_before;
SELECT ma_check_in, ma_cua, thoi_gian_vao, thoi_gian_ra, ket_qua INTO #log_before FROM dbo.check_in;
CREATE CLUSTERED INDEX c ON #log_before(thoi_gian_vao, ma_check_in);   -- chỉ có clustered index theo thời gian
IF OBJECT_ID('tempdb..#lap_day_before') IS NOT NULL DROP PROCEDURE #lap_day_before;
SET @def = REPLACE(REPLACE(@def, 'dbo.sp_lap_day', '#lap_day_before'),
                   'FROM dbo.check_in i', 'FROM #log_before i');   -- chỉ đổi tên thủ tục và bảng nguồn
EXEC (@def);
IF OBJECT_ID('tempdb..#mau') IS NOT NULL DROP TABLE #mau;
SELECT TOP(500) ma_hv INTO #mau FROM dbo.hoi_vien ORDER BY ma_hv;
GO

/* ===== VĐ1 TRƯỚC: kiểm quyền vào, quét bảng (INDEX(0)) ===== */
DECLARE @hv VARCHAR(20), @cn VARCHAR(20);
SELECT TOP(1) @hv = d.ma_hv, @cn = MIN(d.ma_cn)
FROM dbo.dang_ky_goi d JOIN dbo.hoi_vien h ON h.ma_hv = d.ma_hv
WHERE d.trang_thai='con_hieu_luc' AND h.trang_thai='hoat_dong'
  AND CONVERT(date,SYSDATETIME()) BETWEEN d.ngay_bat_dau AND d.ngay_het_han
  AND NOT EXISTS (SELECT 1 FROM dbo.check_in c WHERE c.ma_hv=d.ma_hv AND c.ket_qua='hop_le' AND c.thoi_gian_ra IS NULL)
GROUP BY d.ma_hv ORDER BY d.ma_hv;
SELECT CONVERT(int, CASE WHEN EXISTS (
    SELECT 1 FROM dbo.dang_ky_goi d WITH (INDEX(0))
    WHERE d.ma_hv=@hv AND d.ma_cn=@cn AND d.trang_thai='con_hieu_luc'
      AND CONVERT(date,SYSDATETIME()) BETWEEN d.ngay_bat_dau AND d.ngay_het_han) THEN 1 ELSE 0 END) AS co_quyen;
GO

/* ===== VĐ1 SAU: cùng truy vấn, dùng ix_dk_check_in ===== */
DECLARE @hv VARCHAR(20), @cn VARCHAR(20);
SELECT TOP(1) @hv = d.ma_hv, @cn = MIN(d.ma_cn)
FROM dbo.dang_ky_goi d JOIN dbo.hoi_vien h ON h.ma_hv = d.ma_hv
WHERE d.trang_thai='con_hieu_luc' AND h.trang_thai='hoat_dong'
  AND CONVERT(date,SYSDATETIME()) BETWEEN d.ngay_bat_dau AND d.ngay_het_han
  AND NOT EXISTS (SELECT 1 FROM dbo.check_in c WHERE c.ma_hv=d.ma_hv AND c.ket_qua='hop_le' AND c.thoi_gian_ra IS NULL)
GROUP BY d.ma_hv ORDER BY d.ma_hv;
SELECT CONVERT(int, CASE WHEN EXISTS (
    SELECT 1 FROM dbo.dang_ky_goi d WITH (INDEX(ix_dk_check_in))
    WHERE d.ma_hv=@hv AND d.ma_cn=@cn AND d.trang_thai='con_hieu_luc'
      AND CONVERT(date,SYSDATETIME()) BETWEEN d.ngay_bat_dau AND d.ngay_het_han) THEN 1 ELSE 0 END) AS co_quyen;
GO

/* ===== VĐ3 LẤP ĐẦY TRƯỚC: bản sao chỉ có clustered index thời gian ===== */
EXEC #lap_day_before 'CN01', '2026-10-01', '2026-11-01';
GO

/* ===== VĐ3 LẤP ĐẦY SAU: bảng thật (chỉ mục cửa-thời gian + phân vùng tháng) ===== */
EXEC dbo.sp_lap_day 'CN01', '2026-10-01', '2026-11-01';
GO

/* ===== VĐ3 DOANH THU TRƯỚC: tính lại từng hóa đơn ===== */
SELECT t.loai, SUM(t.tien), COUNT(DISTINCT h.ma_hd)
FROM dbo.hoa_don h CROSS APPLY dbo.tvf_tien_dong_hoa_don(h.ma_hd) t
WHERE h.trang_thai='da_thanh_toan' AND h.ma_cn='CN01' AND h.ngay_lap>='2026-10-01' AND h.ngay_lap<'2026-11-01'
GROUP BY t.loai ORDER BY t.loai;
GO

/* ===== VĐ3 DOANH THU SAU: đọc bảng tổng hợp ===== */
SELECT loai_dich_vu, SUM(tong_doanh_thu), SUM(so_hoa_don)
FROM dbo.doanh_thu_ngay WHERE ma_cn='CN01' AND ngay_doanh_thu>='2026-10-01' AND ngay_doanh_thu<'2026-11-01'
GROUP BY loai_dich_vu ORDER BY loai_dich_vu;
GO

/* ===== VĐ4 TRƯỚC: tính chi tiêu 12 tháng và điểm cho 500 hội viên ===== */
SELECT m.ma_hv, t.chi_tieu, p.diem, k.ma_hang FROM #mau m
CROSS APPLY (SELECT COALESCE(SUM(tong_thanh_toan),0) chi_tieu FROM dbo.hoa_don
    WHERE ma_hv=m.ma_hv AND trang_thai='da_thanh_toan'
      AND ngay_lap>DATEADD(MONTH,-12,CONVERT(date,SYSDATETIME()))
      AND ngay_lap<=CONVERT(date,SYSDATETIME())) t
CROSS APPLY (SELECT COALESCE(SUM(diem_thay_doi),0) diem FROM dbo.lich_su_diem WHERE ma_hv=m.ma_hv) p
CROSS APPLY (SELECT TOP(1) ma_hang FROM dbo.hang_thanh_vien
    WHERE nguong_chi_tieu_tu<=t.chi_tieu ORDER BY nguong_chi_tieu_tu DESC) k
ORDER BY m.ma_hv;
GO

/* ===== VĐ4 SAU: đọc loyalty_hoi_vien ===== */
SELECT m.ma_hv, l.tong_chi_tieu_12t, l.diem_tich_luy, l.ma_hang FROM #mau m
JOIN dbo.loyalty_hoi_vien l ON l.ma_hv = m.ma_hv ORDER BY m.ma_hv;
GO
