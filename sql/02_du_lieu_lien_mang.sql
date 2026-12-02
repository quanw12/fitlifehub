/* =====================================================================
   Dữ liệu nền liên mảng cho M1, M2, M3 và M4.
   Chạy sau 01. Lịch PT dùng đăng ký mua ở cùng chi nhánh.
   Các script 10, 13, 22 và 32 bổ sung cổng, lượt quét, thanh toán, điểm và đánh giá.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
USE FitLifeHub;
SET NOCOUNT ON;

INSERT dbo.goi_dich_vu(ma_goi, ten_goi, loai, thoi_han_thang, so_buoi_pt, gia_tien) VALUES
('GOI01',N'Gym 3 tháng','gym',3,NULL,2400000),('GOI02',N'Gym 6 tháng','gym',6,NULL,4300000),('GOI03',N'Gym 12 tháng','gym',12,NULL,7800000),
('GOI04',N'Yoga 3 tháng','yoga',3,NULL,2700000),('GOI05',N'GroupX 3 tháng','groupx',3,NULL,2600000),
('GOI06',N'PT 12 buổi','pt_1_1',3,12,6000000),('GOI07',N'PT 24 buổi','pt_1_1',6,24,11000000),('GOI08',N'PT 36 buổi','pt_1_1',12,36,15500000),
('GOI09',N'Vé Spa lẻ','spa',NULL,NULL,450000);

INSERT dbo.hoi_vien(ma_hv, ho_ten, sdt, cccd, gioi_tinh, ngay_sinh, ngay_dang_ky, trang_thai)
SELECT 'HV' + RIGHT('000000' + CAST(s.n AS VARCHAR), 6), CONCAT(N'Hội viên ', s.n),
       '08' + RIGHT('00000000' + CAST(s.n AS VARCHAR), 8), '0793' + RIGHT('00000000' + CAST(s.n AS VARCHAR), 8),
       CASE r.r1 % 2 WHEN 0 THEN 'nam' ELSE 'nu' END,
       DATEADD(DAY, r.r2 % 10000, CAST('1975-01-01' AS DATE)),
       DATEADD(DAY, r.r3 % 600, CAST('2024-01-01' AS DATE)), 'hoat_dong'
FROM seed.so s CROSS APPLY seed.rng('hv', s.n) r WHERE s.n <= 6000;

INSERT dbo.hlv(ma_nv, chuyen_mon)
SELECT ma_nv, CASE RIGHT(ma_nv,1) WHEN '0' THEN N'Yoga' WHEN '5' THEN N'Giảm cân' ELSE N'Tăng cơ' END FROM dbo.nhan_vien WHERE chuc_vu = 'hlv';

/* Nhân viên bán hàng, lễ tân có mặt tại mỗi chi nhánh mỗi ngày (HD-RB09). */
SELECT l.ma_cn, ngay = d.ngay, l.ma_nv, rn = ROW_NUMBER() OVER (PARTITION BY l.ma_cn, d.ngay ORDER BY l.ma_nv)
INTO #nv_ngay
FROM (SELECT ngay = DATEADD(DAY, n - 1, CAST('2025-11-01' AS DATE)) FROM seed.so WHERE n <= 365) d
JOIN dbo.lich_su_cong_tac l ON l.chuc_vu IN ('le_tan','ban_hang') AND l.tu_ngay <= d.ngay AND (l.den_ngay IS NULL OR d.ngay < l.den_ngay);
CREATE UNIQUE CLUSTERED INDEX c ON #nv_ngay(ma_cn, ngay, rn);
SELECT ma_cn, ngay, sl = COUNT(*) INTO #nv_dem FROM #nv_ngay GROUP BY ma_cn, ngay;
CREATE UNIQUE CLUSTERED INDEX c ON #nv_dem(ma_cn, ngay);

