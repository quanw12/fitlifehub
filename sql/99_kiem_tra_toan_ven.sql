/* 99_kiem_tra_toan_ven.sql: kiểm tra dữ liệu sinh ra. Mọi dòng so_loi phải bằng 0. */
SET QUOTED_IDENTIFIER ON;
USE FitLifeHub;
SET NOCOUNT ON;

/* Bật lại và kiểm tra toàn bộ FK, CHECK trên dữ liệu đã có. */
DECLARE @so_rang_buoc_khong_tin_cay INT =
    (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted = 1) + (SELECT COUNT(*) FROM sys.check_constraints WHERE is_not_trusted = 1);

DECLARE @kiem TABLE(kiem_tra NVARCHAR(100), so_loi INT);
INSERT @kiem
SELECT N'FK/CHECK không tin cậy', @so_rang_buoc_khong_tin_cay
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
UNION ALL SELECT N'RB-Q17 số lượng xuất lệch dòng bán', COUNT(*)
    FROM (SELECT ma_hd,ma_sp,sl=SUM(CONVERT(BIGINT,so_luong)) FROM dbo.chi_tiet_hoa_don
          WHERE loai_dong='san_pham' GROUP BY ma_hd,ma_sp) c
    FULL JOIN (SELECT ma_hd,ma_sp,sl=-SUM(CONVERT(BIGINT,so_luong_thay_doi)) FROM dbo.nhat_ky_ton_kho
               WHERE loai_gd='xuat_ban' GROUP BY ma_hd,ma_sp) n
      ON n.ma_hd=c.ma_hd AND n.ma_sp=c.ma_sp
    WHERE ISNULL(c.sl,0)<>ISNULL(n.sl,0)
UNION ALL SELECT N'RB-Q17 số lượng hoàn lệch hóa đơn hủy', COUNT(*)
    FROM (SELECT c.ma_hd,c.ma_sp,sl=CASE WHEN h.trang_thai='da_huy' THEN SUM(CONVERT(BIGINT,c.so_luong)) ELSE CONVERT(BIGINT,0) END
          FROM dbo.chi_tiet_hoa_don c JOIN dbo.hoa_don h ON h.ma_hd=c.ma_hd
          WHERE c.loai_dong='san_pham' GROUP BY c.ma_hd,c.ma_sp,h.trang_thai) c
    FULL JOIN (SELECT ma_hd,ma_sp,sl=SUM(CONVERT(BIGINT,so_luong_thay_doi)) FROM dbo.nhat_ky_ton_kho
               WHERE loai_gd='hoan_huy' GROUP BY ma_hd,ma_sp) n
      ON n.ma_hd=c.ma_hd AND n.ma_sp=c.ma_sp
    WHERE ISNULL(c.sl,0)<>ISNULL(n.sl,0)
UNION ALL SELECT N'HD-RB09 NV lập hóa đơn sai chi nhánh', COUNT(*)
    FROM dbo.hoa_don h WHERE NOT EXISTS (SELECT 1 FROM dbo.lich_su_cong_tac l
      WHERE l.ma_nv = h.ma_nv AND l.ma_cn = h.ma_cn AND l.tu_ngay <= h.ngay_lap AND (l.den_ngay IS NULL OR h.ngay_lap < l.den_ngay))
UNION ALL SELECT N'PT-RB14 lịch sai chi nhánh công tác', COUNT(*)
    FROM dbo.lich_hen_pt p WHERE NOT EXISTS (SELECT 1 FROM dbo.lich_su_cong_tac l
      WHERE l.ma_nv = p.ma_nv AND l.ma_cn = p.ma_cn AND l.tu_ngay <= p.ngay_hen AND (l.den_ngay IS NULL OR p.ngay_hen < l.den_ngay))
UNION ALL SELECT N'PT-RB03 trùng slot HLV', COUNT(*)
    FROM (SELECT 1 x FROM dbo.lich_hen_pt WHERE trang_thai='da_dat' GROUP BY ma_khung HAVING COUNT(*) > 1) y
UNION ALL SELECT N'RB05 lịch ngoài hạn gói', COUNT(*)
    FROM dbo.lich_hen_pt p JOIN dbo.dang_ky_goi d ON d.ma_dk = p.ma_dk WHERE p.ngay_hen NOT BETWEEN d.ngay_bat_dau AND d.ngay_het_han
UNION ALL SELECT N'Lịch PT dùng gói khác chi nhánh', COUNT(*)
    FROM dbo.lich_hen_pt p JOIN dbo.dang_ky_goi d ON d.ma_dk=p.ma_dk WHERE p.ma_cn<>d.ma_cn
UNION ALL SELECT N'Khung PT mở sai giờ hoặc nơi công tác', COUNT(*)
    FROM dbo.khung_pt k JOIN dbo.chi_nhanh c ON c.ma_cn=k.ma_cn
    WHERE k.dang_mo=1 AND (k.gio_bat_dau<c.gio_mo_cua
      OR DATEADD(HOUR,1,DATEADD(SECOND,DATEDIFF(SECOND,CONVERT(TIME(0),'00:00'),k.gio_bat_dau),CONVERT(DATETIME2(0),k.ngay)))
         > CASE WHEN c.gio_dong_cua IS NULL THEN DATEADD(DAY,1,CONVERT(DATETIME2(0),k.ngay))
                ELSE DATEADD(SECOND,DATEDIFF(SECOND,CONVERT(TIME(0),'00:00'),c.gio_dong_cua),CONVERT(DATETIME2(0),k.ngay)) END
      OR NOT EXISTS (SELECT 1 FROM dbo.lich_su_cong_tac h WHERE h.ma_nv=k.ma_nv AND h.ma_cn=k.ma_cn
        AND h.chuc_vu='hlv' AND k.ngay>=h.tu_ngay AND (h.den_ngay IS NULL OR k.ngay<h.den_ngay)))
