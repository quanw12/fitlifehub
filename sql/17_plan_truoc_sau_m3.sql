/* Chụp execution plan trước/sau cho VĐ1, VĐ3 (lấp đầy, doanh thu), VĐ4.
   Cách dùng trong SSMS: kết nối localhost, mở file này, Ctrl+M (Include Actual Execution Plan),
   rồi chạy TỪNG KHỐI (bôi đen một khối giữa hai dòng ====, bấm F5). Chụp tab Execution plan và tab Messages.
   Truy vấn và baseline lấy nguyên từ tools/do_tong_ket.py (VĐ3 lấp đầy dùng bản gốc sp_lap_day của sql/10),
   nên trên SQL Server Express (plan đơn luồng) số trang khớp docs/nop/KetQua_Plan_VD1_VD4.md (thời gian ms tùy máy). Bản Developer/Standard/Enterprise có thể chọn plan
   song song cho baseline VĐ3 lấp đầy nên số trang trước lớn hơn (991.577 so với 284.741 ở DOP 8; xem mục 5 chương vật lý M3). */
USE FitLifeHub_Demo;
GO
SET NOCOUNT ON;
SET STATISTICS IO, TIME ON;
GO

/* ===== CHUẨN BỊ 1: bản sao check_in chỉ có clustered index theo thời gian (chạy một lần, cùng cửa sổ với các khối sau) ===== */
IF OBJECT_ID('tempdb..#log_before') IS NOT NULL DROP TABLE #log_before;
SELECT ma_check_in, ma_cua, thoi_gian_vao, thoi_gian_ra, ket_qua INTO #log_before FROM dbo.check_in;
CREATE CLUSTERED INDEX c ON #log_before(thoi_gian_vao, ma_check_in);
IF OBJECT_ID('tempdb..#mau') IS NOT NULL DROP TABLE #mau;
SELECT TOP(500) ma_hv INTO #mau FROM dbo.hoi_vien ORDER BY ma_hv;
IF OBJECT_ID('tempdb..#lap_day_before') IS NOT NULL DROP PROCEDURE #lap_day_before;
GO

/* ===== CHUẨN BỊ 2: thủ tục baseline VĐ3 lấp đầy ===== */
/* Đây là định nghĩa GỐC của sp_lap_day trong sql/10_m1_hoi_vien.sql (chưa tối ưu), chỉ đổi tên thành #lap_day_before
   và đọc từ #log_before thay vì dbo.check_in. Giống cách tools/do_tong_ket.py dựng baseline.
   KHÔNG dùng bản dbo.sp_lap_day đang chạy trong CSDL: đó là bản đã tối ưu ở sql/14_vd3_lap_day.sql. */
CREATE PROCEDURE #lap_day_before @ma_cn VARCHAR(20), @tu DATE, @den DATE
AS
BEGIN
    SET NOCOUNT ON;
    IF DATEDIFF(DAY,@tu,@den) NOT BETWEEN 1 AND 31 THROW 51006, N'Chọn khoảng từ 1 đến 31 ngày.', 1;
    DECLARE @suc_chua INT = (SELECT suc_chua FROM dbo.chi_nhanh WHERE ma_cn = @ma_cn);
    IF @suc_chua IS NULL THROW 51007, N'Không tìm thấy chi nhánh.', 1;
    WITH khung AS (
        SELECT gio = DATEADD(HOUR,n-1,CONVERT(DATETIME2(0),@tu))
        FROM seed.so WHERE n <= DATEDIFF(HOUR,@tu,@den)
    ), luot AS (
        SELECT i.thoi_gian_vao,
               luc_ra = COALESCE(i.thoi_gian_ra,
                   CASE WHEN CONVERT(DATE,i.thoi_gian_vao) = CONVERT(DATE,SYSDATETIME()) THEN CONVERT(DATETIME2(0),SYSDATETIME())
                        ELSE CONVERT(DATETIME2(0),DATEADD(DAY,1,CONVERT(DATE,i.thoi_gian_vao))) END)
        FROM #log_before i JOIN dbo.cua_kiem_soat c ON c.ma_cua = i.ma_cua
        WHERE c.ma_cn = @ma_cn AND i.ket_qua = 'hop_le'
          AND i.thoi_gian_vao >= DATEADD(DAY,-1,CONVERT(DATETIME2(0),@tu)) AND i.thoi_gian_vao < @den
    )
    SELECT k.gio,
           so_luot = SUM(CASE WHEN l.thoi_gian_vao IS NULL THEN 0 ELSE 1 END),
           ty_le_phan_tram = CONVERT(DECIMAL(9,2), SUM(CASE WHEN l.thoi_gian_vao IS NULL THEN 0 ELSE
               DATEDIFF(SECOND,GREATEST(l.thoi_gian_vao,k.gio),LEAST(l.luc_ra,DATEADD(HOUR,1,k.gio))) END)
               * 100.0 / (3600.0 * @suc_chua))
    FROM khung k LEFT JOIN luot l ON l.thoi_gian_vao < DATEADD(HOUR,1,k.gio) AND l.luc_ra > k.gio
    GROUP BY k.gio ORDER BY k.gio;
