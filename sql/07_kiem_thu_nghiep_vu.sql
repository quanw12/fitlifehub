/* =====================================================================
   07_kiem_thu_nghiep_vu.sql: kiểm thử K7 (VĐ5) và ràng buộc mảng Quân.
   Tạo dữ liệu mã TEST, kiểm tra, dọn sạch. Mọi dòng phải là DAT.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
USE FitLifeHub;
SET NOCOUNT ON;
SET ANSI_WARNINGS ON;
/* Dọn phần còn sót nếu lần chạy trước dừng giữa chừng. */
DELETE dbo.nhat_ky_ton_kho WHERE ma_sp = 'SPTEST';
DELETE dbo.ton_kho WHERE ma_sp = 'SPTEST';
DELETE dbo.san_pham WHERE ma_sp = 'SPTEST';
DELETE dg FROM dbo.danh_gia_hlv dg JOIN dbo.buoi_day_pt b ON b.ma_buoi_day=dg.ma_buoi_day WHERE b.ma_nv='NVTEST';
DELETE dbo.buoi_day_pt WHERE ma_nv = 'NVTEST';
DELETE dbo.lich_hen_pt WHERE ma_nv = 'NVTEST';
DELETE dbo.khung_pt WHERE ma_nv = 'NVTEST';
DELETE dbo.dang_ky_goi WHERE ma_dk IN ('DK-M4-1','DK-M4-2');
DELETE dbo.chi_tiet_hoa_don WHERE ma_hd IN ('HD-M4-1','HD-M4-2');
DELETE dbo.hoa_don WHERE ma_hd IN ('HD-M4-1','HD-M4-2');
DELETE dbo.hlv WHERE ma_nv = 'NVTEST';
DELETE dbo.lich_su_cong_tac WHERE ma_nv = 'NVTEST';
DELETE dbo.nhan_vien WHERE ma_nv = 'NVTEST';
DECLARE @kq TABLE(stt INT IDENTITY, ca NVARCHAR(120), ket_qua VARCHAR(10), chi_tiet NVARCHAR(300));
DECLARE @loi INT;

/* Nhân viên test: nhận việc tại CN01 ngày 01/01/2026, điều chuyển sang CN05 ngày 15/06/2026. */
EXEC dbo.sp_tao_nhan_vien 'NVTEST', 'LSTEST1', N'PT kiểm thử', 'hlv', 12000000, '2026-01-01', 'CN01';
INSERT dbo.hlv VALUES ('NVTEST', N'Tăng cơ');
INSERT dbo.khung_pt(ma_nv,ma_cn,ngay,gio_bat_dau)
VALUES ('NVTEST','CN01','2026-06-20','09:00');
EXEC dbo.sp_dieu_chuyen_nv 'NVTEST', 'CN05', '2026-06-15', 'LSTEST2', N'Kiểm thử K7';
INSERT @kq SELECT N'Khung trống tại chi nhánh cũ đóng khi điều chuyển',
    CASE WHEN dang_mo=0 THEN 'DAT' ELSE 'KHONG DAT' END, CONCAT(N'dang_mo=',dang_mo)
FROM dbo.khung_pt WHERE ma_nv='NVTEST' AND ma_cn='CN01' AND ngay='2026-06-20';

INSERT @kq SELECT N'RB-Q03 điều chuyển đóng cũ, mở mới', CASE WHEN COUNT(*) = 2 AND MIN(den_ngay) = '2026-06-15' AND MAX(ma_cn) = 'CN05' THEN 'DAT' ELSE 'KHONG DAT' END, CONCAT(COUNT(*), N' giai đoạn') FROM dbo.lich_su_cong_tac WHERE ma_nv = 'NVTEST';
INSERT @kq SELECT N'RB-Q12 ma_cn_hien_tai đồng bộ qua trigger', CASE WHEN ma_cn_hien_tai = 'CN05' THEN 'DAT' ELSE 'KHONG DAT' END, ma_cn_hien_tai FROM dbo.nhan_vien WHERE ma_nv = 'NVTEST';
INSERT @kq SELECT N'RB-Q05 ngày 14/06 thuộc CN01', CASE WHEN ma_cn = 'CN01' THEN 'DAT' ELSE 'KHONG DAT' END, ma_cn FROM dbo.tvf_nv_chi_nhanh_tai_thoi_diem('NVTEST','2026-06-14');
INSERT @kq SELECT N'RB-Q05 ngày 15/06 thuộc giai đoạn mới CN05', CASE WHEN ma_cn = 'CN05' THEN 'DAT' ELSE 'KHONG DAT' END, ma_cn FROM dbo.tvf_nv_chi_nhanh_tai_thoi_diem('NVTEST','2026-06-15');

