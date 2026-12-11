/* =====================================================================
   06_VD5_ap_giai_phap.sql: chỉ mục giải pháp mảng Quân (VĐ5 và nhật ký kho).
   Chạy SAU khi đã đo TRƯỚC. Muốn đo lại TRƯỚC: chạy 06b_VD5_go_giai_phap.sql.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
USE FitLifeHub;
GO
/* VĐ5, tra giai đoạn tại ngày T: tìm theo (ma_nv, tu_ngay giảm dần), TOP 1 dừng ngay ở giai đoạn cần tìm.
   INCLUDE ma_cn, den_ngay, chuc_vu để không phải Key Lookup cho từng buổi dạy. */
CREATE INDEX ix_lsct_nv_khoang ON dbo.lich_su_cong_tac(ma_nv, tu_ngay DESC) INCLUDE (ma_cn, den_ngay, chuc_vu);

/* VĐ5, báo cáo hoa hồng: truy vấn đi từ vài chục giai đoạn công tác của HLV, mỗi giai đoạn seek một khoảng thời gian
   theo (ma_nv, thời gian). Đây là PT-KT08 của mảng PT, thêm INCLUDE để không phải Key Lookup. */
CREATE INDEX ix_buoi_day_pt_hlv_tg ON dbo.buoi_day_pt(ma_nv, thoi_gian_bd_thuc_te) INCLUDE (ma_cn, ket_qua);

/* QT-F02: nhân sự đang làm tại chi nhánh. */
CREATE INDEX ix_nhan_vien_cn_hien_tai ON dbo.nhan_vien(ma_cn_hien_tai) INCLUDE (ho_ten, chuc_vu, sdt) WHERE ma_cn_hien_tai IS NOT NULL;

/* QT-F09: xem tồn theo chi nhánh. PK là (ma_sp, ma_cn) nên không phục vụ tìm theo ma_cn. */
CREATE INDEX ix_ton_kho_cn ON dbo.ton_kho(ma_cn) INCLUDE (so_luong, muc_canh_bao);

/* Thẻ kho một sản phẩm tại một chi nhánh theo khoảng ngày. */
CREATE INDEX ix_nktk_sp_cn_tg ON dbo.nhat_ky_ton_kho(ma_sp, ma_cn, thoi_gian_gd) INCLUDE (loai_gd, so_luong_thay_doi, don_gia, ma_hd);

/* Bán chạy và doanh thu hàng hóa theo kỳ: chỉ mục lọc giữ dòng xuat_ban và hoan_huy để trừ hàng của hóa đơn đã hủy. */
CREATE INDEX ix_nktk_xuat_ban_tg ON dbo.nhat_ky_ton_kho(thoi_gian_gd) INCLUDE (ma_cn, ma_sp, so_luong_thay_doi, don_gia) WHERE loai_gd IN ('xuat_ban', 'hoan_huy');
GO
UPDATE STATISTICS dbo.lich_su_cong_tac WITH FULLSCAN;
UPDATE STATISTICS dbo.buoi_day_pt WITH FULLSCAN;
UPDATE STATISTICS dbo.nhat_ky_ton_kho WITH FULLSCAN;
UPDATE STATISTICS dbo.ton_kho WITH FULLSCAN;
UPDATE STATISTICS dbo.nhan_vien WITH FULLSCAN;
GO
