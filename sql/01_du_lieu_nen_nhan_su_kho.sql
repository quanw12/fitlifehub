/* =====================================================================
   01_du_lieu_nen_nhan_su_kho.sql (mảng Quân)
   Sinh: chi_nhanh, dich_vu, chi_nhanh_dich_vu, nhan_vien, lich_su_cong_tac,
         san_pham, ton_kho. Dữ liệu tái lập được nhờ seed.rng.
   Kỳ mô phỏng: 01/11/2025 đến 31/10/2026.
   lich_su_cong_tac giữ quy mô thật (mục 2.4.7 báo cáo GĐ1 không nhồi lên 70k).
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
USE FitLifeHub;
SET NOCOUNT ON;

INSERT dbo.chi_nhanh(ma_cn, ten_cn, dia_chi, quan_huyen, thanh_pho, sdt, gio_mo_cua, gio_dong_cua, suc_chua, muc_hoa_hong_moi_buoi)
VALUES
('CN01',N'FitLife Quận 1',      N'12 Nguyễn Huệ',        N'Quận 1',       N'TP. Hồ Chí Minh','02838000001','06:00','22:00',220,120000),
('CN02',N'FitLife Thủ Đức',     N'88 Võ Văn Ngân',       N'Thủ Đức',      N'TP. Hồ Chí Minh','02838000002','06:00','22:00',180,100000),
('CN03',N'FitLife Tân Bình',    N'45 Cộng Hòa',          N'Tân Bình',     N'TP. Hồ Chí Minh','02838000003','06:00','22:00',200,110000),
('CN04',N'FitLife Bình Thạnh',  N'210 Xô Viết Nghệ Tĩnh',N'Bình Thạnh',   N'TP. Hồ Chí Minh','02838000004','06:00','22:00',160,105000),
('CN05',N'FitLife Hoàn Kiếm',   N'9 Tràng Tiền',         N'Hoàn Kiếm',    N'Hà Nội',         '02438000005','06:00','22:00',210,125000),
('CN06',N'FitLife Cầu Giấy',    N'120 Xuân Thủy',        N'Cầu Giấy',     N'Hà Nội',         '02438000006','06:00','22:00',190,110000),
('CN07',N'FitLife Long Biên',   N'33 Nguyễn Văn Cừ',     N'Long Biên',    N'Hà Nội',         '02438000007','06:00','22:00',150,95000),
('CN08',N'FitLife Hải Châu',    N'77 Bạch Đằng',         N'Hải Châu',     N'Đà Nẵng',        '02363800008','06:00','22:00',170,100000),
('CN09',N'FitLife Sơn Trà',     N'15 Võ Nguyên Giáp',    N'Sơn Trà',      N'Đà Nẵng',        '02363800009','06:00','22:00',140,90000),
('CN10',N'FitLife Ninh Kiều',   N'56 Hòa Bình',          N'Ninh Kiều',    N'Cần Thơ',        '02923800010','06:00','22:00',150,90000),
('CN11',N'FitLife Hải Phòng',   N'101 Lạch Tray',        N'Ngô Quyền',    N'Hải Phòng',      '02253800011','06:00','22:00',160,95000),
('CN12',N'FitLife Nha Trang',   N'28 Trần Phú',          N'Nha Trang',    N'Khánh Hòa',      '02583800012','06:00','22:00',130,85000);

INSERT dbo.dich_vu(ma_dv, ten_dv) VALUES ('DV01',N'Gym'),('DV02',N'Yoga'),('DV03',N'GroupX'),('DV04',N'PT 1-1'),('DV05',N'Spa'),('DV06',N'Sauna'),('DV07',N'Cửa hàng');
INSERT dbo.chi_nhanh_dich_vu(ma_cn, ma_dv, ngay_bat_dau)
SELECT c.ma_cn, d.ma_dv, CONVERT(DATE, '20251101') FROM dbo.chi_nhanh c CROSS JOIN dbo.dich_vu d
WHERE d.ma_dv NOT IN ('DV05','DV06') OR RIGHT(c.ma_cn,1) IN ('1','3','5','8','0');

/* ---------- nhan_vien: 300 người (50 HLV, 12 quản lý, 72 lễ tân, 166 bán hàng) ---------- */
DECLARE @ho TABLE(i INT, s NVARCHAR(20));  INSERT @ho  VALUES (0,N'Nguyễn'),(1,N'Trần'),(2,N'Lê'),(3,N'Phạm'),(4,N'Hoàng'),(5,N'Vũ'),(6,N'Đặng'),(7,N'Bùi');
DECLARE @dem TABLE(i INT, s NVARCHAR(20)); INSERT @dem VALUES (0,N'Văn'),(1,N'Thị'),(2,N'Minh'),(3,N'Anh'),(4,N'Quốc'),(5,N'Thu');
DECLARE @ten TABLE(i INT, s NVARCHAR(20)); INSERT @ten VALUES (0,N'An'),(1,N'Bình'),(2,N'Châu'),(3,N'Dũng'),(4,N'Giang'),(5,N'Hà'),(6,N'Khoa'),(7,N'Linh'),(8,N'Mai'),(9,N'Nam'),(10,N'Oanh'),(11,N'Phúc');

