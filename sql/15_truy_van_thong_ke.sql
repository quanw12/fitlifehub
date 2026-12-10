USE FitLifeHub_Demo;
GO
SET NOCOUNT ON;
/* Bốn truy vấn thống kê của M3/M1. Chạy trên CSDL dựng theo README (tools/khoi_tao.ps1 -Database FitLifeHub_Demo),
   cùng CSDL với sql/17 và chương vật lý; dựng tên khác thì sửa dòng USE ở trên.
   Dữ liệu mẫu kết thúc ngày 2026-10-31 nên mốc "hôm nay"
   được neo ở đó; khi chạy trên dữ liệu thật, đổi @hom_nay thành CONVERT(DATE, SYSDATETIME()). */
DECLARE @hom_nay DATE = '2026-10-31';
DECLARE @dau_thang DATE = DATEFROMPARTS(YEAR(@hom_nay), MONTH(@hom_nay), 1);   /* tháng chứa @hom_nay, dùng cho TK4 */
DECLARE @dau_thang_sau DATE = DATEADD(MONTH, 1, @dau_thang);

/* TK1. Hội viên cần liên hệ, mỗi cặp (hội viên, chi nhánh) một dòng vì quyền vào cửa xét theo chi nhánh (sp_check_in):
   - "Sắp hết hạn": mọi gói còn hiệu lực của hội viên tại chi nhánh đó đều hết hạn trong 7 ngày tới (lấy gói hết hạn muộn nhất);
   - "Chưa vào lần nào" / "Lâu chưa quay lại": quá 24 ngày (ngưỡng đặc tả M1) hội viên không có lượt vào hợp lệ ở BẤT KỲ chi nhánh nào.
     Chủ ý xét vắng mặt theo hội viên, không theo chi nhánh: người tập đều ở CN01 không bị gọi "lâu chưa quay lại" vì ít ghé CN02.
     Nên lan_vao_gan_nhat và so_ngay_vang là của hội viên (mọi chi nhánh), cùng giá trị trên các dòng của một người.
     Ngày vắng tính từ ngày muộn hơn giữa lần vào gần nhất và ngày bắt đầu sớm nhất trong các gói còn hiệu lực
     (GREATEST bỏ qua NULL): người vừa mua gói, kể cả người quay lại sau thời gian dài, không bị nhắc;
     người giữ gói lâu mà không đến vẫn bị nhắc dù vừa mua thêm gói mới.
   Chỉ xét gói có thời hạn (thoi_han_thang IS NOT NULL): vé lẻ như Spa hết hạn ngay trong ngày nên không cần nhắc gia hạn.
   Không giới hạn TOP để nhóm vắng mặt không bị nhóm sắp hết hạn đẩy ra ngoài. */
WITH goi AS (
    SELECT d.ma_hv, d.ma_cn, d.ma_goi, d.ngay_het_han,
           MIN(d.ngay_bat_dau) OVER (PARTITION BY d.ma_hv) AS bat_dau_som_nhat,
           ROW_NUMBER() OVER (PARTITION BY d.ma_hv, d.ma_cn ORDER BY d.ngay_het_han DESC, d.ma_dk DESC) AS thu_tu
    FROM dbo.dang_ky_goi d
    JOIN dbo.goi_dich_vu gd ON gd.ma_goi = d.ma_goi AND gd.thoi_han_thang IS NOT NULL
    WHERE d.trang_thai = 'con_hieu_luc'
      AND @hom_nay BETWEEN d.ngay_bat_dau AND d.ngay_het_han
)
SELECT g.ma_hv, h.ho_ten, h.sdt, g.ma_cn, g.ma_goi, g.ngay_het_han,
       lv.lan_vao_gan_nhat,
       DATEDIFF(DAY, GREATEST(lv.lan_vao_gan_nhat, g.bat_dau_som_nhat), @hom_nay) AS so_ngay_vang,
       CASE WHEN g.ngay_het_han <= DATEADD(DAY, 7, @hom_nay) THEN N'Sắp hết hạn'
            WHEN lv.lan_vao_gan_nhat IS NULL THEN N'Chưa vào lần nào'
            ELSE N'Lâu chưa quay lại' END AS ly_do_nhac
