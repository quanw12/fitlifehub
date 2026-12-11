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
/* Lượt vào bỏ quên ba ngày trước: sp_check_in phải đóng lúc 00:00 ngày kế tiếp ngày vào. */
DECLARE @vao_bo_quen DATETIME2(0)=DATEADD(HOUR,18,CONVERT(DATETIME2(0),DATEADD(DAY,-3,@ngay)));
INSERT dbo.check_in(ma_check_in,ma_hv,ma_cua,thoi_gian_vao,thoi_gian_ra,ket_qua)
VALUES ('CI-M1-BOQUEN','HV-M1-TEST','QR-CN01',@vao_bo_quen,NULL,'hop_le');
EXEC dbo.sp_check_in 'HV-M1-TEST','QR-CN01';
IF NOT EXISTS (SELECT 1 FROM dbo.check_in WHERE ma_check_in='CI-M1-BOQUEN'
               AND thoi_gian_ra=CONVERT(DATETIME2(0),DATEADD(DAY,-2,@ngay)))
    THROW 51907,N'M1 lượt vào bỏ quên phải đóng lúc 00:00 ngày kế tiếp.',1;

/* Bảo lưu hủy buổi chưa tới và không để lại lịch da_dat trên gói bao_luu. Chỉ dựng được khi giờ 06-20 (CN01 mở 06:00-22:00). */
DECLARE @hh INT=DATEPART(HOUR,SYSDATETIME()), @bo_qua BIT=0;
IF @hh BETWEEN 6 AND 20
BEGIN
    DECLARE @hlv_test VARCHAR(20)='HLV-M1-TEST',
            @gio_qua TIME(0)=CAST(CONCAT(@hh,':00') AS TIME(0)),
            @gio_sau TIME(0)=CAST(CONCAT(@hh+1,':00') AS TIME(0));
    EXEC dbo.sp_tao_nhan_vien @hlv_test,'LS-M1-TEST',N'HLV kiểm thử M1','hlv',12000000,'2026-01-01','CN01';
    INSERT dbo.hlv(ma_nv,chuyen_mon) VALUES (@hlv_test,N'Tăng cơ');
    INSERT dbo.hoa_don(ma_hd,ngay_lap,ma_hv,ma_cn,ma_nv,tong_tien,giam_gia,tong_thanh_toan,trang_thai)
    VALUES ('HD-M1-PT',@ngay,'HV-M1-TEST','CN01',@nv,0,0,0,'da_thanh_toan');
    INSERT dbo.chi_tiet_hoa_don(ma_cthd,ma_hd,stt,loai_dong,ma_goi,so_luong,don_gia,thanh_tien)
    VALUES ('CT-M1-PT','HD-M1-PT',1,'goi','GOI06',1,0,0);
    INSERT dbo.dang_ky_goi(ma_dk,ma_hv,ma_goi,ma_cthd,ma_cn,ngay_bat_dau,ngay_het_han,trang_thai,so_buoi_pt_con_lai)
    VALUES ('DK-M1-PT','HV-M1-TEST','GOI06','CT-M1-PT','CN01',@ngay,@het,'con_hieu_luc',11);
    INSERT dbo.khung_pt(ma_nv,ma_cn,ngay,gio_bat_dau) VALUES (@hlv_test,'CN01',@ngay,@gio_sau);
    INSERT dbo.lich_hen_pt(ma_lich,ma_dk,ma_cn,ma_nv,ngay_hen,gio_bat_dau,trang_thai,ma_khung)
    SELECT 'LH-M1-SAU','DK-M1-PT',ma_cn,ma_nv,ngay,gio_bat_dau,'da_dat',ma_khung
    FROM dbo.khung_pt WHERE ma_nv=@hlv_test AND ngay=@ngay;
    EXEC dbo.sp_bao_luu_goi 'DK-M1-PT',0;
    IF NOT EXISTS (SELECT 1 FROM dbo.lich_hen_pt WHERE ma_lich='LH-M1-SAU' AND trang_thai='hoi_vien_huy')
       OR EXISTS (SELECT 1 FROM dbo.lich_hen_pt WHERE ma_dk='DK-M1-PT' AND trang_thai='da_dat')
        THROW 51908,N'M1 bảo lưu phải hủy buổi chưa tới và không còn lịch da_dat.',1;
END
ELSE SET @bo_qua=1;

ROLLBACK TRANSACTION;
GO

