/* 99_kiem_tra_toan_ven.sql: kiểm tra dữ liệu sinh ra. Mọi dòng so_loi phải bằng 0. */
SET QUOTED_IDENTIFIER ON;
USE FitLifeHub;
SET NOCOUNT ON;

/* Bật lại và kiểm tra toàn bộ FK, CHECK trên dữ liệu đã có. */
DECLARE @so_rang_buoc_khong_tin_cay INT =
    (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted = 1) + (SELECT COUNT(*) FROM sys.check_constraints WHERE is_not_trusted = 1);

SELECT kiem_tra = N'FK/CHECK không tin cậy', so_loi = @so_rang_buoc_khong_tin_cay
UNION ALL SELECT N'RB-Q02 chồng khoảng công tác', COUNT(*)
    FROM dbo.lich_su_cong_tac a JOIN dbo.lich_su_cong_tac b ON a.ma_nv = b.ma_nv AND a.ma_ls < b.ma_ls
    WHERE a.tu_ngay < ISNULL(b.den_ngay,'9999-12-31') AND b.tu_ngay < ISNULL(a.den_ngay,'9999-12-31')
UNION ALL SELECT N'RB-Q01 nhiều giai đoạn đang mở', COUNT(*)
    FROM (SELECT ma_nv FROM dbo.lich_su_cong_tac WHERE den_ngay IS NULL GROUP BY ma_nv HAVING COUNT(*) > 1) x
UNION ALL SELECT N'RB-Q12 ma_cn_hien_tai lệch giai đoạn mở', COUNT(*)
    FROM dbo.nhan_vien v LEFT JOIN dbo.lich_su_cong_tac l ON l.ma_nv = v.ma_nv AND l.den_ngay IS NULL
    WHERE ISNULL(v.ma_cn_hien_tai,'') <> ISNULL(l.ma_cn,'')
UNION ALL SELECT N'RB-Q07 ton_kho lệch tổng nhật ký', COUNT(*)
    FROM dbo.ton_kho t LEFT JOIN (SELECT ma_sp, ma_cn, s = SUM(so_luong_thay_doi) FROM dbo.nhat_ky_ton_kho GROUP BY ma_sp, ma_cn) n
      ON n.ma_sp = t.ma_sp AND n.ma_cn = t.ma_cn
    WHERE t.so_luong <> ISNULL(n.s, 0)
UNION ALL SELECT N'RB-Q06 tồn lũy kế bị âm', COUNT(*)
    FROM (SELECT lk = SUM(so_luong_thay_doi) OVER (PARTITION BY ma_sp, ma_cn ORDER BY thoi_gian_gd, ma_giao_dich ROWS UNBOUNDED PRECEDING) FROM dbo.nhat_ky_ton_kho) x WHERE lk < 0
UNION ALL SELECT N'RB-Q08 phiếu điều chuyển không đối xứng', COUNT(*)
    FROM (
        SELECT ma_phieu FROM dbo.nhat_ky_ton_kho WHERE loai_gd = 'dieu_chuyen'
        GROUP BY ma_phieu
        HAVING ma_phieu IS NULL OR COUNT(*) <> 2 OR SUM(CONVERT(BIGINT, so_luong_thay_doi)) <> 0
            OR COUNT(DISTINCT ma_sp) <> 1 OR COUNT(DISTINCT ma_cn) <> 2
    ) x
UNION ALL SELECT N'RB-Q17 dòng xuất lệch hóa đơn', COUNT(*)
    FROM dbo.nhat_ky_ton_kho n JOIN dbo.hoa_don h ON h.ma_hd = n.ma_hd
    WHERE n.loai_gd IN ('xuat_ban','hoan_huy') AND (n.ma_cn <> h.ma_cn OR n.ma_nv IS NULL OR n.ma_nv <> h.ma_nv)
UNION ALL SELECT N'HD-RB09 NV lập hóa đơn sai chi nhánh', COUNT(*)
    FROM dbo.hoa_don h WHERE NOT EXISTS (SELECT 1 FROM dbo.lich_su_cong_tac l
      WHERE l.ma_nv = h.ma_nv AND l.ma_cn = h.ma_cn AND l.tu_ngay <= h.ngay_lap AND (l.den_ngay IS NULL OR h.ngay_lap < l.den_ngay))
UNION ALL SELECT N'PT-RB14 lịch sai chi nhánh công tác', COUNT(*)
    FROM dbo.lich_hen_pt p WHERE NOT EXISTS (SELECT 1 FROM dbo.lich_su_cong_tac l
      WHERE l.ma_nv = p.ma_nv AND l.ma_cn = p.ma_cn AND l.tu_ngay <= p.ngay_hen AND (l.den_ngay IS NULL OR p.ngay_hen < l.den_ngay))
UNION ALL SELECT N'PT-RB03 trùng slot HLV', COUNT(*)
    FROM (SELECT 1 x FROM dbo.lich_hen_pt GROUP BY ma_nv, ngay_hen, gio_bat_dau HAVING COUNT(*) > 1) y
UNION ALL SELECT N'RB05 lịch ngoài hạn gói', COUNT(*)
    FROM dbo.lich_hen_pt p JOIN dbo.dang_ky_goi d ON d.ma_dk = p.ma_dk WHERE p.ngay_hen NOT BETWEEN d.ngay_bat_dau AND d.ngay_het_han;

SELECT bang = t.name, so_dong = SUM(p.rows)
FROM sys.tables t JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0,1)
WHERE t.schema_id = 1 GROUP BY t.name ORDER BY so_dong DESC;

SELECT PT_doi_chi_nhanh = COUNT(DISTINCT ma_nv), luot_dieu_chuyen = COUNT(*) FROM dbo.lich_su_cong_tac WHERE chuc_vu = 'hlv' AND loai_thay_doi = 'dieu_chuyen';
GO