SELECT n = s.n,
       ma_nv = 'NV' + RIGHT('0000' + CAST(s.n AS VARCHAR), 4),
       chuc_vu = CASE WHEN s.n <= 50 THEN 'hlv' WHEN s.n <= 62 THEN 'quan_ly_cn' WHEN s.n <= 134 THEN 'le_tan' ELSE 'ban_hang' END,
       cn_goc = CASE WHEN s.n BETWEEN 51 AND 62 THEN s.n - 51 ELSE (s.n - 1) % 12 END,
       ngay_vao = DATEADD(DAY, r.r1 % 1300, CAST('2022-01-01' AS DATE)),
       ngay_nghi = CASE WHEN s.n % 16 = 7 AND s.n NOT BETWEEN 51 AND 62 THEN DATEADD(DAY, r.r2 % 50, CAST('2026-09-01' AS DATE)) END,
       r.r1, r.r2, r.r3, r.r4
INTO #nv FROM seed.so s CROSS APPLY seed.rng('nv', s.n) r WHERE s.n <= 300;

/* Mốc thay đổi: tuyển mới + điều chuyển giữa kỳ (HLV khoảng 120 lượt, nhân viên khác khoảng 120 lượt). */
SELECT DISTINCT v.n, ngay = DATEADD(DAY, r.r2 % 360, CAST('2025-11-03' AS DATE))
INTO #dc
FROM #nv v JOIN seed.so k ON k.n <= CASE WHEN v.chuc_vu = 'hlv' THEN 4 ELSE 1 END
CROSS APPLY seed.rng('dc', v.n * 10 + k.n) r
WHERE v.chuc_vu <> 'quan_ly_cn' AND r.r1 % 100 < CASE WHEN v.chuc_vu = 'hlv' THEN 60 ELSE 50 END;
DELETE d FROM #dc d JOIN #nv v ON v.n = d.n WHERE d.ngay >= v.ngay_nghi;

;WITH moc AS (
    SELECT v.n, v.ngay_vao AS ngay, CAST('tuyen_moi' AS VARCHAR(20)) AS loai FROM #nv v
    UNION ALL SELECT d.n, d.ngay, 'dieu_chuyen' FROM #dc d
), so_dich AS (
    SELECT m.*, dich = CASE WHEN m.loai = 'tuyen_moi' THEN 0 ELSE 1 + r.r3 % 11 END
    FROM moc m CROSS APPLY seed.rng('cn', m.n * 100000 + DATEDIFF(DAY,'2020-01-01',m.ngay)) r
)
SELECT d.n, d.ngay, d.loai,
       cn = (v.cn_goc + SUM(d.dich) OVER (PARTITION BY d.n ORDER BY d.ngay ROWS UNBOUNDED PRECEDING)) % 12,
       ke = LEAD(d.ngay) OVER (PARTITION BY d.n ORDER BY d.ngay)
INTO #gd FROM so_dich d JOIN #nv v ON v.n = d.n;

