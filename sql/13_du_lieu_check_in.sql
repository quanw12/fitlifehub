USE FitLifeHub;
GO
SET NOCOUNT ON;
-- Một tháng log có thể tái lập. Mỗi hội viên chỉ dùng một chi nhánh trong ngày.
DECLARE @ngay DATE='2026-10-01';
WHILE @ngay<'2026-11-01'
BEGIN
    WITH goi AS (
        SELECT d.ma_hv,ma_cn=MIN(d.ma_cn)
        FROM dbo.dang_ky_goi d JOIN dbo.hoi_vien h ON h.ma_hv=d.ma_hv
        WHERE h.trang_thai='hoat_dong' AND d.trang_thai NOT IN ('huy','bao_luu')
          AND @ngay BETWEEN d.ngay_bat_dau AND d.ngay_het_han
        GROUP BY d.ma_hv
    ), luot AS (
        SELECT TOP(14000)
               ma=CONCAT('LOG',CONVERT(CHAR(8),@ngay,112),q.n,RIGHT(g.ma_hv,6)),
               g.ma_hv,g.ma_cn,
               vao=DATEADD(MINUTE,q.gio*60+r.r1%15,CONVERT(DATETIME2(0),@ngay)),
               duration=30+r.r2%41
        FROM goi g CROSS JOIN (VALUES (1,6),(2,8),(3,10),(4,12),(5,14),(6,17),(7,19)) q(n,gio)
        CROSS APPLY seed.rng('check-in',CONVERT(BIGINT,RIGHT(g.ma_hv,6))*1000+DAY(@ngay)*10+q.n) r
        WHERE g.ma_hv LIKE 'HV[0-9][0-9][0-9][0-9][0-9][0-9]'
        ORDER BY r.r3,g.ma_hv,q.n
    )
    INSERT dbo.check_in(ma_check_in,ma_hv,ma_cua,thoi_gian_vao,thoi_gian_ra,ket_qua)
    SELECT l.ma,l.ma_hv,'QR-'+l.ma_cn,l.vao,DATEADD(MINUTE,l.duration,l.vao),'hop_le'
    FROM luot l WHERE NOT EXISTS(SELECT 1 FROM dbo.check_in i WHERE i.ma_check_in=l.ma);
    SET @ngay=DATEADD(DAY,1,@ngay);
END;
SELECT so_luot = COUNT_BIG(*) FROM dbo.check_in WHERE thoi_gian_vao>='2026-10-01' AND thoi_gian_vao<'2026-11-01';
GO