/* Hóa đơn bán lẻ: 50.000 hóa đơn; 1,5% đã hủy. */
SELECT s.n, ma_hd = 'HD' + RIGHT('0000000' + CAST(s.n AS VARCHAR), 7),
       ngay = DATEADD(DAY, r.r1 % 365, CAST('2025-11-01' AS DATE)),
       ma_cn = 'CN' + RIGHT('0' + CAST(r.r2 % 12 + 1 AS VARCHAR), 2),
       ma_hv = 'HV' + RIGHT('000000' + CAST(r.r3 % 6000 + 1 AS VARCHAR), 6),
       huy = CASE WHEN r.r4 % 1000 < 15 THEN 1 ELSE 0 END, r.r4
INTO #hd FROM seed.so s CROSS APPLY seed.rng('hd', s.n) r WHERE s.n <= 50000;

SELECT h.ma_hd, stt = k.n, ma_sp = 'SP' + RIGHT('000' + CAST((r.r1 % 60) * (r.r2 % 60) / 60 + 1 AS VARCHAR), 3), so_luong = r.r3 % 3 + 1
INTO #dong
FROM #hd h JOIN seed.so k ON k.n <= 1 + CASE WHEN h.r4 % 3 = 0 THEN 1 ELSE 0 END
CROSS APPLY seed.rng('dong', h.n * 10 + k.n) r;

SELECT d.ma_hd, tong = SUM(d.so_luong * p.gia_ban) INTO #tong FROM #dong d JOIN dbo.san_pham p ON p.ma_sp = d.ma_sp GROUP BY d.ma_hd;

INSERT dbo.hoa_don(ma_hd, ngay_lap, ma_hv, ma_cn, ma_nv, tong_tien, giam_gia, tong_thanh_toan, trang_thai, ly_do_huy, thoi_gian_huy)
SELECT h.ma_hd, h.ngay, h.ma_hv, h.ma_cn, n.ma_nv, t.tong, 0, t.tong,
       CASE h.huy WHEN 1 THEN 'da_huy' ELSE 'da_thanh_toan' END,
       CASE h.huy WHEN 1 THEN N'Khách đổi ý' END,
       CASE h.huy WHEN 1 THEN DATEADD(HOUR, 30, CAST(h.ngay AS DATETIME2(0))) END
FROM #hd h JOIN #tong t ON t.ma_hd = h.ma_hd
JOIN #nv_dem c ON c.ma_cn = h.ma_cn AND c.ngay = h.ngay
JOIN #nv_ngay n ON n.ma_cn = h.ma_cn AND n.ngay = h.ngay AND n.rn = h.r4 % c.sl + 1;

INSERT dbo.chi_tiet_hoa_don(ma_cthd, ma_hd, stt, loai_dong, ma_sp, so_luong, don_gia, thanh_tien)
SELECT 'CT' + RIGHT('0000000' + CAST(ROW_NUMBER() OVER (ORDER BY d.ma_hd, d.stt) AS VARCHAR), 7),
       d.ma_hd, d.stt, 'san_pham', d.ma_sp, d.so_luong, p.gia_ban, d.so_luong * p.gia_ban
FROM #dong d JOIN dbo.san_pham p ON p.ma_sp = d.ma_sp;

/* Đăng ký gói PT: 8.400 gói, mỗi tháng 700 gói, bắt đầu trong 3 ngày đầu tháng. */
SELECT s.n, thang = (s.n - 1) % 12,
       ma_hd = 'HP' + RIGHT('0000000' + CAST(s.n AS VARCHAR), 7),
       ma_cthd = 'CP' + RIGHT('0000000' + CAST(s.n AS VARCHAR), 7),
       ma_dk = 'DK' + RIGHT('000000' + CAST(s.n AS VARCHAR), 6),
       ma_goi = 'GOI0' + CAST(6 + r.r1 % 3 AS VARCHAR),
       ma_hv = 'HV' + RIGHT('000000' + CAST(r.r2 % 6000 + 1 AS VARCHAR), 6),
       ma_cn = 'CN' + RIGHT('0' + CAST(r.r3 % 12 + 1 AS VARCHAR), 2),
       ngay = DATEADD(DAY, r.r4 % 3, DATEADD(MONTH, (s.n - 1) % 12, CAST('2025-11-01' AS DATE))), r.r4
INTO #pt FROM seed.so s CROSS APPLY seed.rng('pt', s.n) r WHERE s.n <= 8400;