/* K7: buổi ngày 10/06 tính cho CN01, buổi ngày 20/06 tính cho CN05. */
INSERT dbo.hoa_don(ma_hd,ngay_lap,ma_hv,ma_cn,ma_nv,tong_tien,giam_gia,tong_thanh_toan,trang_thai) VALUES
('HD-M4-1','2026-06-01','HV000001','CN01','NVTEST',0,0,0,'da_thanh_toan'),
('HD-M4-2','2026-06-15','HV000001','CN05','NVTEST',0,0,0,'da_thanh_toan');
INSERT dbo.chi_tiet_hoa_don(ma_cthd,ma_hd,stt,loai_dong,ma_goi,so_luong,don_gia,thanh_tien) VALUES
('CT-M4-1','HD-M4-1',1,'goi','GOI06',1,0,0),('CT-M4-2','HD-M4-2',1,'goi','GOI06',1,0,0);
INSERT dbo.dang_ky_goi(ma_dk,ma_hv,ma_goi,ma_cthd,ma_cn,ngay_bat_dau,ngay_het_han,trang_thai,so_buoi_pt_con_lai) VALUES
('DK-M4-1','HV000001','GOI06','CT-M4-1','CN01','2026-06-01','2026-08-31','con_hieu_luc',11),
('DK-M4-2','HV000001','GOI06','CT-M4-2','CN05','2026-06-15','2026-12-31','con_hieu_luc',11);
INSERT dbo.khung_pt(ma_nv,ma_cn,ngay,gio_bat_dau) VALUES
('NVTEST','CN01','2026-06-10','10:00'),('NVTEST','CN05','2026-06-20','10:00'),('NVTEST','CN05','2026-12-10','09:00');
INSERT dbo.lich_hen_pt(ma_lich,ma_dk,ma_cn,ma_nv,ngay_hen,gio_bat_dau,trang_thai,ma_khung)
SELECT 'LHTEST1','DK-M4-1',ma_cn,ma_nv,ngay,gio_bat_dau,'da_hoan_thanh',ma_khung
FROM dbo.khung_pt WHERE ma_nv='NVTEST' AND ngay='2026-06-10'
UNION ALL
SELECT 'LHTEST2','DK-M4-2',ma_cn,ma_nv,ngay,gio_bat_dau,'vang_mat',ma_khung
FROM dbo.khung_pt WHERE ma_nv='NVTEST' AND ngay='2026-06-20' AND gio_bat_dau='10:00';
INSERT dbo.buoi_day_pt(ma_buoi_day, ma_lich, ma_nv, ma_cn, thoi_gian_bd_thuc_te, thoi_gian_kt_thuc_te, ket_qua) VALUES
('BDTEST1','LHTEST1','NVTEST','CN01','2026-06-10 10:00','2026-06-10 11:00','hoan_thanh'),
('BDTEST2','LHTEST2','NVTEST','CN05','2026-06-20 10:00','2026-06-20 11:00','vang_mat');
BEGIN TRY
    INSERT dbo.danh_gia_hlv(ma_danh_gia,ma_buoi_day,ma_hv,diem,thoi_gian_danh_gia)
    VALUES ('DGTEST','BDTEST2','HV000001',5,'2026-06-20 12:00');
    INSERT @kq VALUES (N'Đánh giá buổi vắng mặt bị chặn', 'KHONG DAT', N'Không báo lỗi');
END TRY BEGIN CATCH
    INSERT @kq VALUES (N'Đánh giá buổi vắng mặt bị chặn',
        CASE WHEN ERROR_NUMBER()=51221 THEN 'DAT' ELSE 'KHONG DAT' END, ERROR_MESSAGE());
