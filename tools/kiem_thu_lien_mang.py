"""Chạy giao dịch thật trên một CSDL FitLifeHub_... dành riêng cho kiểm thử."""

import argparse
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, time, timedelta
from threading import Barrier
from uuid import uuid4

import pyodbc


def query(db, sql, *values):
    with db.cursor() as cursor:
        cursor.execute(sql, *values)
        while cursor.description is None:
            if not cursor.nextset():
                return None
        return cursor.fetchone()


def error_number(exc, number):
    return f"({number})" in str(exc)


def reject(number, call):
    try:
        call()
    except pyodbc.Error as exc:
        if error_number(exc, number):
            return
        raise
    raise AssertionError(f"Yêu cầu phải bị từ chối với mã {number}")


def simultaneous(connect, *commands):
    start = Barrier(len(commands))

    def run(command):
        with connect() as db:
            start.wait(timeout=15)
            try:
                query(db, *command)
            except pyodbc.Error as exc:
                return str(exc)
            return None

    with ThreadPoolExecutor(max_workers=len(commands)) as pool:
        return list(pool.map(run, commands))


def test(connect):
    run = uuid4().hex[:10]

    def key(kind):
        return f"{kind}-{uuid4().hex[:14]}"

    with connect() as db:
        now, = query(db, "SELECT SYSDATETIME()")
        day = now.date()
        seller, = query(db, """
            SELECT TOP(1) ma_nv FROM dbo.lich_su_cong_tac
            WHERE ma_cn='CN01' AND chuc_vu IN ('le_tan','ban_hang')
              AND tu_ngay<=? AND (den_ngay IS NULL OR den_ngay>?) ORDER BY ma_nv
            """, day, day)
        next_day = day + timedelta(days=1)

        def trainer(branch):
            return query(db, """
                SELECT TOP(1) l.ma_nv FROM dbo.lich_su_cong_tac l
                JOIN dbo.hlv h ON h.ma_nv=l.ma_nv JOIN dbo.nhan_vien n ON n.ma_nv=l.ma_nv
                WHERE ma_cn=? AND l.chuc_vu='hlv' AND n.trang_thai='dang_lam'
                  AND tu_ngay<=? AND (den_ngay IS NULL OR den_ngay>?) ORDER BY l.ma_nv
                """, branch, next_day, next_day)[0]

        def member(index):
            code = key("HV")
            digits = f"{int(run,16) % 1000000:06d}{index}"
            query(db, """
                INSERT dbo.hoi_vien(ma_hv,ho_ten,sdt,cccd,gioi_tinh,ngay_sinh,ngay_dang_ky,trang_thai)
                VALUES (?,N'Hội viên kiểm thử liên mảng',?,?,'nam','1990-01-01',?,'hoat_dong')
                """, code, "099" + digits, "09999" + digits, day)
            return code

        def invoice(hv, product=False):
            code = key("HD")
            items = "INSERT @dong VALUES (2,'san_pham','SP001',1);" if product else ""
            query(db, f"""
                DECLARE @dong dbo.DongHoaDon;
                INSERT @dong VALUES (1,'goi','GOI06',1);
                {items}
                EXEC dbo.sp_tao_hoa_don ?,?,'CN01',?,0,@dong;
                """, code, hv, seller)
            return code, query(db, "SELECT tong_thanh_toan FROM dbo.hoa_don WHERE ma_hd=?", code)[0]

        hv_a, hv_b = member(1), member(2)
        state, = query(db, "SELECT dang_ban FROM dbo.goi_chi_nhanh WHERE ma_cn='CN01' AND ma_goi='GOI06'")
        query(db, "UPDATE dbo.goi_chi_nhanh SET dang_ban=0 WHERE ma_cn='CN01' AND ma_goi='GOI06'")
        try:
            reject(51104, lambda: invoice(hv_a))
        finally:
            query(db, "UPDATE dbo.goi_chi_nhanh SET dang_ban=? WHERE ma_cn='CN01' AND ma_goi='GOI06'", state)
        since, = query(db, "SELECT ngay_bat_dau FROM dbo.chi_nhanh_dich_vu WHERE ma_cn='CN01' AND ma_dv='DV04'")
        query(db, "UPDATE dbo.chi_nhanh_dich_vu SET ngay_bat_dau=? WHERE ma_cn='CN01' AND ma_dv='DV04'", next_day)
        try:
            reject(51104, lambda: invoice(hv_a))
        finally:
            query(db, "UPDATE dbo.chi_nhanh_dich_vu SET ngay_bat_dau=? WHERE ma_cn='CN01' AND ma_dv='DV04'", since)
        print("ĐẠT M1/M3 · Gói ngừng bán và dịch vụ chưa bắt đầu bị từ chối")
        stock, = query(db, "SELECT so_luong FROM dbo.ton_kho WHERE ma_cn='CN01' AND ma_sp='SP001'")
        if stock < 1:
            query(db, "EXEC dbo.sp_nhap_hang 'SP001','CN01',1,0,?,?", seller, key("NK"))
            stock = 1
        hd_a, a_total = invoice(hv_a, product=True)
        hd_a2, a2_total = invoice(hv_a)
        hd_b, b_total = invoice(hv_b)
        sold, moved = query(db, """
            SELECT (SELECT COALESCE(SUM(so_luong),0) FROM dbo.chi_tiet_hoa_don
                    WHERE ma_hd=? AND loai_dong='san_pham'),
                   (SELECT COALESCE(SUM(so_luong_thay_doi),0) FROM dbo.nhat_ky_ton_kho
                    WHERE ma_hd=? AND loai_gd='xuat_ban')
            """, hd_a, hd_a)
        assert sold == -moved, (sold, moved)
        pay = "EXEC dbo.sp_thanh_toan ?,?,?,'tien_mat'"
        reject(51109, lambda: query(db, pay, hd_a, key("TT"), int(a_total + 1)))
        results = simultaneous(connect, (pay, hd_a, key("TT"), a_total), (pay, hd_a2, key("TT"), a2_total))
        assert results == [None, None], results
        query(db, pay, hd_b, key("TT"), b_total)
        spend, points = query(db, "SELECT tong_chi_tieu_12t,diem_tich_luy FROM dbo.loyalty_hoi_vien WHERE ma_hv=?", hv_a)
        assert spend == a_total + a2_total and points == a_total // 100000 + a2_total // 100000
        print("ĐẠT M3 · Từ chối thu vượt và hai thanh toán đồng thời không mất điểm/chi tiêu")

        assert query(db, "EXEC dbo.sp_check_in ?,'QR-CN02'", hv_a)[0] == "tu_choi"
        # DDL lưu chính xác tới giây nên hai lượt kiểm thử phải khác giây.
        query(db, "WAITFOR DELAY '00:00:01.100'")
        assert query(db, "EXEC dbo.sp_check_in ?,'QR-CN01'", hv_a)[0] == "hop_le"
        query(db, "WAITFOR DELAY '00:00:01.100'; EXEC dbo.sp_check_out ?,'QR-CN01'", hv_a)
        print("ĐẠT M1 · Gói mua ở CN01 bị từ chối ở CN02, vẫn vào/ra được ở CN01")

        def registration(hd):
            return query(db, """
                SELECT d.ma_dk FROM dbo.dang_ky_goi d JOIN dbo.chi_tiet_hoa_don c ON c.ma_cthd=d.ma_cthd
                WHERE c.ma_hd=?
                """, hd)[0]

        dk_a, dk_b = registration(hd_a2), registration(hd_b)
        nv_1, nv_2 = trainer("CN01"), trainer("CN02")
        # Dùng một ngày tương lai chưa có lịch thử để chạy lại được trên cùng CSDL.
        while query(db, "SELECT 1 FROM dbo.khung_pt WHERE ngay=? AND ma_nv IN (?,?)", next_day, nv_1, nv_2):
            next_day += timedelta(days=1)
        slot_1, = query(db, "EXEC dbo.sp_tao_khung_pt ?,'CN01',?,'10:00',1", nv_1, next_day)
        slot_2, = query(db, "EXEC dbo.sp_tao_khung_pt ?,'CN02',?,'10:00',1", nv_2, next_day)
        reject(51222, lambda: query(db,
            "INSERT dbo.khung_pt(ma_nv,ma_cn,ngay,gio_bat_dau) VALUES (?,'CN01',?,'23:00')",
            nv_1, next_day))
        balance, = query(db, "SELECT so_buoi_pt_con_lai FROM dbo.dang_ky_goi WHERE ma_dk=?", dk_a)
        query(db, "UPDATE dbo.dang_ky_goi SET so_buoi_pt_con_lai=0 WHERE ma_dk=?", dk_a)
        try:
            reject(51223, lambda: query(db, """
                INSERT dbo.lich_hen_pt(ma_lich,ma_dk,ma_cn,ma_nv,ngay_hen,gio_bat_dau,
                                       trang_thai,ma_khung)
                SELECT ?,?,ma_cn,ma_nv,ngay,gio_bat_dau,'da_dat',ma_khung
                FROM dbo.khung_pt WHERE ma_khung=?
                """, key("LH"), dk_a, slot_1))
        finally:
            query(db, "UPDATE dbo.dang_ky_goi SET so_buoi_pt_con_lai=? WHERE ma_dk=?", balance, dk_a)
        book = "EXEC dbo.sp_dat_lich_pt ?,?,?,?"
        reject(51209, lambda: query(db, book, key("LH"), hv_a, dk_a, slot_2))
        members, packages, appointments = (hv_a, hv_b), (dk_a, dk_b), (key("LH"), key("LH"))
        results = simultaneous(connect, *((book, appointments[i], members[i], packages[i], slot_1) for i in range(2)))
        assert results.count(None) == 1 and any(error_number(x, 51210) for x in results if x), results
        won = results.index(None)
        lost = 1 - won
        reject(51224, lambda: query(db,
            "UPDATE dbo.khung_pt SET dang_mo=0 WHERE ma_khung=?", slot_1))
        query(db, "EXEC dbo.sp_huy_lich_pt ?,?", appointments[won], members[won])
        reject(51220, lambda: query(db, """
            INSERT dbo.lich_hen_pt(ma_lich,ma_dk,ma_cn,ma_nv,ngay_hen,gio_bat_dau,
                                   trang_thai,ma_khung,ma_le_tan_dat)
            SELECT ?,?,ma_cn,ma_nv,ngay,gio_bat_dau,'da_dat',ma_khung,?
            FROM dbo.khung_pt WHERE ma_khung=?
            """, key("LH"), dk_a, nv_1, slot_1))
        query(db, book, appointments[lost], members[lost], packages[lost], slot_1)
        query(db, "EXEC dbo.sp_bao_luu_goi ?,0", packages[lost])
        assert query(db, "SELECT trang_thai FROM dbo.lich_hen_pt WHERE ma_lich=?", appointments[lost])[0] == "hoi_vien_huy"
        query(db, "EXEC dbo.sp_bao_luu_goi ?,1", packages[lost])
        print("ĐẠT M2 · Sai chi nhánh bị chặn, đặt đồng thời chỉ một người thắng, hủy giải phóng khung")

        opening, = query(db, """
            SELECT DATEPART(HOUR,gio_mo_cua) + CASE WHEN DATEPART(MINUTE,gio_mo_cua)>0 THEN 1 ELSE 0 END
            FROM dbo.chi_nhanh WHERE ma_cn='CN01'
            """)
        past_day = day if now.hour > opening else day - timedelta(days=1)
        hours = range(opening, min(now.hour, 21) if past_day == day else 21)
        past_hour = next(time(h) for h in hours if not query(db, """
            SELECT 1 FROM dbo.khung_pt WHERE ma_nv=? AND ngay=? AND gio_bat_dau=?
            """, nv_1, past_day, time(h)))
        if past_day < day:
            query(db, "UPDATE dbo.dang_ky_goi SET ngay_bat_dau=? WHERE ma_dk=?", past_day, dk_a)
        past_start = datetime.combine(past_day, past_hour)
        # Tạo lịch đã đến giờ để mô phỏng bước ghi kết quả, không sửa đồng hồ hệ thống.
        past_slot, = query(db, """
            INSERT dbo.khung_pt(ma_nv,ma_cn,ngay,gio_bat_dau) VALUES (?,'CN01',?,?);
            SELECT CONVERT(INT,SCOPE_IDENTITY());
            """, nv_1, past_day, past_hour)
        past_booking = key("LH")
        query(db, """
            INSERT dbo.lich_hen_pt(ma_lich,ma_dk,ma_cn,ma_nv,ngay_hen,gio_bat_dau,trang_thai,ma_khung)
            VALUES (?,?,'CN01',?,?,?,'da_dat',?)
            """, past_booking, dk_a, nv_1, past_day, past_hour, past_slot)
        result = "EXEC dbo.sp_ket_qua_pt ?,?,?,'hoan_thanh',?,?"
        ended = past_start + timedelta(hours=1)
        query(db, result, past_booking, nv_1, key("BD"), past_start, ended)
        reject(51215, lambda: query(db, result, past_booking, nv_1, key("BD"), past_start, ended))
        assert query(db, "SELECT so_buoi_pt_con_lai FROM dbo.dang_ky_goi WHERE ma_dk=?", dk_a)[0] == 11
        review = "EXEC dbo.sp_danh_gia_pt ?,?,?,5,N'Tốt'"
        reject(51218, lambda: query(db, review, key("DG"), past_booking, hv_b))
        query(db, review, key("DG"), past_booking, hv_a)
        reject(51219, lambda: query(db, review, key("DG"), past_booking, hv_a))
        result_id, = query(db, "SELECT ma_buoi_day FROM dbo.buoi_day_pt WHERE ma_lich=?", past_booking)
        reject(51221, lambda: query(db,
            "UPDATE dbo.danh_gia_hlv SET ma_hv=? WHERE ma_buoi_day=?", hv_b, result_id))
        reject(51111, lambda: query(db, "EXEC dbo.sp_huy_hoa_don ?,N'Kiểm hoàn gói đã dùng'", hd_a2))
        print("ĐẠT M2/M3 · Kết quả trừ một buổi, đánh giá đúng hội viên, gói đã dùng không được hoàn")

        query(db, "EXEC dbo.sp_huy_hoa_don ?,N'Kiểm hoàn hóa đơn hỗn hợp'", hd_a)
        query(db, "EXEC dbo.sp_huy_hoa_don ?,N'Kiểm hoàn lặp'", hd_a)
        assert query(db, "SELECT so_luong FROM dbo.ton_kho WHERE ma_cn='CN01' AND ma_sp='SP001'")[0] == stock
        refunded, = query(db, """
            SELECT COALESCE(SUM(so_luong_thay_doi),0) FROM dbo.nhat_ky_ton_kho
            WHERE ma_hd=? AND loai_gd IN ('xuat_ban','hoan_huy')
            """, hd_a)
        assert refunded == 0, refunded
        assert query(db, "SELECT tong_chi_tieu_12t FROM dbo.loyalty_hoi_vien WHERE ma_hv=?", hv_a)[0] == a2_total
        print("ĐẠT M3/M4 · Hủy toàn bộ hóa đơn hỗn hợp hoàn kho và điểm đúng một lần")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--server", default=r"localhost\SQLEXPRESS")
    parser.add_argument("--database", required=True)
    args = parser.parse_args()
    if not args.database.startswith("FitLifeHub_") or not args.database.replace("_", "").isalnum():
        parser.error("Chỉ chạy trên CSDL kiểm thử có tiền tố FitLifeHub_.")

    def open_connection():
        return pyodbc.connect(
            "DRIVER={ODBC Driver 18 for SQL Server};"
            f"SERVER={args.server};DATABASE={args.database};"
            "Trusted_Connection=yes;TrustServerCertificate=yes;",
            autocommit=True, timeout=10,
        )

    test(open_connection)