END;
GO

/* ===== VĐ1 TRƯỚC: kiểm quyền vào, quét bảng (INDEX(0)) ===== */
DECLARE @hv VARCHAR(20), @cn VARCHAR(20);
SELECT TOP(1) @hv = d.ma_hv, @cn = MIN(d.ma_cn)
FROM dbo.dang_ky_goi d JOIN dbo.hoi_vien h ON h.ma_hv = d.ma_hv
WHERE d.trang_thai='con_hieu_luc' AND h.trang_thai='hoat_dong'
  AND CONVERT(date,SYSDATETIME()) BETWEEN d.ngay_bat_dau AND d.ngay_het_han
  AND NOT EXISTS (SELECT 1 FROM dbo.check_in c WHERE c.ma_hv=d.ma_hv AND c.ket_qua='hop_le' AND c.thoi_gian_ra IS NULL)
GROUP BY d.ma_hv ORDER BY d.ma_hv;
IF @hv IS NULL THROW 50001, N'Không còn hội viên có gói hiệu lực tại ngày chạy (CONVERT(DATE, SYSDATETIME())); dựng lại dữ liệu hoặc đổi mốc ngày trước khi đo.', 1;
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
IF @hv IS NULL THROW 50001, N'Không còn hội viên có gói hiệu lực tại ngày chạy (CONVERT(DATE, SYSDATETIME())); dựng lại dữ liệu hoặc đổi mốc ngày trước khi đo.', 1;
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
/* Bản TRƯỚC tính cửa sổ 12 tháng theo hôm nay, bản SAU đọc loyalty_hoi_vien: chỉ so được khi job loyalty đã chạy hôm nay. */
IF NOT EXISTS (SELECT 1 FROM dbo.loyalty_job WHERE ten_job = 'loyalty_hang_ngay' AND xu_ly_den_ngay >= CONVERT(DATE, SYSDATETIME()))
    THROW 50002, N'loyalty_hoi_vien chưa làm mới hôm nay: chạy EXEC dbo.sp_lam_moi_loyalty; trước khi đo để hai bên QH04/VĐ4 cùng mốc ngày.', 1;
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
/* Kiểm tra lại vì mỗi khối được bôi đen chạy riêng: khối SAU cũng không được đọc loyalty_hoi_vien cũ. */
IF NOT EXISTS (SELECT 1 FROM dbo.loyalty_job WHERE ten_job = 'loyalty_hang_ngay' AND xu_ly_den_ngay >= CONVERT(DATE, SYSDATETIME()))
    THROW 50002, N'loyalty_hoi_vien chưa làm mới hôm nay: chạy EXEC dbo.sp_lam_moi_loyalty; trước khi đo để hai bên QH04/VĐ4 cùng mốc ngày.', 1;
SELECT m.ma_hv, l.tong_chi_tieu_12t, l.diem_tich_luy, l.ma_hang FROM #mau m
JOIN dbo.loyalty_hoi_vien l ON l.ma_hv = m.ma_hv ORDER BY m.ma_hv;
GO