END CATCH;

DECLARE @hh TABLE(ma_nv VARCHAR(20), ho_ten NVARCHAR(100), ma_cn VARCHAR(20), ten_cn NVARCHAR(100), so_buoi INT, muc DECIMAL(12,0), hoa_hong DECIMAL(14,0));
INSERT @hh EXEC dbo.sp_tinh_hoa_hong_pt '2026-06-01', '2026-07-01';
INSERT @kq SELECT N'PT-RB19 hoa hồng buổi trước điều chuyển về CN01', CASE WHEN so_buoi = 1 AND hoa_hong = 120000 THEN 'DAT' ELSE 'KHONG DAT' END, CONCAT(so_buoi, N' buổi, ', hoa_hong) FROM @hh WHERE ma_nv = 'NVTEST' AND ma_cn = 'CN01';
INSERT @kq SELECT N'PT-RB19 buổi vắng mặt sau điều chuyển về CN05', CASE WHEN so_buoi = 1 AND hoa_hong = 125000 THEN 'DAT' ELSE 'KHONG DAT' END, CONCAT(so_buoi, N' buổi, ', hoa_hong) FROM @hh WHERE ma_nv = 'NVTEST' AND ma_cn = 'CN05';

/* RB-Q02: chèn giai đoạn chồng khoảng phải bị chặn. */
BEGIN TRY
    INSERT dbo.lich_su_cong_tac(ma_ls, ma_nv, ma_cn, tu_ngay, den_ngay, chuc_vu, loai_thay_doi) VALUES ('LSTEST3','NVTEST','CN02','2026-03-01','2026-04-01','hlv','dieu_chuyen');
    INSERT @kq VALUES (N'RB-Q02 chặn chồng khoảng', 'KHONG DAT', N'Không báo lỗi');
END TRY BEGIN CATCH
    INSERT @kq VALUES (N'RB-Q02 chặn chồng khoảng', CASE WHEN ERROR_NUMBER() = 50501 THEN 'DAT' ELSE 'KHONG DAT' END, ERROR_MESSAGE());
END CATCH;

/* RB-Q19: còn lịch da_dat từ ngày hiệu lực ở chi nhánh cũ thì từ chối và không đổi dữ liệu. */
INSERT dbo.lich_hen_pt(ma_lich,ma_dk,ma_cn,ma_nv,ngay_hen,gio_bat_dau,trang_thai,ma_khung)
SELECT 'LHTEST3','DK-M4-2',ma_cn,ma_nv,ngay,gio_bat_dau,'da_dat',ma_khung
FROM dbo.khung_pt WHERE ma_nv='NVTEST' AND ngay='2026-12-10';
BEGIN TRY
    EXEC dbo.sp_dieu_chuyen_nv 'NVTEST', 'CN02', '2026-12-01', 'LSTEST4';
    INSERT @kq VALUES (N'RB-Q19 từ chối điều chuyển khi còn lịch', 'KHONG DAT', N'Không báo lỗi');
END TRY BEGIN CATCH
    INSERT @kq VALUES (N'RB-Q19 từ chối điều chuyển khi còn lịch', CASE WHEN ERROR_NUMBER() = 50505 THEN 'DAT' ELSE 'KHONG DAT' END, ERROR_MESSAGE());
END CATCH;
INSERT @kq SELECT N'RB-Q03 từ chối thì giai đoạn cũ còn nguyên', CASE WHEN COUNT(*) = 2 AND SUM(CASE WHEN den_ngay IS NULL THEN 1 ELSE 0 END) = 1 THEN 'DAT' ELSE 'KHONG DAT' END, CONCAT(COUNT(*), N' giai đoạn') FROM dbo.lich_su_cong_tac WHERE ma_nv = 'NVTEST';

/* Điều chuyển với ngày hiệu lực tương lai (hôm nay + 7) phải bị từ chối; giai đoạn cũ không đổi. */
DECLARE @ngay_tuong_lai DATE = DATEADD(DAY,7,CONVERT(DATE,SYSDATETIME()));
BEGIN TRY
    EXEC dbo.sp_dieu_chuyen_nv 'NVTEST', 'CN02', @ngay_tuong_lai, 'LSTEST5';
    INSERT @kq VALUES (N'Điều chuyển tương lai bị từ chối', 'KHONG DAT', N'Không báo lỗi');
