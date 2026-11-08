/* =====================================================================
   03_sinh_nhat_ky_ton_kho.sql (mảng Quân): nhat_ky_ton_kho >= 70.000 dòng.
   Dòng xuat_ban, hoan_huy suy ra từ hoa_don và chi_tiet_hoa_don nên luôn
   khớp ma_cn, ma_nv của hóa đơn (RB-Q17). Chạy lại được khi hóa đơn đổi.
   Mô phỏng theo tháng để tồn không âm và ton_kho khớp tổng nhật ký.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
USE FitLifeHub;
SET NOCOUNT ON;
DELETE dbo.nhat_ky_ton_kho;
UPDATE dbo.ton_kho SET so_luong = 0;

SELECT d.ma_sp, h.ma_cn, h.ma_nv, h.ma_hd, d.so_luong, d.don_gia,
       tg = DATEADD(MINUTE, 360 + r.r1 % 960, CAST(h.ngay_lap AS DATETIME2(0))),
       thang = DATEDIFF(MONTH, '2025-11-01', h.ngay_lap),
       huy = CASE WHEN h.trang_thai = 'da_huy' THEN 1 ELSE 0 END, h.thoi_gian_huy
INTO #xuat
FROM dbo.chi_tiet_hoa_don d JOIN dbo.hoa_don h ON h.ma_hd = d.ma_hd
CROSS APPLY seed.rng('nk', CAST(SUBSTRING(d.ma_cthd,3,7) AS BIGINT)) r
WHERE d.loai_dong = 'san_pham';

/* COLLATE DATABASE_DEFAULT: tempdb có thể khác collation với CSDL. */
CREATE TABLE #nk(ma_sp VARCHAR(20) COLLATE DATABASE_DEFAULT, ma_cn VARCHAR(20) COLLATE DATABASE_DEFAULT,
                 ma_nv VARCHAR(20) COLLATE DATABASE_DEFAULT, ma_hd VARCHAR(20) COLLATE DATABASE_DEFAULT, tg DATETIME2(0),
                 loai VARCHAR(20) COLLATE DATABASE_DEFAULT, sl INT, gia DECIMAL(12,0),
                 phieu VARCHAR(30) COLLATE DATABASE_DEFAULT, ghi_chu NVARCHAR(255) COLLATE DATABASE_DEFAULT);
SELECT ma_sp, ma_cn, sl = 0, idx = ROW_NUMBER() OVER (ORDER BY ma_sp, ma_cn) INTO #ton FROM dbo.ton_kho;
CREATE UNIQUE CLUSTERED INDEX c ON #ton(ma_sp, ma_cn);

INSERT #nk SELECT ma_sp, ma_cn, ma_nv, ma_hd, tg, 'xuat_ban', -so_luong, don_gia, NULL, NULL FROM #xuat;
INSERT #nk SELECT ma_sp, ma_cn, ma_nv, ma_hd, thoi_gian_huy, 'hoan_huy', so_luong, don_gia, NULL, N'Hoàn do hủy hóa đơn' FROM #xuat WHERE huy = 1;

