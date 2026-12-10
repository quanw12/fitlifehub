USE FitLifeHub;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRANSACTION;
DECLARE @ngay DATE=CONVERT(DATE,SYSDATETIME()), @het DATE, @nv VARCHAR(20);
SET @het=DATEADD(MONTH,1,@ngay);
SELECT TOP (1) @nv=ma_nv FROM dbo.nhan_vien WHERE ma_cn_hien_tai='CN01' ORDER BY ma_nv;
INSERT dbo.hoi_vien(ma_hv,ho_ten,sdt,cccd,gioi_tinh,ngay_sinh,ngay_dang_ky,trang_thai)
VALUES ('HV-M1-TEST',N'Hội viên kiểm thử M1','0900000011','990000000011','nam','1990-01-01',@ngay,'hoat_dong');
INSERT dbo.hoa_don(ma_hd,ngay_lap,ma_hv,ma_cn,ma_nv,tong_tien,giam_gia,tong_thanh_toan,trang_thai)
VALUES ('HD-M1-TEST',@ngay,'HV-M1-TEST','CN01',@nv,0,0,0,'da_thanh_toan');
INSERT dbo.chi_tiet_hoa_don(ma_cthd,ma_hd,stt,loai_dong,ma_goi,so_luong,don_gia,thanh_tien)
VALUES ('CT-M1-TEST','HD-M1-TEST',1,'goi','GOI01',1,0,0);
INSERT dbo.dang_ky_goi(ma_dk,ma_hv,ma_goi,ma_cthd,ma_cn,ngay_bat_dau,ngay_het_han,trang_thai)
VALUES ('DK-M1-TEST','HV-M1-TEST','GOI01','CT-M1-TEST','CN01',@ngay,@het,'con_hieu_luc');
EXEC dbo.sp_check_in 'HV-M1-TEST','QR-CN02';
IF NOT EXISTS (SELECT 1 FROM dbo.check_in WHERE ma_hv='HV-M1-TEST' AND ma_cua='QR-CN02' AND ket_qua='tu_choi')
    THROW 51901,N'M1 sai chi nhánh phải từ chối và ghi log.',1;
WAITFOR DELAY '00:00:01.100';
EXEC dbo.sp_check_in 'HV-M1-TEST','QR-CN01';
WAITFOR DELAY '00:00:01.100';
EXEC dbo.sp_check_in 'HV-M1-TEST','QR-CN01';
IF (SELECT COUNT(*) FROM dbo.check_in WHERE ma_hv='HV-M1-TEST' AND ket_qua='hop_le' AND thoi_gian_ra IS NULL)<>1
    THROW 51902,N'M1 chỉ một lượt vào được mở.',1;
WAITFOR DELAY '00:00:01.100';
EXEC dbo.sp_check_out 'HV-M1-TEST','QR-CN01';
IF NOT EXISTS (SELECT 1 FROM dbo.check_in WHERE ma_hv='HV-M1-TEST' AND ket_qua='hop_le' AND thoi_gian_ra > thoi_gian_vao)
    THROW 51903,N'M1 phải lưu thời điểm ra.',1;
DECLARE @den DATE=DATEADD(DAY,1,@ngay);
DECLARE @lap TABLE(gio DATETIME2(0),so_luot INT,ty_le DECIMAL(9,2));
INSERT @lap EXEC dbo.sp_lap_day 'CN01',@ngay,@den;
IF (SELECT COUNT(*) FROM @lap)<>24 OR NOT EXISTS (SELECT 1 FROM @lap WHERE so_luot>=1)
    THROW 51904,N'M1 báo cáo phải có 24 khung và đếm lượt hợp lệ.',1;
EXEC dbo.sp_bao_luu_goi 'DK-M1-TEST',0;
IF NOT EXISTS (SELECT 1 FROM dbo.dang_ky_goi WHERE ma_dk='DK-M1-TEST' AND trang_thai='bao_luu')
    THROW 51905,N'M1 bảo lưu cần lưu trạng thái.',1;
EXEC dbo.sp_bao_luu_goi 'DK-M1-TEST',1;
IF NOT EXISTS (SELECT 1 FROM dbo.dang_ky_goi WHERE ma_dk='DK-M1-TEST' AND trang_thai='con_hieu_luc')
    THROW 51906,N'M1 mở lại gói bảo lưu.',1;
ROLLBACK TRANSACTION;
PRINT N'M1 đạt 6/6 ca.';
GO

