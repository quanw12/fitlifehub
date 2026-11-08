/* 06b_VD5_go_giai_phap.sql: gỡ chỉ mục giải pháp mảng Quân, quay về trạng thái TRƯỚC để đo lại. */
SET QUOTED_IDENTIFIER ON;
USE FitLifeHub;
GO
DROP INDEX IF EXISTS ix_lsct_nv_khoang ON dbo.lich_su_cong_tac;
DROP INDEX IF EXISTS ix_buoi_day_pt_hlv_tg ON dbo.buoi_day_pt;
DROP INDEX IF EXISTS ix_nhan_vien_cn_hien_tai ON dbo.nhan_vien;
DROP INDEX IF EXISTS ix_ton_kho_cn ON dbo.ton_kho;
DROP INDEX IF EXISTS ix_nktk_sp_cn_tg ON dbo.nhat_ky_ton_kho;
DROP INDEX IF EXISTS ix_nktk_xuat_ban_tg ON dbo.nhat_ky_ton_kho;
GO