INSERT dbo.hoa_don(ma_hd, ngay_lap, ma_hv, ma_cn, ma_nv, tong_tien, giam_gia, tong_thanh_toan, trang_thai)
SELECT p.ma_hd, p.ngay, p.ma_hv, p.ma_cn, n.ma_nv, g.gia_tien, 0, g.gia_tien, 'da_thanh_toan'
FROM #pt p JOIN dbo.goi_dich_vu g ON g.ma_goi = p.ma_goi
JOIN #nv_dem c ON c.ma_cn = p.ma_cn AND c.ngay = p.ngay
JOIN #nv_ngay n ON n.ma_cn = p.ma_cn AND n.ngay = p.ngay AND n.rn = p.r4 % c.sl + 1;

INSERT dbo.chi_tiet_hoa_don(ma_cthd, ma_hd, stt, loai_dong, ma_goi, so_luong, don_gia, thanh_tien)
SELECT p.ma_cthd, p.ma_hd, 1, 'goi', p.ma_goi, 1, g.gia_tien, g.gia_tien FROM #pt p JOIN dbo.goi_dich_vu g ON g.ma_goi = p.ma_goi;

/* Lịch hẹn: mỗi HLV, mỗi ngày đang công tác, giữ khoảng 32% trong 16 slot 06h-21h. */
SELECT l.ma_nv, l.ma_cn, ngay = d.ngay, gio = DATEADD(HOUR, 5 + k.n, CAST('00:00' AS TIME(0))),
       rr = r.r2 % 100, bucket = DATEDIFF(MONTH, '2025-11-01', DATEADD(DAY, -4, d.ngay)), r.r3
INTO #lh
FROM (SELECT ngay = DATEADD(DAY, n - 1, CAST('2025-11-05' AS DATE)) FROM seed.so WHERE n <= 361) d
JOIN dbo.lich_su_cong_tac l ON l.chuc_vu = 'hlv' AND l.tu_ngay <= d.ngay AND (l.den_ngay IS NULL OR d.ngay < l.den_ngay)
JOIN seed.so k ON k.n <= 16
CROSS APPLY seed.rng('lh', CAST(RIGHT(l.ma_nv, 4) AS BIGINT) * 10000000 + DATEDIFF(DAY, '2025-01-01', d.ngay) * 100 + k.n) r
WHERE r.r1 % 100 < 32;

SELECT h.*, ma_lich = 'LH' + RIGHT('0000000' + CAST(ROW_NUMBER() OVER (ORDER BY h.ngay, h.gio, h.ma_nv) AS VARCHAR), 7),
       tt = ROW_NUMBER() OVER (PARTITION BY h.bucket,h.ma_cn ORDER BY h.r3, h.ma_nv, h.ngay, h.gio)
INTO #lh2 FROM #lh h;

SELECT p.thang,p.ma_cn,p.ma_dk,rn=ROW_NUMBER() OVER (PARTITION BY p.thang,p.ma_cn ORDER BY p.n)
INTO #goi_cn FROM #pt p JOIN dbo.chi_tiet_hoa_don c ON c.ma_cthd=p.ma_cthd;
CREATE UNIQUE CLUSTERED INDEX ix_goi_cn ON #goi_cn(thang,ma_cn,rn);
SELECT thang,ma_cn,sl=COUNT(*) INTO #goi_dem FROM #goi_cn GROUP BY thang,ma_cn;
SELECT l.*,g.ma_dk INTO #lh_goi
FROM #lh2 l JOIN #goi_dem d ON d.thang=l.bucket AND d.ma_cn=l.ma_cn
JOIN #goi_cn g ON g.thang=d.thang AND g.ma_cn=d.ma_cn AND g.rn=(l.tt-1)%d.sl+1
WHERE l.tt<=12*d.sl;

SELECT ma_dk,da_dung=SUM(CASE WHEN rr<92 THEN 1 ELSE 0 END)
INTO #dung FROM #lh_goi GROUP BY ma_dk;