DECLARE @m INT = 0, @dau DATETIME2(0), @cuoi DATETIME2(0);
WHILE @m < 12
BEGIN
    SET @dau  = DATEADD(MONTH, @m, CAST('2025-11-01' AS DATETIME2(0)));
    SET @cuoi = DATEADD(DAY, -1, DATEADD(MONTH, 1, @dau));

    /* Nhập đầu tháng: đủ cho lượng bán trong tháng, cộng thêm phần dự trữ 0..25. */
    ;WITH ban AS (SELECT ma_sp, ma_cn, sl = SUM(so_luong) FROM #xuat WHERE thang = @m GROUP BY ma_sp, ma_cn),
    nhu_cau AS (
        SELECT t.ma_sp, t.ma_cn, can = ISNULL(b.sl,0) + r.r1 % 26 - t.sl
        FROM #ton t LEFT JOIN ban b ON b.ma_sp = t.ma_sp AND b.ma_cn = t.ma_cn
        CROSS APPLY seed.rng('nhap', t.idx * 100 + @m) r
    )
    INSERT #nk SELECT n.ma_sp, n.ma_cn, NULL, NULL, DATEADD(HOUR, 1, @dau), 'nhap', n.can, p.gia_ban * 60 / 100, 'PN' + CONVERT(VARCHAR, @dau, 112), NULL
    FROM nhu_cau n JOIN dbo.san_pham p ON p.ma_sp = n.ma_sp WHERE n.can > 0;

    /* Tồn cuối tháng sau khi nhập, bán, hoàn. */
    ;WITH bd AS (SELECT ma_sp, ma_cn, sl = SUM(sl) FROM #nk WHERE tg >= @dau AND tg < DATEADD(MONTH, 1, @dau) GROUP BY ma_sp, ma_cn)
    UPDATE t SET t.sl = t.sl + b.sl FROM #ton t JOIN bd b ON b.ma_sp = t.ma_sp AND b.ma_cn = t.ma_cn;

    /* Điều chuyển hàng cuối tháng: hai dòng đối xứng cùng ma_phieu (RB-Q08). */
    SELECT t.ma_sp, nguon = t.ma_cn, dich = 'CN' + RIGHT('0' + CAST((CAST(RIGHT(t.ma_cn,2) AS INT) + r.r2 % 11) % 12 + 1 AS VARCHAR), 2),
           sl = 1 + r.r3 % 5, phieu = CONCAT('PDC', @m, '-', t.idx)
    INTO #dc FROM #ton t CROSS APPLY seed.rng('dchang', t.idx * 100 + @m) r WHERE r.r1 % 100 < 8 AND t.sl >= 6;
    INSERT #nk SELECT d.ma_sp, d.nguon, NULL, NULL, DATEADD(HOUR, 22, @cuoi), 'dieu_chuyen', -d.sl, p.gia_ban, d.phieu, NULL FROM #dc d JOIN dbo.san_pham p ON p.ma_sp = d.ma_sp;
    INSERT #nk SELECT d.ma_sp, d.dich,  NULL, NULL, DATEADD(HOUR, 22, @cuoi), 'dieu_chuyen',  d.sl, p.gia_ban, d.phieu, NULL FROM #dc d JOIN dbo.san_pham p ON p.ma_sp = d.ma_sp;
    UPDATE t SET t.sl = t.sl - d.sl FROM #ton t JOIN #dc d ON d.ma_sp = t.ma_sp AND d.nguon = t.ma_cn;
    UPDATE t SET t.sl = t.sl + d.sl FROM #ton t JOIN #dc d ON d.ma_sp = t.ma_sp AND d.dich  = t.ma_cn;
    DROP TABLE #dc;

    /* Kiểm kê cuối tháng: lệch +-1..2, không làm tồn âm, bắt buộc có ghi chú (RB-Q15). */
    SELECT t.ma_sp, t.ma_cn, lech = (r.r2 % 5) - 2 INTO #kk
    FROM #ton t CROSS APPLY seed.rng('kk', t.idx * 100 + @m) r
    WHERE r.r1 % 100 < 35 AND (r.r2 % 5) <> 2 AND t.sl + (r.r2 % 5) - 2 >= 0;
    INSERT #nk SELECT k.ma_sp, k.ma_cn, NULL, NULL, DATEADD(HOUR, 23, @cuoi), 'kiem_ke', k.lech, p.gia_ban, NULL, N'Chênh lệch khi kiểm kê tháng'
    FROM #kk k JOIN dbo.san_pham p ON p.ma_sp = k.ma_sp;
    UPDATE t SET t.sl = t.sl + k.lech FROM #ton t JOIN #kk k ON k.ma_sp = t.ma_sp AND k.ma_cn = t.ma_cn;
    DROP TABLE #kk;

    SET @m += 1;
END

INSERT dbo.nhat_ky_ton_kho(ma_giao_dich, ma_sp, ma_cn, ma_nv, ma_hd, thoi_gian_gd, loai_gd, so_luong_thay_doi, don_gia, ma_phieu, ghi_chu)
SELECT 'NK' + RIGHT('00000000' + CAST(ROW_NUMBER() OVER (ORDER BY tg, ma_sp, ma_cn, loai, sl) AS VARCHAR), 8),
       ma_sp, ma_cn, ma_nv, ma_hd, tg, loai, sl, gia, phieu, ghi_chu
FROM #nk;

/* Tồn cuối lấy thẳng từ tổng nhật ký (RB-Q07), kể cả dòng hoàn rơi sang đầu tháng sau kỳ mô phỏng. */
UPDATE k SET k.so_luong = s.sl
FROM dbo.ton_kho k JOIN (SELECT ma_sp, ma_cn, sl = SUM(sl) FROM #nk GROUP BY ma_sp, ma_cn) s ON s.ma_sp = k.ma_sp AND s.ma_cn = k.ma_cn;

SELECT loai_gd, so_dong = COUNT(*) FROM dbo.nhat_ky_ton_kho GROUP BY loai_gd
UNION ALL SELECT 'TONG', COUNT(*) FROM dbo.nhat_ky_ton_kho;
GO
