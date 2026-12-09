/* Benchmark mảng Thanh (M3), trạng thái SAU. Chạy bằng tools/benchmark.py, xem docs/CHUONG_VAT_LY_MANG_THANH.md, mục 5.
   Mã QH01–QH04 có cùng id ở hai file; chỉ khác câu SQL (gợi ý chỉ mục hoặc bảng tổng hợp). */
--@id QH01 | Cao, mỗi lượt quét thẻ vào cửa (VĐ1) | Kiểm quyền vào cửa của một hội viên
DECLARE @hv VARCHAR(20), @cn VARCHAR(20);
SELECT TOP (1) @hv = d.ma_hv, @cn = MIN(d.ma_cn)
FROM dbo.dang_ky_goi d JOIN dbo.hoi_vien h ON h.ma_hv = d.ma_hv
WHERE d.trang_thai = 'con_hieu_luc' AND h.trang_thai = 'hoat_dong'
  AND CONVERT(DATE, SYSDATETIME()) BETWEEN d.ngay_bat_dau AND d.ngay_het_han
GROUP BY d.ma_hv ORDER BY d.ma_hv;
SELECT CONVERT(INT, CASE WHEN EXISTS (
    SELECT 1 FROM dbo.dang_ky_goi d WITH (INDEX(ix_dk_check_in))
    WHERE d.ma_hv = @hv AND d.ma_cn = @cn AND d.trang_thai = 'con_hieu_luc'
      AND CONVERT(DATE, SYSDATETIME()) BETWEEN d.ngay_bat_dau AND d.ngay_het_han
) THEN 1 ELSE 0 END);
GO

--@id QH02 | Thấp, xem báo cáo lấp đầy theo tháng (VĐ3) | Đọc lượt check-in của một chi nhánh trong tháng (phần đọc bảng check_in của sp_lap_day)
DECLARE @ma_cn VARCHAR(20) = 'CN01', @tu DATE = '2026-10-01', @den DATE = '2026-11-01';
SELECT so_luot = COUNT(*), dau = MIN(i.thoi_gian_vao),
       cuoi = MAX(COALESCE(i.thoi_gian_ra, CONVERT(DATETIME2(0), DATEADD(DAY, 1, CONVERT(DATE, i.thoi_gian_vao)))))
FROM dbo.check_in i WITH (INDEX(ix_check_in_cua_gio)) JOIN dbo.cua_kiem_soat c ON c.ma_cua = i.ma_cua
WHERE c.ma_cn = @ma_cn AND i.ket_qua = 'hop_le'
  AND i.thoi_gian_vao >= DATEADD(DAY, -1, CONVERT(DATETIME2(0), @tu)) AND i.thoi_gian_vao < @den;
GO

--@id QH03 | Thấp, báo cáo doanh thu chi nhánh theo tháng (VĐ3) | Doanh thu CN01 tháng 10 theo loại dịch vụ
SELECT loai_dich_vu, SUM(tong_doanh_thu), SUM(so_hoa_don)
FROM dbo.doanh_thu_ngay WHERE ma_cn = 'CN01' AND ngay_doanh_thu >= '2026-10-01' AND ngay_doanh_thu < '2026-11-01'
GROUP BY loai_dich_vu ORDER BY loai_dich_vu;
GO

--@id QH04 | Trung bình, xét hạng thành viên (VĐ4) | Chi tiêu 12 tháng, điểm và hạng của 500 hội viên
WITH mau AS (SELECT TOP (500) ma_hv FROM dbo.hoi_vien ORDER BY ma_hv)
SELECT m.ma_hv, l.tong_chi_tieu_12t, l.diem_tich_luy, l.ma_hang FROM mau m
JOIN dbo.loyalty_hoi_vien l ON l.ma_hv = m.ma_hv ORDER BY m.ma_hv;
GO