INSERT dbo.nhan_vien(ma_nv, ho_ten, ngay_sinh, gioi_tinh, cccd, sdt, email, chuc_vu, luong_co_ban, ngay_vao_lam, trang_thai, ma_cn_hien_tai)
SELECT v.ma_nv, CONCAT(h.s, N' ', d.s, N' ', t.s),
       DATEADD(DAY, v.r3 % 9000, CAST('1975-01-01' AS DATE)),
       CASE v.r4 % 2 WHEN 0 THEN 'nam' ELSE 'nu' END,
       '0792' + RIGHT('00000000' + CAST(v.n AS VARCHAR), 8),
       '09' + RIGHT('00000000' + CAST(v.n AS VARCHAR), 8),
       LOWER(v.ma_nv) + '@fitlifehub.example',
       v.chuc_vu,
       CASE v.chuc_vu WHEN 'quan_ly_cn' THEN 25000000 WHEN 'hlv' THEN 12000000 WHEN 'le_tan' THEN 8000000 ELSE 7500000 END + (v.r1 % 20) * 100000,
       v.ngay_vao,
       CASE WHEN v.ngay_nghi IS NULL THEN 'dang_lam' ELSE 'nghi_viec' END,
       CASE WHEN v.ngay_nghi IS NULL THEN 'CN' + RIGHT('0' + CAST(c.cn + 1 AS VARCHAR), 2) END
FROM #nv v
JOIN @ho h ON h.i = v.r1 % 8 JOIN @dem d ON d.i = v.r2 % 6 JOIN @ten t ON t.i = v.r3 % 12
JOIN #gd c ON c.n = v.n AND c.ke IS NULL;

INSERT dbo.lich_su_cong_tac(ma_ls, ma_nv, ma_cn, tu_ngay, den_ngay, chuc_vu, loai_thay_doi)
SELECT 'LS' + RIGHT('000000' + CAST(ROW_NUMBER() OVER (ORDER BY g.n, g.ngay) AS VARCHAR), 6),
       v.ma_nv, 'CN' + RIGHT('0' + CAST(g.cn + 1 AS VARCHAR), 2), g.ngay,
       COALESCE(g.ke, v.ngay_nghi), v.chuc_vu, g.loai
FROM #gd g JOIN #nv v ON v.n = g.n;

/* ---------- san_pham (60 mã) và ton_kho (60 x 12 = 720 dòng, số lượng do script 03 tính) ---------- */
INSERT dbo.san_pham(ma_sp, ten_sp, loai_sp, gia_ban)
SELECT 'SP' + RIGHT('000' + CAST(s.n AS VARCHAR), 3),
       CONCAT(CASE s.n % 4 WHEN 0 THEN N'Whey Protein' WHEN 1 THEN N'Bình nước' WHEN 2 THEN N'Thảm yoga' ELSE N'Phụ kiện tập' END, N' mẫu ', s.n),
       CASE s.n % 4 WHEN 0 THEN 'whey_protein' WHEN 1 THEN 'binh_nuoc' WHEN 2 THEN 'tham_yoga' ELSE 'phu_kien' END,
       CASE s.n % 4 WHEN 0 THEN 900000 + r.r1 % 16 * 50000 WHEN 1 THEN 90000 + r.r1 % 10 * 20000 WHEN 2 THEN 250000 + r.r1 % 12 * 50000 ELSE 120000 + r.r1 % 20 * 20000 END
FROM seed.so s CROSS APPLY seed.rng('sp', s.n) r WHERE s.n <= 60;

INSERT dbo.ton_kho(ma_sp, ma_cn, so_luong, muc_canh_bao)
SELECT p.ma_sp, c.ma_cn, 0, 10 FROM dbo.san_pham p CROSS JOIN dbo.chi_nhanh c;

SELECT bang = 'chi_nhanh', so_dong = COUNT(*) FROM dbo.chi_nhanh
UNION ALL SELECT 'nhan_vien', COUNT(*) FROM dbo.nhan_vien
UNION ALL SELECT 'lich_su_cong_tac', COUNT(*) FROM dbo.lich_su_cong_tac
UNION ALL SELECT 'san_pham', COUNT(*) FROM dbo.san_pham
UNION ALL SELECT 'ton_kho', COUNT(*) FROM dbo.ton_kho;
GO
