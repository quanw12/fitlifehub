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
DELETE dbo.buoi_day_pt WHERE ma_nv = 'NVTEST';
DELETE dbo.lich_hen_pt WHERE ma_nv = 'NVTEST';
DELETE dbo.hlv WHERE ma_nv = 'NVTEST';
DELETE dbo.lich_su_cong_tac WHERE ma_nv = 'NVTEST';
DELETE dbo.nhan_vien WHERE ma_nv = 'NVTEST';
DECLARE @kq TABLE(stt INT IDENTITY, ca NVARCHAR(120), ket_qua VARCHAR(10), chi_tiet NVARCHAR(300));
DECLARE @loi INT, @dk VARCHAR(20) = (SELECT TOP 1 ma_dk FROM dbo.dang_ky_goi ORDER BY ma_dk);

/* Nhân viên test: nhận việc tại CN01 ngày 01/01/2026, điều chuyển sang CN05 ngày 15/06/2026. */
EXEC dbo.sp_tao_nhan_vien 'NVTEST', 'LSTEST1', N'PT kiểm thử', 'hlv', 12000000, '2026-01-01', 'CN01';
INSERT dbo.hlv VALUES ('NVTEST', N'Tăng cơ');
EXEC dbo.sp_dieu_chuyen_nv 'NVTEST', 'CN05', '2026-06-15', 'LSTEST2', N'Kiểm thử K7';

INSERT @kq SELECT N'RB-Q03 điều chuyển đóng cũ, mở mới', CASE WHEN COUNT(*) = 2 AND MIN(den_ngay) = '2026-06-15' AND MAX(ma_cn) = 'CN05' THEN 'DAT' ELSE 'KHONG DAT' END, CONCAT(COUNT(*), N' giai đoạn') FROM dbo.lich_su_cong_tac WHERE ma_nv = 'NVTEST';
INSERT @kq SELECT N'RB-Q12 ma_cn_hien_tai đồng bộ qua trigger', CASE WHEN ma_cn_hien_tai = 'CN05' THEN 'DAT' ELSE 'KHONG DAT' END, ma_cn_hien_tai FROM dbo.nhan_vien WHERE ma_nv = 'NVTEST';
INSERT @kq SELECT N'RB-Q05 ngày 14/06 thuộc CN01', CASE WHEN ma_cn = 'CN01' THEN 'DAT' ELSE 'KHONG DAT' END, ma_cn FROM dbo.tvf_nv_chi_nhanh_tai_thoi_diem('NVTEST','2026-06-14');
INSERT @kq SELECT N'RB-Q05 ngày 15/06 thuộc giai đoạn mới CN05', CASE WHEN ma_cn = 'CN05' THEN 'DAT' ELSE 'KHONG DAT' END, ma_cn FROM dbo.tvf_nv_chi_nhanh_tai_thoi_diem('NVTEST','2026-06-15');

/* K7: buổi ngày 10/06 tính cho CN01, buổi ngày 20/06 tính cho CN05. */
INSERT dbo.lich_hen_pt(ma_lich, ma_dk, ma_cn, ma_nv, ngay_hen, gio_bat_dau, trang_thai) VALUES
('LHTEST1',@dk,'CN01','NVTEST','2026-06-10','10:00','da_hoan_thanh'),
('LHTEST2',@dk,'CN05','NVTEST','2026-06-20','10:00','vang_mat');
INSERT dbo.buoi_day_pt(ma_buoi_day, ma_lich, ma_nv, ma_cn, thoi_gian_bd_thuc_te, thoi_gian_kt_thuc_te, ket_qua) VALUES
('BDTEST1','LHTEST1','NVTEST','CN01','2026-06-10 10:00','2026-06-10 11:00','hoan_thanh'),
('BDTEST2','LHTEST2','NVTEST','CN05','2026-06-20 10:00','2026-06-20 11:00','vang_mat');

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
INSERT dbo.lich_hen_pt(ma_lich, ma_dk, ma_cn, ma_nv, ngay_hen, gio_bat_dau, trang_thai) VALUES ('LHTEST3',@dk,'CN05','NVTEST','2026-12-10','09:00','da_dat');
BEGIN TRY
    EXEC dbo.sp_dieu_chuyen_nv 'NVTEST', 'CN02', '2026-12-01', 'LSTEST4';
    INSERT @kq VALUES (N'RB-Q19 từ chối điều chuyển khi còn lịch', 'KHONG DAT', N'Không báo lỗi');
END TRY BEGIN CATCH
    INSERT @kq VALUES (N'RB-Q19 từ chối điều chuyển khi còn lịch', CASE WHEN ERROR_NUMBER() = 50505 THEN 'DAT' ELSE 'KHONG DAT' END, ERROR_MESSAGE());
END CATCH;
INSERT @kq SELECT N'RB-Q03 từ chối thì giai đoạn cũ còn nguyên', CASE WHEN COUNT(*) = 2 AND SUM(CASE WHEN den_ngay IS NULL THEN 1 ELSE 0 END) = 1 THEN 'DAT' ELSE 'KHONG DAT' END, CONCAT(COUNT(*), N' giai đoạn') FROM dbo.lich_su_cong_tac WHERE ma_nv = 'NVTEST';

/* RB-Q19 cho nghỉ việc. */
BEGIN TRY
    EXEC dbo.sp_nghi_viec_nv 'NVTEST', '2026-12-01';
    INSERT @kq VALUES (N'RB-Q19 từ chối nghỉ việc khi còn lịch', 'KHONG DAT', N'Không báo lỗi');
END TRY BEGIN CATCH
    INSERT @kq VALUES (N'RB-Q19 từ chối nghỉ việc khi còn lịch', CASE WHEN ERROR_NUMBER() = 50505 THEN 'DAT' ELSE 'KHONG DAT' END, ERROR_MESSAGE());
END CATCH;

/* Hết lịch thì nghỉ việc được; ma_cn_hien_tai về NULL. */
UPDATE dbo.lich_hen_pt SET trang_thai = 'hlv_huy', thoi_gian_huy = SYSDATETIME() WHERE ma_lich = 'LHTEST3';
EXEC dbo.sp_nghi_viec_nv 'NVTEST', '2026-12-01';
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

/* Dọn dữ liệu test. */
DELETE dbo.nhat_ky_ton_kho WHERE ma_sp = 'SPTEST';
DELETE dbo.ton_kho WHERE ma_sp = 'SPTEST';
DELETE dbo.san_pham WHERE ma_sp = 'SPTEST';
DELETE dbo.buoi_day_pt WHERE ma_nv = 'NVTEST';
DELETE dbo.lich_hen_pt WHERE ma_nv = 'NVTEST';
DELETE dbo.hlv WHERE ma_nv = 'NVTEST';
DELETE dbo.lich_su_cong_tac WHERE ma_nv = 'NVTEST';
DELETE dbo.nhan_vien WHERE ma_nv = 'NVTEST';

SELECT stt, ket_qua, ca, chi_tiet FROM @kq ORDER BY stt;
SELECT tong = COUNT(*), dat = SUM(CASE WHEN ket_qua = 'DAT' THEN 1 ELSE 0 END) FROM @kq;
GO
