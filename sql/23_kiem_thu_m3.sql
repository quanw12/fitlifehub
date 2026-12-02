USE FitLifeHub;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRANSACTION;
DECLARE @now DATE=CONVERT(DATE,SYSDATETIME()),@nv VARCHAR(20),@nv2 VARCHAR(20),
        @truoc INT,@con DECIMAL(12,0),@tong DECIMAL(12,0);
SELECT TOP (1) @nv=ma_nv FROM dbo.lich_su_cong_tac WHERE ma_cn='CN01' AND chuc_vu IN ('le_tan','ban_hang')
  AND @now>=tu_ngay AND (den_ngay IS NULL OR den_ngay>@now) ORDER BY ma_nv;
SELECT @truoc=so_luong FROM dbo.ton_kho WHERE ma_cn='CN01' AND ma_sp='SP001';
IF @truoc<1 EXEC dbo.sp_nhap_hang 'SP001','CN01',1,0,@nv,'M3-TEST';
SELECT @truoc=so_luong FROM dbo.ton_kho WHERE ma_cn='CN01' AND ma_sp='SP001';
INSERT dbo.hoi_vien(ma_hv,ho_ten,sdt,cccd,gioi_tinh,ngay_sinh,ngay_dang_ky,trang_thai)
VALUES('HV-M3-TEST',N'Hội viên kiểm thử M3','0900000013','990000000013','nu','1990-01-01',@now,'hoat_dong');

SELECT TOP (1) @nv2=ma_nv FROM dbo.lich_su_cong_tac WHERE ma_cn='CN02' AND chuc_vu IN ('le_tan','ban_hang')
  AND @now>=tu_ngay AND (den_ngay IS NULL OR den_ngay>@now) ORDER BY ma_nv;
UPDATE dbo.goi_chi_nhanh SET gia_ban=6543210 WHERE ma_cn='CN01' AND ma_goi='GOI06';
UPDATE dbo.goi_chi_nhanh SET gia_ban=6123450 WHERE ma_cn='CN02' AND ma_goi='GOI06';
DECLARE @dong dbo.DongHoaDon;
INSERT @dong VALUES (1,'goi','GOI06',1),(2,'san_pham','SP001',1);
EXEC dbo.sp_tao_hoa_don 'HD-M3-TEST','HV-M3-TEST','CN01',@nv,1,@dong;
DELETE FROM @dong WHERE stt=2;
EXEC dbo.sp_tao_hoa_don 'HD-M3-CN02','HV-M3-TEST','CN02',@nv2,0,@dong;
IF NOT EXISTS (SELECT 1 FROM dbo.chi_tiet_hoa_don WHERE ma_hd='HD-M3-TEST' AND stt=1 AND don_gia=6543210)
   OR NOT EXISTS (SELECT 1 FROM dbo.chi_tiet_hoa_don WHERE ma_hd='HD-M3-CN02' AND stt=1 AND don_gia=6123450)
    THROW 51918,N'M3 cùng gói phải lấy đúng giá từng chi nhánh.',1;
UPDATE dbo.goi_chi_nhanh SET gia_ban=7000000 WHERE ma_cn='CN01' AND ma_goi='GOI06';
IF NOT EXISTS (SELECT 1 FROM dbo.chi_tiet_hoa_don WHERE ma_hd='HD-M3-TEST' AND stt=1 AND don_gia=6543210)
    THROW 51919,N'M3 thay đổi giá mở bán không được sửa đơn giá hóa đơn đã lập.',1;
SELECT @tong=tong_thanh_toan FROM dbo.hoa_don WHERE ma_hd='HD-M3-TEST';
IF (SELECT SUM(tien) FROM dbo.tvf_tien_dong_hoa_don('HD-M3-TEST'))<>@tong
    THROW 51910,N'M3 phân bổ giảm giá phải khớp tổng.',1;
IF (SELECT so_luong FROM dbo.ton_kho WHERE ma_cn='CN01' AND ma_sp='SP001')<>@truoc-1
    THROW 51911,N'M3 phải xuất đúng tồn của chi nhánh.',1;

EXEC dbo.sp_thanh_toan 'HD-M3-TEST','TT-M3-1',10000,'vnpay',1,'REF-M3-1';
EXEC dbo.sp_thanh_toan 'HD-M3-TEST','TT-M3-LAP',10000,'vnpay',1,'REF-M3-1';
IF (SELECT COUNT(*) FROM dbo.thanh_toan WHERE ma_hd='HD-M3-TEST')<>1 OR
   EXISTS(SELECT 1 FROM dbo.dang_ky_goi WHERE ma_hv='HV-M3-TEST')
    THROW 51912,N'M3 thanh toán lặp hoặc thanh toán thiếu.',1;
SET @con=@tong-10000;
EXEC dbo.sp_thanh_toan 'HD-M3-TEST','TT-M3-2',@con,'tien_mat';
IF NOT EXISTS (SELECT 1 FROM dbo.dang_ky_goi WHERE ma_hv='HV-M3-TEST' AND ma_cn='CN01' AND so_buoi_pt_con_lai=12)
    THROW 51913,N'M3 thanh toán đủ phải cấp đúng gói tại chi nhánh.',1;
IF NOT EXISTS(SELECT 1 FROM dbo.loyalty_hoi_vien WHERE ma_hv='HV-M3-TEST'
              AND diem_tich_luy=FLOOR(@tong/100000) AND tong_chi_tieu_12t=@tong)
    THROW 51914,N'M3 điểm và chi tiêu lệch.',1;
IF NOT EXISTS(SELECT 1 FROM dbo.doanh_thu_ngay WHERE ma_cn='CN01' AND ngay_doanh_thu=@now AND loai_dich_vu='pt_1_1')
    THROW 51915,N'M3 báo cáo theo ngày thiếu hóa đơn đã trả.',1;

EXEC dbo.sp_huy_hoa_don 'HD-M3-TEST',N'Kiểm hoàn';
EXEC dbo.sp_huy_hoa_don 'HD-M3-TEST',N'Gọi lại';
IF (SELECT trang_thai FROM dbo.hoa_don WHERE ma_hd='HD-M3-TEST')<>'da_huy'
   OR EXISTS(SELECT 1 FROM dbo.dang_ky_goi WHERE ma_hv='HV-M3-TEST' AND trang_thai<>'huy')
   OR EXISTS(SELECT 1 FROM dbo.thanh_toan WHERE ma_hd='HD-M3-TEST' AND trang_thai<>'da_hoan')
   OR (SELECT so_luong FROM dbo.ton_kho WHERE ma_cn='CN01' AND ma_sp='SP001')<>@truoc
    THROW 51916,N'M3 phải hoàn gói, thanh toán và tồn đúng một lần.',1;
IF NOT EXISTS(SELECT 1 FROM dbo.loyalty_hoi_vien WHERE ma_hv='HV-M3-TEST' AND diem_tich_luy=0 AND tong_chi_tieu_12t=0)
    THROW 51917,N'M3 phải hoàn điểm và chi tiêu.',1;
ROLLBACK TRANSACTION;
PRINT N'M3 đạt 10/10 ca.';
GO