UNION ALL SELECT N'Lễ tân đặt hộ sai chi nhánh hoặc chức vụ', COUNT(*)
    FROM dbo.lich_hen_pt l WHERE l.ma_le_tan_dat IS NOT NULL AND NOT EXISTS (
      SELECT 1 FROM dbo.lich_su_cong_tac h WHERE h.ma_nv=l.ma_le_tan_dat AND h.ma_cn=l.ma_cn
        AND h.chuc_vu='le_tan' AND CONVERT(DATE,l.thoi_gian_tao)>=h.tu_ngay
        AND (h.den_ngay IS NULL OR CONVERT(DATE,l.thoi_gian_tao)<h.den_ngay))
UNION ALL SELECT N'Lịch đang đặt vượt quyền lợi PT', COUNT(*)
    FROM dbo.lich_hen_pt l JOIN dbo.dang_ky_goi d ON d.ma_dk=l.ma_dk
    JOIN dbo.goi_dich_vu g ON g.ma_goi=d.ma_goi
    WHERE l.trang_thai='da_dat' AND (d.trang_thai<>'con_hieu_luc' OR g.loai<>'pt_1_1'
      OR NOT EXISTS (SELECT 1 FROM dbo.khung_pt k WHERE k.ma_khung=l.ma_khung AND k.dang_mo=1)
      OR l.ngay_hen NOT BETWEEN d.ngay_bat_dau AND d.ngay_het_han
      OR d.so_buoi_pt_con_lai IS NULL OR d.so_buoi_pt_con_lai < (
        SELECT COUNT(*) FROM dbo.lich_hen_pt p WHERE p.ma_dk=d.ma_dk AND p.trang_thai='da_dat'))
UNION ALL SELECT N'Đánh giá PT sai hội viên hoặc kết quả', COUNT(*)
    FROM dbo.danh_gia_hlv dg WHERE NOT EXISTS (
      SELECT 1 FROM dbo.buoi_day_pt b JOIN dbo.lich_hen_pt l ON l.ma_lich=b.ma_lich
      JOIN dbo.dang_ky_goi dk ON dk.ma_dk=l.ma_dk
      WHERE b.ma_buoi_day=dg.ma_buoi_day AND dg.ma_hv=dk.ma_hv
        AND b.ket_qua='hoan_thanh' AND l.trang_thai='da_hoan_thanh'
        AND dg.thoi_gian_danh_gia>=b.thoi_gian_kt_thuc_te)
UNION ALL SELECT N'Hội viên có nhiều lượt vào đang mở', COUNT(*)
    FROM (SELECT ma_hv FROM dbo.check_in WHERE ket_qua='hop_le' AND thoi_gian_ra IS NULL GROUP BY ma_hv HAVING COUNT(*)>1) x
UNION ALL SELECT N'Thanh toán thành công lệch hóa đơn', COUNT(*)
    FROM dbo.hoa_don h LEFT JOIN (
        SELECT ma_hd,SUM(so_tien) AS tien FROM dbo.thanh_toan WHERE trang_thai='thanh_cong' GROUP BY ma_hd
    ) t ON t.ma_hd=h.ma_hd
    WHERE (h.trang_thai='da_thanh_toan' AND COALESCE(t.tien,0)<>h.tong_thanh_toan) OR COALESCE(t.tien,0)>h.tong_thanh_toan
UNION ALL SELECT N'Điểm lưu sẵn lệch lịch sử điểm', COUNT(*)
    FROM dbo.loyalty_hoi_vien l LEFT JOIN (
        SELECT ma_hv,SUM(diem_thay_doi) AS diem FROM dbo.lich_su_diem GROUP BY ma_hv
    ) d ON d.ma_hv=l.ma_hv WHERE l.diem_tich_luy<>COALESCE(d.diem,0)
UNION ALL SELECT N'Tổng doanh thu ngày lệch hóa đơn', COUNT(*)
    FROM (SELECT ma_cn,ngay_lap,SUM(tong_thanh_toan) AS tien FROM dbo.hoa_don
          WHERE trang_thai='da_thanh_toan' GROUP BY ma_cn,ngay_lap) h
    FULL JOIN (SELECT ma_cn,ngay_doanh_thu,SUM(tong_doanh_thu) AS tien FROM dbo.doanh_thu_ngay
               GROUP BY ma_cn,ngay_doanh_thu) d ON d.ma_cn=h.ma_cn AND d.ngay_doanh_thu=h.ngay_lap
    WHERE COALESCE(h.tien,0)<>COALESCE(d.tien,0);

SELECT * FROM @kiem ORDER BY kiem_tra;
IF EXISTS(SELECT 1 FROM @kiem WHERE so_loi<>0) THROW 51999,N'Kiểm tra toàn vẹn có sai lệch.',1;

SELECT bang = t.name, so_dong = SUM(p.rows)
FROM sys.tables t JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0,1)
WHERE t.schema_id = 1 GROUP BY t.name ORDER BY so_dong DESC;

SELECT PT_doi_chi_nhanh = COUNT(DISTINCT ma_nv), luot_dieu_chuyen = COUNT(*) FROM dbo.lich_su_cong_tac WHERE chuc_vu = 'hlv' AND loai_thay_doi = 'dieu_chuyen';
GO
