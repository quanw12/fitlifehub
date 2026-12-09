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

/* TK3. Top 10 gói dịch vụ có doanh thu cao nhất trong 6 tháng gần nhất (chỉ hóa đơn đã thanh toán).
   Doanh thu là phần đã phân bổ giảm giá (tvf_tien_dong_hoa_don), cùng cách tính với báo cáo doanh thu ngày. */
SELECT TOP (10) g.ma_goi, g.ten_goi, g.loai,
       SUM(t.tien) AS doanh_thu, SUM(ct.so_luong) AS so_luot_ban
FROM dbo.hoa_don hd
CROSS APPLY dbo.tvf_tien_dong_hoa_don(hd.ma_hd) t
JOIN dbo.chi_tiet_hoa_don ct ON ct.ma_hd = hd.ma_hd AND ct.stt = t.stt
JOIN dbo.goi_dich_vu g ON g.ma_goi = ct.ma_goi
WHERE ct.loai_dong = 'goi'
  AND hd.trang_thai = 'da_thanh_toan'
  AND hd.ngay_lap >  DATEADD(MONTH, -6, @hom_nay)
  AND hd.ngay_lap <= @hom_nay
GROUP BY g.ma_goi, g.ten_goi, g.loai
ORDER BY doanh_thu DESC;

/* TK4. So sánh doanh thu của 12 chi nhánh trong tháng 10/2026. Doanh thu đọc từ bảng tổng hợp doanh_thu_ngay;
   số hóa đơn đếm từ hoa_don vì doanh_thu_ngay.so_hoa_don đếm riêng từng loại dịch vụ (hóa đơn hỗn hợp tính 2 lần).
   Tỷ trọng là NULL khi tổng doanh thu cả tháng bằng 0. */
SELECT cn.ma_cn, cn.ten_cn,
       dt.doanh_thu_thang, ISNULL(hd.so_hoa_don, 0) AS so_hoa_don,
       CAST(100.0 * dt.doanh_thu_thang / NULLIF(SUM(dt.doanh_thu_thang) OVER (), 0) AS DECIMAL(5,2)) AS ty_trong_phan_tram
FROM dbo.chi_nhanh cn
JOIN (SELECT ma_cn, SUM(tong_doanh_thu) AS doanh_thu_thang
      FROM dbo.doanh_thu_ngay
      WHERE ngay_doanh_thu >= '2026-10-01' AND ngay_doanh_thu < '2026-11-01'
      GROUP BY ma_cn) dt ON dt.ma_cn = cn.ma_cn
LEFT JOIN (SELECT ma_cn, COUNT(*) AS so_hoa_don
           FROM dbo.hoa_don
           WHERE trang_thai = 'da_thanh_toan' AND ngay_lap >= '2026-10-01' AND ngay_lap < '2026-11-01'
           GROUP BY ma_cn) hd ON hd.ma_cn = cn.ma_cn
ORDER BY dt.doanh_thu_thang DESC;
GO
