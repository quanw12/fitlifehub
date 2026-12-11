/* =====================================================================
   04_doi_tuong_nhan_su_kho.sql (mảng Quân)
   Ràng buộc và logic VĐ5, tồn kho. KHÔNG tạo chỉ mục tối ưu truy vấn:
   chỉ mục nằm ở 06_VD5_ap_giai_phap.sql để đo được TRƯỚC/SAU.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
USE FitLifeHub;
GO

/* RB-Q07: áp FK ghép cho CSDL đã tạo theo phiên bản cũ. Kiểm dữ liệu trước khi bỏ hai FK riêng. */
IF OBJECT_ID(N'dbo.QT_FK04_nk_ton', N'F') IS NULL
BEGIN
    BEGIN TRY
        BEGIN TRAN;
        ALTER TABLE dbo.nhat_ky_ton_kho WITH CHECK
            ADD CONSTRAINT QT_FK04_nk_ton FOREIGN KEY (ma_sp, ma_cn) REFERENCES dbo.ton_kho(ma_sp, ma_cn);
        ALTER TABLE dbo.nhat_ky_ton_kho DROP CONSTRAINT IF EXISTS QT_FK04_nk_sp, QT_FK04_nk_cn;
        COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO

/* RB-Q01: mỗi nhân viên tối đa một giai đoạn đang mở. Đây là ràng buộc, không phải chỉ mục tối ưu. */
DROP INDEX IF EXISTS ux_lsct_nv_dang_mo ON dbo.lich_su_cong_tac;
CREATE UNIQUE INDEX ux_lsct_nv_dang_mo ON dbo.lich_su_cong_tac(ma_nv) WHERE den_ngay IS NULL;
GO

/* RB-Q02 và RB-Q12: chống chồng khoảng, đồng bộ ma_cn_hien_tai. */
CREATE OR ALTER TRIGGER dbo.trg_lsct_chong_chong_lan ON dbo.lich_su_cong_tac
AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN dbo.lich_su_cong_tac l ON l.ma_nv = i.ma_nv AND l.ma_ls <> i.ma_ls
        WHERE l.tu_ngay < ISNULL(i.den_ngay, '9999-12-31') AND i.tu_ngay < ISNULL(l.den_ngay, '9999-12-31'))
    BEGIN
        ROLLBACK;
        THROW 50501, N'RB-Q02: giai đoạn công tác bị chồng khoảng.', 1;
    END

    UPDATE v SET v.ma_cn_hien_tai = m.ma_cn
    FROM dbo.nhan_vien v
    JOIN (SELECT DISTINCT ma_nv FROM inserted) i ON i.ma_nv = v.ma_nv
    OUTER APPLY (SELECT l.ma_cn FROM dbo.lich_su_cong_tac l WHERE l.ma_nv = v.ma_nv AND l.den_ngay IS NULL) m
    WHERE ISNULL(v.ma_cn_hien_tai, '') <> ISNULL(m.ma_cn, '');
END;
GO

/* RB-Q05: chi nhánh công tác tại ngày T. Inline TVF, chi phí được gộp vào kế hoạch của câu gọi. */
CREATE OR ALTER FUNCTION dbo.tvf_nv_chi_nhanh_tai_thoi_diem(@ma_nv VARCHAR(20), @ngay DATE)
RETURNS TABLE AS RETURN
SELECT TOP (1) l.ma_ls, l.ma_nv, l.ma_cn, l.tu_ngay, l.den_ngay, l.chuc_vu
FROM dbo.lich_su_cong_tac l
WHERE l.ma_nv = @ma_nv AND l.tu_ngay <= @ngay AND (l.den_ngay IS NULL OR @ngay < l.den_ngay)
ORDER BY l.tu_ngay DESC;
GO