END TRY BEGIN CATCH
    INSERT @kq VALUES (N'Điều chuyển tương lai bị từ chối', CASE WHEN ERROR_NUMBER() = 50506 THEN 'DAT' ELSE 'KHONG DAT' END, ERROR_MESSAGE());
END CATCH;

/* RB-Q19 cho nghỉ việc. */
BEGIN TRY
    EXEC dbo.sp_nghi_viec_nv 'NVTEST', '2026-12-01';
    INSERT @kq VALUES (N'RB-Q19 từ chối nghỉ việc khi còn lịch', 'KHONG DAT', N'Không báo lỗi');
END TRY BEGIN CATCH
    INSERT @kq VALUES (N'RB-Q19 từ chối nghỉ việc khi còn lịch', CASE WHEN ERROR_NUMBER() = 50505 THEN 'DAT' ELSE 'KHONG DAT' END, ERROR_MESSAGE());
END CATCH;

/* Hết lịch thì nghỉ việc được; ma_cn_hien_tai về NULL. */
UPDATE dbo.lich_hen_pt SET trang_thai = 'hlv_huy', thoi_gian_huy = SYSDATETIME() WHERE ma_lich = 'LHTEST3';
INSERT dbo.khung_pt(ma_nv,ma_cn,ngay,gio_bat_dau)
VALUES ('NVTEST','CN05','2026-12-11','09:00');
EXEC dbo.sp_nghi_viec_nv 'NVTEST', '2026-12-01';
INSERT @kq SELECT N'Khung trống đóng khi HLV nghỉ việc',
    CASE WHEN dang_mo=0 THEN 'DAT' ELSE 'KHONG DAT' END, CONCAT(N'dang_mo=',dang_mo)
FROM dbo.khung_pt WHERE ma_nv='NVTEST' AND ma_cn='CN05' AND ngay='2026-12-11';
INSERT @kq SELECT N'QT-F06 nghỉ việc đóng giai đoạn, xóa chi nhánh hiện tại', CASE WHEN v.trang_thai = 'nghi_viec' AND v.ma_cn_hien_tai IS NULL AND NOT EXISTS (SELECT 1 FROM dbo.lich_su_cong_tac l WHERE l.ma_nv = v.ma_nv AND l.den_ngay IS NULL) THEN 'DAT' ELSE 'KHONG DAT' END, v.trang_thai FROM dbo.nhan_vien v WHERE v.ma_nv = 'NVTEST';

/* Tồn kho: nhập, kiểm kê, điều chuyển, xuất vượt tồn. */
INSERT dbo.san_pham(ma_sp, ten_sp, loai_sp, gia_ban) VALUES ('SPTEST', N'SP kiểm thử', 'phu_kien', 100000);
INSERT dbo.ton_kho(ma_sp, ma_cn, so_luong) VALUES ('SPTEST','CN01',0),('SPTEST','CN02',0);
EXEC dbo.sp_nhap_hang 'SPTEST','CN01',10,60000,'NV0051','PNTEST';
EXEC dbo.sp_dieu_chuyen_hang 'SPTEST','CN01','CN02',4,'NV0051','PDCTEST';
EXEC dbo.sp_kiem_ke 'SPTEST','CN01',5,'NV0051',N'Hao hụt';
INSERT @kq SELECT N'RB-Q07, RB-Q08 nhập, điều chuyển, kiểm kê', CASE WHEN SUM(CASE WHEN ma_cn='CN01' THEN so_luong END) = 5 AND SUM(CASE WHEN ma_cn='CN02' THEN so_luong END) = 4 THEN 'DAT' ELSE 'KHONG DAT' END, CONCAT(SUM(CASE WHEN ma_cn='CN01' THEN so_luong END), ' / ', SUM(CASE WHEN ma_cn='CN02' THEN so_luong END)) FROM dbo.ton_kho WHERE ma_sp='SPTEST';
INSERT @kq SELECT N'RB-Q07 tồn khớp nhật ký', CASE WHEN COUNT(*) = 4 AND SUM(so_luong_thay_doi) = 9 THEN 'DAT' ELSE 'KHONG DAT' END, CONCAT(COUNT(*), N' dòng, tổng ', SUM(so_luong_thay_doi)) FROM dbo.nhat_ky_ton_kho WHERE ma_sp='SPTEST';
BEGIN TRY
    EXEC dbo.sp_ghi_bien_dong_ton 'SPTEST','CN01',-6,'dieu_chuyen',100000,'NV0051',NULL,'PDCTEST2';
    INSERT @kq VALUES (N'RB-Q06 chặn trừ vượt tồn', 'KHONG DAT', N'Không báo lỗi');
