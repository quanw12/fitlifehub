USE FitLifeHub;
GO
SET NOCOUNT ON;
/* Bốn truy vấn thống kê của M3/M1. Dữ liệu mẫu kết thúc ngày 2026-10-31 nên mốc "hôm nay"
   được neo ở đó; khi chạy trên dữ liệu thật, đổi @hom_nay thành CONVERT(DATE, SYSDATETIME()). */
DECLARE @hom_nay DATE = '2026-10-31';

/* TK1. Hội viên còn gói sắp hết hạn trong 7 ngày tới, hoặc lần vào gần nhất cách đây trên 24 ngày
   (ngưỡng 24 ngày theo đặc tả M1), để lễ tân/CSKH liên hệ nhắc gia hạn hoặc kéo quay lại. */
SELECT TOP (100)
       d.ma_hv, h.ho_ten, h.sdt, d.ma_cn, d.ma_goi, d.ngay_het_han,
       lv.lan_vao_gan_nhat,
       DATEDIFF(DAY, lv.lan_vao_gan_nhat, @hom_nay) AS so_ngay_vang,
       CASE WHEN d.ngay_het_han BETWEEN @hom_nay AND DATEADD(DAY, 7, @hom_nay) THEN N'Sắp hết hạn'
            ELSE N'Lâu chưa quay lại' END AS ly_do_nhac
FROM dbo.dang_ky_goi d
JOIN dbo.hoi_vien h ON h.ma_hv = d.ma_hv AND h.trang_thai = 'hoat_dong'
OUTER APPLY (SELECT MAX(c.thoi_gian_vao) AS lan_vao_gan_nhat
             FROM dbo.check_in c
             WHERE c.ma_hv = d.ma_hv AND c.ket_qua = 'hop_le' AND c.thoi_gian_vao <= DATEADD(DAY, 1, @hom_nay)) lv
WHERE d.trang_thai = 'con_hieu_luc'
  AND @hom_nay BETWEEN d.ngay_bat_dau AND d.ngay_het_han
  AND (d.ngay_het_han <= DATEADD(DAY, 7, @hom_nay)
       OR lv.lan_vao_gan_nhat IS NULL
       OR lv.lan_vao_gan_nhat < DATEADD(DAY, -24, @hom_nay))
ORDER BY d.ngay_het_han, d.ma_hv;

/* TK2. Tỷ lệ phân bổ hội viên theo hạng thành viên (silver/gold/platinum). */
SELECT t.ma_hang, t.ten_hang, COUNT(*) AS so_hoi_vien,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,2)) AS ty_le_phan_tram
FROM dbo.loyalty_hoi_vien l
JOIN dbo.hang_thanh_vien t ON t.ma_hang = l.ma_hang
GROUP BY t.ma_hang, t.ten_hang, t.nguong_chi_tieu_tu
ORDER BY t.nguong_chi_tieu_tu;

/* TK3. Top 10 gói dịch vụ có doanh thu cao nhất trong 6 tháng gần nhất (chỉ hóa đơn đã thanh toán). */
SELECT TOP (10) g.ma_goi, g.ten_goi, g.loai,
       SUM(ct.thanh_tien) AS doanh_thu, SUM(ct.so_luong) AS so_luot_ban
FROM dbo.chi_tiet_hoa_don ct
JOIN dbo.hoa_don hd ON hd.ma_hd = ct.ma_hd
JOIN dbo.goi_dich_vu g ON g.ma_goi = ct.ma_goi
WHERE ct.loai_dong = 'goi'
  AND hd.trang_thai = 'da_thanh_toan'
  AND hd.ngay_lap >  DATEADD(MONTH, -6, @hom_nay)
  AND hd.ngay_lap <= @hom_nay
GROUP BY g.ma_goi, g.ten_goi, g.loai
ORDER BY doanh_thu DESC;

/* TK4. So sánh doanh thu của 12 chi nhánh trong tháng 10/2026, đọc từ bảng tổng hợp doanh_thu_ngay. */
SELECT cn.ma_cn, cn.ten_cn,
       SUM(d.tong_doanh_thu) AS doanh_thu_thang, SUM(d.so_hoa_don) AS so_hoa_don,
       CAST(100.0 * SUM(d.tong_doanh_thu) / SUM(SUM(d.tong_doanh_thu)) OVER () AS DECIMAL(5,2)) AS ty_trong_phan_tram
FROM dbo.doanh_thu_ngay d
JOIN dbo.chi_nhanh cn ON cn.ma_cn = d.ma_cn
WHERE d.ngay_doanh_thu >= '2026-10-01' AND d.ngay_doanh_thu < '2026-11-01'
GROUP BY cn.ma_cn, cn.ten_cn
ORDER BY doanh_thu_thang DESC;
GO