/* RB-Q16: tạo nhân viên cùng giai đoạn tuyen_moi trong một giao dịch. */
CREATE OR ALTER PROCEDURE dbo.sp_tao_nhan_vien
    @ma_nv VARCHAR(20), @ma_ls VARCHAR(20), @ho_ten NVARCHAR(100), @chuc_vu VARCHAR(20),
    @luong DECIMAL(12,0), @ngay_vao DATE, @ma_cn VARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRY
    BEGIN TRAN;
        INSERT dbo.nhan_vien(ma_nv, ho_ten, chuc_vu, luong_co_ban, ngay_vao_lam, trang_thai, ma_cn_hien_tai)
        VALUES (@ma_nv, @ho_ten, @chuc_vu, @luong, @ngay_vao, 'dang_lam', @ma_cn);
        INSERT dbo.lich_su_cong_tac(ma_ls, ma_nv, ma_cn, tu_ngay, den_ngay, chuc_vu, loai_thay_doi)
        VALUES (@ma_ls, @ma_nv, @ma_cn, @ngay_vao, NULL, @chuc_vu, 'tuyen_moi');
    COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO

/* RB-Q03, RB-Q04, RB-Q19 (PT-RB20): điều chuyển đóng cũ, mở mới trong một giao dịch. */
CREATE OR ALTER PROCEDURE dbo.sp_dieu_chuyen_nv
    @ma_nv VARCHAR(20), @ma_cn_moi VARCHAR(20), @ngay DATE, @ma_ls_moi VARCHAR(20), @ghi_chu NVARCHAR(255) = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRY
    BEGIN TRAN;
        /* Khóa dòng hlv, cùng khóa với thủ tục đặt lịch của mảng PT. */
        DECLARE @x VARCHAR(20);
        SELECT @x = ma_nv FROM dbo.hlv WITH (UPDLOCK, ROWLOCK) WHERE ma_nv = @ma_nv;

        DECLARE @ls VARCHAR(20), @cn_cu VARCHAR(20), @tu DATE, @cv VARCHAR(20);
        SELECT @ls = ma_ls, @cn_cu = ma_cn, @tu = tu_ngay, @cv = chuc_vu
        FROM dbo.lich_su_cong_tac WITH (UPDLOCK, HOLDLOCK)
        WHERE ma_nv = @ma_nv AND den_ngay IS NULL;

        IF @ls IS NULL THROW 50502, N'Nhân viên không có giai đoạn công tác đang mở.', 1;
        IF @cn_cu = @ma_cn_moi THROW 50503, N'Chi nhánh đích trùng chi nhánh hiện tại.', 1;
        IF @ngay <= @tu THROW 50504, N'Ngày điều chuyển phải sau ngày bắt đầu giai đoạn hiện tại.', 1;
        IF EXISTS (SELECT 1 FROM dbo.lich_hen_pt WHERE ma_nv = @ma_nv AND ma_cn = @cn_cu AND trang_thai = 'da_dat' AND ngay_hen >= @ngay)
            THROW 50505, N'RB-Q19: HLV còn lịch PT đã đặt từ ngày hiệu lực ở chi nhánh cũ.', 1;
        IF @ngay > CONVERT(DATE, SYSDATETIME()) THROW 50506, N'Chỉ ghi nhận điều chuyển có hiệu lực từ hôm nay trở về trước; chưa hỗ trợ đặt lịch điều chuyển tương lai.', 1;

        /* Khung chưa có lịch ở chi nhánh cũ không còn được mở sau ngày điều chuyển. */
        UPDATE dbo.khung_pt SET dang_mo = 0
        WHERE ma_nv = @ma_nv AND ma_cn = @cn_cu AND ngay >= @ngay AND dang_mo = 1;

        UPDATE dbo.lich_su_cong_tac SET den_ngay = @ngay WHERE ma_ls = @ls;
        INSERT dbo.lich_su_cong_tac(ma_ls, ma_nv, ma_cn, tu_ngay, den_ngay, chuc_vu, loai_thay_doi, ghi_chu)
        VALUES (@ma_ls_moi, @ma_nv, @ma_cn_moi, @ngay, NULL, @cv, 'dieu_chuyen', @ghi_chu);
    COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO

/* QT-F06, RB-Q12, RB-Q19: nghỉ việc đóng giai đoạn đang mở. */
CREATE OR ALTER PROCEDURE dbo.sp_nghi_viec_nv @ma_nv VARCHAR(20), @ngay DATE
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRY
    BEGIN TRAN;
        DECLARE @x VARCHAR(20);
        SELECT @x = ma_nv FROM dbo.hlv WITH (UPDLOCK, ROWLOCK) WHERE ma_nv = @ma_nv;
        IF EXISTS (SELECT 1 FROM dbo.lich_hen_pt WHERE ma_nv = @ma_nv AND trang_thai = 'da_dat' AND ngay_hen >= @ngay)
            THROW 50505, N'RB-Q19: HLV còn lịch PT đã đặt từ ngày nghỉ việc.', 1;
        UPDATE dbo.khung_pt SET dang_mo = 0
        WHERE ma_nv = @ma_nv AND ngay >= @ngay AND dang_mo = 1;
        UPDATE dbo.lich_su_cong_tac SET den_ngay = @ngay WHERE ma_nv = @ma_nv AND den_ngay IS NULL;
        IF @@ROWCOUNT = 0 THROW 50502, N'Nhân viên không có giai đoạn công tác đang mở.', 1;
        UPDATE dbo.nhan_vien SET trang_thai = 'nghi_viec', ma_cn_hien_tai = NULL WHERE ma_nv = @ma_nv;
    COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO

/* PT-RB19, RB-Q14: hoa hồng theo chi nhánh CÔNG TÁC tại ngày dạy, không đọc ma_cn_hien_tai.
   @ma_cn NULL là toàn hệ thống. Kỳ là [@tu, @den). */
CREATE OR ALTER PROCEDURE dbo.sp_tinh_hoa_hong_pt @tu DATETIME2(0), @den DATETIME2(0), @ma_cn VARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    /* Đi từ các giai đoạn công tác giao với kỳ. RB-Q02 bảo đảm mỗi buổi khớp đúng một giai đoạn.
       Cận so sánh đóng-mở [tu_ngay, den_ngay) trùng với quy ước của tvf_nv_chi_nhanh_tai_thoi_diem. */
    SELECT b.ma_nv, nv.ho_ten, l.ma_cn, cn.ten_cn,
           so_buoi = COUNT(*),
           muc_moi_buoi = cn.muc_hoa_hong_moi_buoi,
           hoa_hong = COUNT(*) * cn.muc_hoa_hong_moi_buoi
    FROM dbo.lich_su_cong_tac l
    JOIN dbo.buoi_day_pt b ON b.ma_nv = l.ma_nv AND b.thoi_gian_bd_thuc_te >= l.tu_ngay
                          AND (l.den_ngay IS NULL OR b.thoi_gian_bd_thuc_te < l.den_ngay)
    JOIN dbo.chi_nhanh cn ON cn.ma_cn = l.ma_cn
    JOIN dbo.nhan_vien nv ON nv.ma_nv = b.ma_nv
    WHERE l.chuc_vu = 'hlv' AND l.tu_ngay < @den AND (l.den_ngay IS NULL OR l.den_ngay > @tu)
      AND b.thoi_gian_bd_thuc_te >= @tu AND b.thoi_gian_bd_thuc_te < @den
      AND b.ket_qua IN ('hoan_thanh','vang_mat')
      AND (@ma_cn IS NULL OR l.ma_cn = @ma_cn)
    GROUP BY b.ma_nv, nv.ho_ten, l.ma_cn, cn.ten_cn, cn.muc_hoa_hong_moi_buoi
    ORDER BY l.ma_cn, b.ma_nv
    OPTION (RECOMPILE);
END;
GO

/* ---------- Tồn kho: RB-Q06, RB-Q07, RB-Q08, RB-Q15, RB-Q17 ---------- */
IF OBJECT_ID('dbo.seq_nhat_ky_ton_kho') IS NULL
    CREATE SEQUENCE dbo.seq_nhat_ky_ton_kho AS BIGINT START WITH 50000000;