/* Ca 9: còn buổi đã bắt đầu chưa ghi kết quả thì bảo lưu bị chặn (51012), giao dịch không đổi gì. */
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @ngay DATE=CONVERT(DATE,SYSDATETIME()), @hh INT=DATEPART(HOUR,SYSDATETIME()), @nv VARCHAR(20), @loi INT=0;
IF @hh BETWEEN 6 AND 20
BEGIN
    DECLARE @gio_qua TIME(0)=CAST(CONCAT(@hh,':00') AS TIME(0)),
            @gio_sau TIME(0)=CAST(CONCAT(@hh+1,':00') AS TIME(0)), @het DATE=DATEADD(MONTH,1,@ngay);
    SELECT TOP (1) @nv=ma_nv FROM dbo.nhan_vien WHERE ma_cn_hien_tai='CN01' ORDER BY ma_nv;
    BEGIN TRANSACTION;
    INSERT dbo.hoi_vien(ma_hv,ho_ten,sdt,cccd,gioi_tinh,ngay_sinh,ngay_dang_ky,trang_thai)
    VALUES ('HV-M1-TEST2',N'Hội viên kiểm thử M1 ca 9','0900000012','990000000012','nu','1991-01-01',@ngay,'hoat_dong');
    EXEC dbo.sp_tao_nhan_vien 'HLV-M1-TEST2','LS-M1-TEST2',N'HLV kiểm thử M1 ca 9','hlv',12000000,'2026-01-01','CN01';
    INSERT dbo.hlv(ma_nv,chuyen_mon) VALUES ('HLV-M1-TEST2',N'Tăng cơ');
    INSERT dbo.hoa_don(ma_hd,ngay_lap,ma_hv,ma_cn,ma_nv,tong_tien,giam_gia,tong_thanh_toan,trang_thai)
    VALUES ('HD-M1-PT2',@ngay,'HV-M1-TEST2','CN01',@nv,0,0,0,'da_thanh_toan');
    INSERT dbo.chi_tiet_hoa_don(ma_cthd,ma_hd,stt,loai_dong,ma_goi,so_luong,don_gia,thanh_tien)
    VALUES ('CT-M1-PT2','HD-M1-PT2',1,'goi','GOI06',1,0,0);
    INSERT dbo.dang_ky_goi(ma_dk,ma_hv,ma_goi,ma_cthd,ma_cn,ngay_bat_dau,ngay_het_han,trang_thai,so_buoi_pt_con_lai)
    VALUES ('DK-M1-PT2','HV-M1-TEST2','GOI06','CT-M1-PT2','CN01',@ngay,@het,'con_hieu_luc',11);
    INSERT dbo.khung_pt(ma_nv,ma_cn,ngay,gio_bat_dau)
    VALUES ('HLV-M1-TEST2','CN01',@ngay,@gio_qua),('HLV-M1-TEST2','CN01',@ngay,@gio_sau);
    INSERT dbo.lich_hen_pt(ma_lich,ma_dk,ma_cn,ma_nv,ngay_hen,gio_bat_dau,trang_thai,ma_khung)
    SELECT CASE WHEN gio_bat_dau=@gio_qua THEN 'LH-M1-QUA2' ELSE 'LH-M1-SAU2' END,
           'DK-M1-PT2',ma_cn,ma_nv,ngay,gio_bat_dau,'da_dat',ma_khung
    FROM dbo.khung_pt WHERE ma_nv='HLV-M1-TEST2' AND ngay=@ngay;
    BEGIN TRY
        EXEC dbo.sp_bao_luu_goi 'DK-M1-PT2',0;
    END TRY
    BEGIN CATCH
        SET @loi=ERROR_NUMBER();
    END CATCH;
    IF XACT_STATE()<>0 ROLLBACK TRANSACTION;
    IF @loi<>51012 THROW 51909,N'M1 bảo lưu phải bị chặn khi còn buổi đã bắt đầu chưa ghi kết quả.',1;
    IF EXISTS (SELECT 1 FROM dbo.hoi_vien WHERE ma_hv='HV-M1-TEST2') THROW 51910,N'M1 ca 9 phải không để lại dữ liệu.',1;
    PRINT N'M1 đạt 9/9 ca.';
END
ELSE PRINT N'M1 đạt 7/7 ca; BỎ QUA 2 ca bảo lưu có lịch PT do giờ hiện tại ngoài 06-20.';
GO