INSERT dbo.dang_ky_goi(ma_dk, ma_hv, ma_goi, ma_cthd, ngay_bat_dau, ngay_het_han, so_buoi_pt_con_lai, trang_thai)
SELECT p.ma_dk, p.ma_hv, p.ma_goi, p.ma_cthd, p.ngay, DATEADD(MONTH, g.thoi_han_thang, p.ngay),
       g.so_buoi_pt - ISNULL(d.da_dung, 0),
       CASE WHEN DATEADD(MONTH, g.thoi_han_thang, p.ngay) < '2026-11-01' THEN 'het_han' ELSE 'con_hieu_luc' END
FROM #pt p JOIN dbo.goi_dich_vu g ON g.ma_goi = p.ma_goi
JOIN dbo.chi_tiet_hoa_don c ON c.ma_cthd=p.ma_cthd
LEFT JOIN #dung d ON d.ma_dk = p.ma_dk;

INSERT dbo.lich_hen_pt(ma_lich, ma_dk, ma_cn, ma_nv, ngay_hen, gio_bat_dau, trang_thai, thoi_gian_tao, thoi_gian_huy)
SELECT l.ma_lich, l.ma_dk,
       l.ma_cn, l.ma_nv, l.ngay, l.gio,
       CASE WHEN l.rr < 88 THEN 'da_hoan_thanh' WHEN l.rr < 92 THEN 'vang_mat' WHEN l.rr < 97 THEN 'hoi_vien_huy' ELSE 'hlv_huy' END,
       DATEADD(DAY, -2, CAST(l.ngay AS DATETIME2(0))),
       CASE WHEN l.rr >= 92 THEN DATEADD(DAY, -1, CAST(l.ngay AS DATETIME2(0))) END
FROM #lh_goi l;

/* Buổi dạy: 1,5% buổi diễn ra ở chi nhánh khác chi nhánh công tác (dạy thay), phục vụ đối soát RB-Q14. */
INSERT dbo.buoi_day_pt(ma_buoi_day, ma_lich, ma_nv, ma_cn, thoi_gian_bd_thuc_te, thoi_gian_kt_thuc_te, ket_qua, quyen_loi_da_su_dung)
SELECT 'BD' + RIGHT('0000000' + CAST(ROW_NUMBER() OVER (ORDER BY l.ma_lich) AS VARCHAR), 7),
       l.ma_lich, l.ma_nv,
       CASE WHEN x.r1 % 1000 < 15 THEN 'CN' + RIGHT('0' + CAST((CAST(RIGHT(l.ma_cn,2) AS INT) + x.r2 % 11) % 12 + 1 AS VARCHAR), 2) ELSE l.ma_cn END,
       DATEADD(MINUTE, x.r3 % 10, DATEADD(SECOND, DATEDIFF(SECOND,'00:00',l.gio), CAST(l.ngay AS DATETIME2(0)))),
       DATEADD(MINUTE, 60 + x.r3 % 10, DATEADD(SECOND, DATEDIFF(SECOND,'00:00',l.gio), CAST(l.ngay AS DATETIME2(0)))),
       CASE l.rr WHEN 88 THEN 'vang_mat' WHEN 89 THEN 'vang_mat' WHEN 90 THEN 'vang_mat' WHEN 91 THEN 'vang_mat' ELSE 'hoan_thanh' END, 1
FROM #lh_goi l CROSS APPLY seed.rng('bd', CAST(SUBSTRING(l.ma_lich,3,7) AS BIGINT)) x
WHERE l.rr < 92;

SELECT bang = 'hoi_vien', so_dong = COUNT(*) FROM dbo.hoi_vien
UNION ALL SELECT 'hoa_don', COUNT(*) FROM dbo.hoa_don
UNION ALL SELECT 'chi_tiet_hoa_don', COUNT(*) FROM dbo.chi_tiet_hoa_don
UNION ALL SELECT 'dang_ky_goi', COUNT(*) FROM dbo.dang_ky_goi
UNION ALL SELECT 'lich_hen_pt', COUNT(*) FROM dbo.lich_hen_pt
UNION ALL SELECT 'buoi_day_pt', COUNT(*) FROM dbo.buoi_day_pt;
GO