END TRY BEGIN CATCH
    INSERT @kq VALUES (N'RB-Q06 chặn trừ vượt tồn', CASE WHEN ERROR_NUMBER() = 50510 THEN 'DAT' ELSE 'KHONG DAT' END, ERROR_MESSAGE());
END CATCH;

/* RB-Q07: một chi nhánh và sản phẩm tồn tại riêng vẫn chưa tạo thành một cặp tồn. */
BEGIN TRY
    INSERT dbo.nhat_ky_ton_kho(ma_giao_dich, ma_sp, ma_cn, thoi_gian_gd, loai_gd, so_luong_thay_doi, don_gia)
    VALUES ('NKTESTCAP','SPTEST','CN05',SYSDATETIME(),'nhap',1,60000);
    INSERT @kq VALUES (N'RB-Q07 bắt buộc cặp tồn tồn tại', 'KHONG DAT', N'Không báo lỗi');
END TRY BEGIN CATCH
    INSERT @kq VALUES (N'RB-Q07 bắt buộc cặp tồn tồn tại', CASE WHEN ERROR_NUMBER() = 547 AND ERROR_MESSAGE() LIKE '%QT_FK04_nk_ton%' THEN 'DAT' ELSE 'KHONG DAT' END, ERROR_MESSAGE());
END CATCH;

BEGIN TRY
    EXEC dbo.sp_dieu_chuyen_hang 'SPTEST','CN01','CN01',1,'NV0051','PDCTEST3';
    INSERT @kq VALUES (N'RB-Q08 chặn nguồn và đích trùng nhau', 'KHONG DAT', N'Không báo lỗi');
END TRY BEGIN CATCH
    INSERT @kq VALUES (N'RB-Q08 chặn nguồn và đích trùng nhau', CASE WHEN ERROR_NUMBER() = 50515 THEN 'DAT' ELSE 'KHONG DAT' END, ERROR_MESSAGE());
END CATCH;

BEGIN TRY
    EXEC dbo.sp_dieu_chuyen_hang 'SPTEST','CN01','CN02',1,'NV0051','PDCTEST';
    INSERT @kq VALUES (N'RB-Q08 chặn ghi lại cùng phiếu', 'KHONG DAT', N'Không báo lỗi');
END TRY BEGIN CATCH
    INSERT @kq VALUES (N'RB-Q08 chặn ghi lại cùng phiếu', CASE WHEN ERROR_NUMBER() = 50517 THEN 'DAT' ELSE 'KHONG DAT' END, ERROR_MESSAGE());
END CATCH;

BEGIN TRY
    EXEC dbo.sp_dieu_chuyen_hang 'SPTEST','CN01','CN05',1,'NV0051','PDCTEST4';
    INSERT @kq VALUES (N'RB-Q08 thiếu cặp tồn đích không thay đổi kho', 'KHONG DAT', N'Không báo lỗi');
END TRY BEGIN CATCH
    INSERT @kq SELECT N'RB-Q08 thiếu cặp tồn đích không thay đổi kho',
        CASE WHEN ERROR_NUMBER() = 50510 AND so_luong = 5
            AND NOT EXISTS (SELECT 1 FROM dbo.nhat_ky_ton_kho WHERE ma_phieu = 'PDCTEST4')
            THEN 'DAT' ELSE 'KHONG DAT' END, ERROR_MESSAGE()
    FROM dbo.ton_kho WHERE ma_sp = 'SPTEST' AND ma_cn = 'CN01';