GO
CREATE OR ALTER PROCEDURE dbo.sp_ghi_bien_dong_ton
    @ma_sp VARCHAR(20), @ma_cn VARCHAR(20), @thay_doi INT, @loai VARCHAR(20), @don_gia DECIMAL(12,0),
    @ma_nv VARCHAR(20) = NULL, @ma_hd VARCHAR(20) = NULL, @ma_phieu VARCHAR(30) = NULL, @ghi_chu NVARCHAR(255) = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRY
    BEGIN TRAN;
        IF @loai IN ('xuat_ban', 'hoan_huy') AND NOT EXISTS (
            SELECT 1 FROM dbo.hoa_don WITH (HOLDLOCK)
            WHERE ma_hd = @ma_hd AND ma_cn = @ma_cn AND ma_nv = @ma_nv)
            THROW 50519, N'Chi nhánh và nhân viên ghi kho phải khớp với hóa đơn.', 1;

        /* Trừ có điều kiện trong một lệnh: hai quầy cùng bán món cuối thì lệnh sau thấy tồn 0 và không khớp dòng. */
        UPDATE dbo.ton_kho WITH (UPDLOCK, ROWLOCK)
        SET so_luong = so_luong + @thay_doi
        WHERE ma_sp = @ma_sp AND ma_cn = @ma_cn AND so_luong + @thay_doi >= 0;
        IF @@ROWCOUNT = 0 THROW 50510, N'RB-Q06: không đủ tồn kho hoặc chưa có dòng tồn.', 1;

        INSERT dbo.nhat_ky_ton_kho(ma_giao_dich, ma_sp, ma_cn, ma_nv, ma_hd, thoi_gian_gd, loai_gd, so_luong_thay_doi, don_gia, ma_phieu, ghi_chu)
        VALUES ('NK' + CAST(NEXT VALUE FOR dbo.seq_nhat_ky_ton_kho AS VARCHAR), @ma_sp, @ma_cn, @ma_nv, @ma_hd, SYSDATETIME(), @loai, @thay_doi, @don_gia, @ma_phieu, @ghi_chu);
    COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO
CREATE OR ALTER PROCEDURE dbo.sp_nhap_hang @ma_sp VARCHAR(20), @ma_cn VARCHAR(20), @so_luong INT, @gia_nhap DECIMAL(12,0), @ma_nv VARCHAR(20), @ma_phieu VARCHAR(30)
AS EXEC dbo.sp_ghi_bien_dong_ton @ma_sp, @ma_cn, @so_luong, 'nhap', @gia_nhap, @ma_nv, NULL, @ma_phieu;
GO
/* Mảng Hóa đơn gọi thủ tục này trong giao dịch lập dòng sản phẩm. */
CREATE OR ALTER PROCEDURE dbo.sp_xuat_ban_ton @ma_hd VARCHAR(20), @ma_sp VARCHAR(20), @so_luong INT, @don_gia DECIMAL(12,0)
AS
BEGIN
    SET NOCOUNT ON;
    IF @so_luong IS NULL OR @so_luong <= 0
        THROW 50512, N'Số lượng xuất bán phải lớn hơn 0.', 1;
    DECLARE @cn VARCHAR(20), @nv VARCHAR(20), @tru INT = -@so_luong;
    SELECT @cn = ma_cn, @nv = ma_nv FROM dbo.hoa_don WHERE ma_hd = @ma_hd;
    IF @cn IS NULL THROW 50511, N'Không tìm thấy hóa đơn.', 1;
    EXEC dbo.sp_ghi_bien_dong_ton @ma_sp, @cn, @tru, 'xuat_ban', @don_gia, @nv, @ma_hd;
END;
GO
CREATE OR ALTER PROCEDURE dbo.sp_kiem_ke @ma_sp VARCHAR(20), @ma_cn VARCHAR(20), @so_dem INT, @ma_nv VARCHAR(20), @ly_do NVARCHAR(255)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF @so_dem IS NULL OR @so_dem < 0
        THROW 50513, N'Số lượng kiểm kê phải là số không âm.', 1;
    BEGIN TRY
    BEGIN TRAN;
        DECLARE @ton INT, @lech INT, @gia DECIMAL(12,0);
        SELECT @ton = so_luong FROM dbo.ton_kho WITH (UPDLOCK, ROWLOCK) WHERE ma_sp = @ma_sp AND ma_cn = @ma_cn;
        IF @ton IS NULL THROW 50510, N'Chưa có dòng tồn cho sản phẩm tại chi nhánh này.', 1;
        SET @lech = @so_dem - @ton;
        IF @lech <> 0 AND NULLIF(TRIM(@ly_do), N'') IS NULL
            THROW 50514, N'Phải ghi lý do khi kiểm kê có chênh lệch.', 1;
        SELECT @gia = gia_ban FROM dbo.san_pham WHERE ma_sp = @ma_sp;
        IF @lech <> 0 EXEC dbo.sp_ghi_bien_dong_ton @ma_sp, @ma_cn, @lech, 'kiem_ke', @gia, @ma_nv, NULL, NULL, @ly_do;
    COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO
CREATE OR ALTER PROCEDURE dbo.sp_dieu_chuyen_hang @ma_sp VARCHAR(20), @cn_nguon VARCHAR(20), @cn_dich VARCHAR(20), @so_luong INT, @ma_nv VARCHAR(20), @ma_phieu VARCHAR(30)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF @cn_nguon IS NULL OR @cn_dich IS NULL OR @cn_nguon = @cn_dich
        THROW 50515, N'Chi nhánh nguồn và đích phải khác nhau.', 1;
    IF @so_luong IS NULL OR @so_luong <= 0 OR NULLIF(TRIM(@ma_phieu), '') IS NULL
        THROW 50516, N'Điều chuyển cần mã phiếu và số lượng lớn hơn 0.', 1;

    DECLARE @gia DECIMAL(12,0), @tru INT = -@so_luong;
    DECLARE @cn_truoc VARCHAR(20) = IIF(@cn_nguon < @cn_dich, @cn_nguon, @cn_dich);
    DECLARE @cn_sau VARCHAR(20) = IIF(@cn_nguon < @cn_dich, @cn_dich, @cn_nguon);
    DECLARE @ton_truoc INT, @ton_sau INT, @khoa INT;
    DECLARE @tai_nguyen NVARCHAR(255) = CONCAT(N'PhieuDieuChuyen:', UPPER(TRIM(@ma_phieu)));
    SELECT @gia = gia_ban FROM dbo.san_pham WHERE ma_sp = @ma_sp;
    BEGIN TRY
    BEGIN TRAN;
        /* Một mã phiếu định danh một cặp xuất/nhập. Hai phiên dùng cùng mã phải kiểm tra lần lượt. */
        EXEC @khoa = sys.sp_getapplock @Resource = @tai_nguyen, @LockMode = 'Exclusive',
            @LockOwner = 'Transaction', @LockTimeout = 5000;
        IF @khoa < 0 THROW 50518, N'Không khóa được phiếu điều chuyển.', 1;
        IF EXISTS (SELECT 1 FROM dbo.nhat_ky_ton_kho WHERE loai_gd = 'dieu_chuyen' AND ma_phieu = TRIM(@ma_phieu))
            THROW 50517, N'Mã phiếu điều chuyển đã được ghi nhận.', 1;

        /* Khóa hai cặp tồn theo cùng thứ tự dù hai yêu cầu chuyển ngược hướng. */
        SELECT @ton_truoc = so_luong FROM dbo.ton_kho WITH (UPDLOCK, ROWLOCK) WHERE ma_sp = @ma_sp AND ma_cn = @cn_truoc;
        SELECT @ton_sau = so_luong FROM dbo.ton_kho WITH (UPDLOCK, ROWLOCK) WHERE ma_sp = @ma_sp AND ma_cn = @cn_sau;
        IF @ton_truoc IS NULL OR @ton_sau IS NULL
            THROW 50510, N'Chưa có dòng tồn ở chi nhánh nguồn hoặc đích.', 1;

        SET @ma_phieu = TRIM(@ma_phieu);
        EXEC dbo.sp_ghi_bien_dong_ton @ma_sp, @cn_nguon, @tru, 'dieu_chuyen', @gia, @ma_nv, NULL, @ma_phieu;
        EXEC dbo.sp_ghi_bien_dong_ton @ma_sp, @cn_dich, @so_luong, 'dieu_chuyen', @gia, @ma_nv, NULL, @ma_phieu;
    COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO
PRINT N'Đã tạo đối tượng mảng Nhân sự, Tồn kho.';
GO
