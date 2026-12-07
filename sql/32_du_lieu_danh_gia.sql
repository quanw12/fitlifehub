USE FitLifeHub;
GO
SET NOCOUNT ON;
INSERT dbo.danh_gia_hlv(ma_danh_gia,ma_buoi_day,ma_hv,diem,nhan_xet,thoi_gian_danh_gia)
SELECT CONCAT('G',b.ma_buoi_day),b.ma_buoi_day,dk.ma_hv,3+r.r1%3,N'Đánh giá mô phỏng',
       DATEADD(HOUR,1,b.thoi_gian_kt_thuc_te)
FROM dbo.buoi_day_pt b
JOIN dbo.lich_hen_pt l ON l.ma_lich=b.ma_lich
JOIN dbo.dang_ky_goi dk ON dk.ma_dk=l.ma_dk
CROSS APPLY seed.rng('danh-gia',TRY_CONVERT(BIGINT,SUBSTRING(b.ma_buoi_day,3,18))) r
WHERE b.ma_buoi_day LIKE 'BD[0-9]%' AND b.ket_qua='hoan_thanh' AND r.r2%5=0
  AND NOT EXISTS(SELECT 1 FROM dbo.danh_gia_hlv d WHERE d.ma_buoi_day=b.ma_buoi_day);
GO