END CATCH;

BEGIN TRY
    EXEC dbo.sp_kiem_ke 'SPTEST','CN05',1,'NV0051',N'Chưa có tồn';
    INSERT @kq VALUES (N'Kiểm kê báo lỗi khi thiếu cặp tồn', 'KHONG DAT', N'Không báo lỗi');
END TRY BEGIN CATCH
    INSERT @kq VALUES (N'Kiểm kê báo lỗi khi thiếu cặp tồn', CASE WHEN ERROR_NUMBER() = 50510 THEN 'DAT' ELSE 'KHONG DAT' END, ERROR_MESSAGE());
END CATCH;

BEGIN TRY
    EXEC dbo.sp_kiem_ke 'SPTEST','CN01',6,'NV0051',N'  ';
    INSERT @kq VALUES (N'RB-Q15 chênh lệch kiểm kê cần có lý do', 'KHONG DAT', N'Không báo lỗi');
END TRY BEGIN CATCH
    INSERT @kq SELECT N'RB-Q15 chênh lệch kiểm kê cần có lý do',
        CASE WHEN ERROR_NUMBER() = 50514 AND so_luong = 5 THEN 'DAT' ELSE 'KHONG DAT' END, ERROR_MESSAGE()
    FROM dbo.ton_kho WHERE ma_sp = 'SPTEST' AND ma_cn = 'CN01';
END CATCH;

BEGIN TRY
    EXEC dbo.sp_ghi_bien_dong_ton 'SPTEST','CN01',-1,'xuat_ban',100000,NULL,'HD0000001';
    INSERT @kq VALUES (N'RB-Q17 dòng xuất phải khớp nhân viên hóa đơn', 'KHONG DAT', N'Không báo lỗi');
END TRY BEGIN CATCH
    INSERT @kq SELECT N'RB-Q17 dòng xuất phải khớp nhân viên hóa đơn',
        CASE WHEN ERROR_NUMBER() = 50519 AND so_luong = 5 THEN 'DAT' ELSE 'KHONG DAT' END, ERROR_MESSAGE()
    FROM dbo.ton_kho WHERE ma_sp = 'SPTEST' AND ma_cn = 'CN01';
END CATCH;

/* Dọn dữ liệu test. */
DELETE dbo.nhat_ky_ton_kho WHERE ma_sp = 'SPTEST';
DELETE dbo.ton_kho WHERE ma_sp = 'SPTEST';
DELETE dbo.san_pham WHERE ma_sp = 'SPTEST';
DELETE dg FROM dbo.danh_gia_hlv dg JOIN dbo.buoi_day_pt b ON b.ma_buoi_day=dg.ma_buoi_day WHERE b.ma_nv='NVTEST';
DELETE dbo.buoi_day_pt WHERE ma_nv = 'NVTEST';
DELETE dbo.lich_hen_pt WHERE ma_nv = 'NVTEST';
DELETE dbo.khung_pt WHERE ma_nv = 'NVTEST';
DELETE dbo.dang_ky_goi WHERE ma_dk IN ('DK-M4-1','DK-M4-2');
DELETE dbo.chi_tiet_hoa_don WHERE ma_hd IN ('HD-M4-1','HD-M4-2');
DELETE dbo.hoa_don WHERE ma_hd IN ('HD-M4-1','HD-M4-2');
DELETE dbo.hlv WHERE ma_nv = 'NVTEST';
DELETE dbo.lich_su_cong_tac WHERE ma_nv = 'NVTEST';
DELETE dbo.nhan_vien WHERE ma_nv = 'NVTEST';

SELECT stt, ket_qua, ca, chi_tiet FROM @kq ORDER BY stt;
SELECT tong = COUNT(*), dat = SUM(CASE WHEN ket_qua = 'DAT' THEN 1 ELSE 0 END) FROM @kq;
IF (SELECT COUNT(*) FROM @kq) <> 25 OR EXISTS (SELECT 1 FROM @kq WHERE ket_qua <> 'DAT')
    THROW 50590, N'Kiểm thử mảng Nhân sự, Tồn kho và PT chưa đạt đủ 25 ca.', 1;
GO