FROM goi g
JOIN dbo.hoi_vien h ON h.ma_hv = g.ma_hv AND h.trang_thai = 'hoat_dong'
OUTER APPLY (SELECT MAX(c.thoi_gian_vao) AS lan_vao_gan_nhat
             FROM dbo.check_in c
             WHERE c.ma_hv = g.ma_hv AND c.ket_qua = 'hop_le' AND c.thoi_gian_vao < DATEADD(DAY, 1, @hom_nay)) lv
WHERE g.thu_tu = 1
  AND (g.ngay_het_han <= DATEADD(DAY, 7, @hom_nay)
       OR GREATEST(lv.lan_vao_gan_nhat, g.bat_dau_som_nhat) < DATEADD(DAY, -24, @hom_nay))
ORDER BY CASE WHEN g.ngay_het_han <= DATEADD(DAY, 7, @hom_nay) THEN 0 ELSE 1 END, g.ngay_het_han, g.ma_hv, g.ma_cn;

/* TK2. Tỷ lệ phân bổ hội viên đang hoạt động theo hạng thành viên (silver/gold/platinum).
   Cùng bộ lọc trang_thai = 'hoat_dong' với TK1, nhưng tính mọi hội viên có dòng loyalty, không chỉ người còn gói.
   Đọc ảnh chụp loyalty_hoi_vien do job sp_lam_moi_loyalty tính tới ngày chạy job, không theo @hom_nay. */
SELECT t.ma_hang, t.ten_hang, COUNT(*) AS so_hoi_vien,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,2)) AS ty_le_phan_tram
FROM dbo.loyalty_hoi_vien l
JOIN dbo.hoi_vien h ON h.ma_hv = l.ma_hv AND h.trang_thai = 'hoat_dong'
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
ORDER BY doanh_thu DESC, g.ma_goi;

/* TK4. So sánh doanh thu của 12 chi nhánh trong tháng chứa @hom_nay (10/2026 với dữ liệu mẫu). Doanh thu đọc từ bảng tổng hợp doanh_thu_ngay;
   số hóa đơn đếm từ hoa_don vì doanh_thu_ngay.so_hoa_don đếm riêng từng loại dịch vụ (hóa đơn hỗn hợp tính 2 lần).
   Chi nhánh không có dòng tổng hợp trong tháng vẫn hiện, doanh thu 0; tỷ trọng là NULL khi tổng doanh thu cả tháng bằng 0. */
SELECT cn.ma_cn, cn.ten_cn,
       ISNULL(dt.doanh_thu_thang, 0) AS doanh_thu_thang, ISNULL(hd.so_hoa_don, 0) AS so_hoa_don,
       CAST(100.0 * ISNULL(dt.doanh_thu_thang, 0) / NULLIF(SUM(ISNULL(dt.doanh_thu_thang, 0)) OVER (), 0) AS DECIMAL(5,2)) AS ty_trong_phan_tram
FROM dbo.chi_nhanh cn
LEFT JOIN (SELECT ma_cn, SUM(tong_doanh_thu) AS doanh_thu_thang
      FROM dbo.doanh_thu_ngay
      WHERE ngay_doanh_thu >= @dau_thang AND ngay_doanh_thu < @dau_thang_sau
      GROUP BY ma_cn) dt ON dt.ma_cn = cn.ma_cn
LEFT JOIN (SELECT ma_cn, COUNT(*) AS so_hoa_don
           FROM dbo.hoa_don
           WHERE trang_thai = 'da_thanh_toan' AND ngay_lap >= @dau_thang AND ngay_lap < @dau_thang_sau
           GROUP BY ma_cn) hd ON hd.ma_cn = cn.ma_cn
ORDER BY ISNULL(dt.doanh_thu_thang, 0) DESC;
GO
