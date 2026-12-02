USE FitLifeHub;
GO
-- Bù dữ liệu mô phỏng cho các hóa đơn đã thanh toán trong bộ dữ liệu nền.
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRANSACTION;
INSERT dbo.thanh_toan(ma_thanh_toan,ma_hd,hinh_thuc,so_tien,thoi_gian_thanh_toan,trang_thai)
SELECT CONCAT('T',h.ma_hd),h.ma_hd,'tien_mat',h.tong_thanh_toan,h.ngay_lap,'thanh_cong'
FROM dbo.hoa_don h WHERE h.trang_thai='da_thanh_toan'
AND NOT EXISTS(SELECT 1 FROM dbo.thanh_toan t WHERE t.ma_hd=h.ma_hd);

INSERT dbo.lich_su_diem(ma_ls_diem,ma_hv,ma_hd,diem_thay_doi,ly_do,thoi_gian)
SELECT CONCAT('D',h.ma_hd),h.ma_hv,h.ma_hd,FLOOR(h.tong_thanh_toan/100000),'tich_diem',h.ngay_lap
FROM dbo.hoa_don h WHERE h.trang_thai='da_thanh_toan' AND h.tong_thanh_toan>=100000
AND NOT EXISTS(SELECT 1 FROM dbo.lich_su_diem t WHERE t.ma_hd=h.ma_hd AND ly_do='tich_diem');

DELETE FROM dbo.doanh_thu_ngay;
INSERT dbo.doanh_thu_ngay(ma_cn,ngay_doanh_thu,loai_dich_vu,tong_doanh_thu,so_hoa_don)
SELECT h.ma_cn,h.ngay_lap,t.loai,SUM(t.tien),COUNT(DISTINCT h.ma_hd)
FROM dbo.hoa_don h CROSS APPLY dbo.tvf_tien_dong_hoa_don(h.ma_hd) t
WHERE h.trang_thai='da_thanh_toan'
GROUP BY h.ma_cn,h.ngay_lap,t.loai;
EXEC dbo.sp_lam_moi_loyalty;
COMMIT TRANSACTION;
GO

