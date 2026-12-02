"""Đo các truy vấn trên một CSDL FitLifeHub_... sau khi chạy khoi_tao.ps1."""

import argparse
import csv
from datetime import date
from math import ceil
from pathlib import Path
import re
from statistics import median
from time import perf_counter

import pyodbc


def rows(db, sql, *params):
    with db.cursor() as cursor:
        cursor.execute(sql, *params)
        while cursor.description is None:
            if not cursor.nextset():
                return []
        return [tuple(row) for row in cursor.fetchall()]


def compare(db, label, before, after, params=()):
    expected = rows(db, before, *params)
    assert expected == rows(db, after, *params), f"Kết quả khác nhau ở {label}"
    a, b = [], []
    for _ in range(5):
        for query, durations in ((before, a), (after, b)):
            start = perf_counter()
            rows(db, query, *params)
            durations.append((perf_counter() - start) * 1000)
    return label, "5 lần mỗi cách, cache nóng", median(a), median(b), ""


def run(args):
    with pyodbc.connect(
        "DRIVER={ODBC Driver 18 for SQL Server};"
        f"SERVER={args.server};DATABASE={args.database};"
        "Trusted_Connection=yes;TrustServerCertificate=yes;",
        autocommit=True, timeout=10,
    ) as db:
        db.timeout = 120
        a, b = date(2026, 10, 1), date(2026, 11, 1)
        members = rows(db, """
            SELECT TOP(24) d.ma_hv,MIN(d.ma_cn)
            FROM dbo.dang_ky_goi d JOIN dbo.hoi_vien h ON h.ma_hv=d.ma_hv
            WHERE d.trang_thai='con_hieu_luc' AND h.trang_thai='hoat_dong'
              AND CONVERT(date,SYSDATETIME()) BETWEEN d.ngay_bat_dau AND d.ngay_het_han
              AND NOT EXISTS(SELECT 1 FROM dbo.check_in c WHERE c.ma_hv=d.ma_hv
                             AND c.ket_qua='hop_le' AND c.thoi_gian_ra IS NULL)
            GROUP BY d.ma_hv ORDER BY d.ma_hv
            """)
        assert len(members) == 24, "Cần 24 hội viên đủ điều kiện"
        valid = """
            SELECT CONVERT(int,CASE WHEN EXISTS (
                SELECT 1 FROM dbo.dang_ky_goi d {hint}
                WHERE d.ma_hv=? AND d.ma_cn=? AND d.trang_thai='con_hieu_luc'
                  AND CONVERT(date,SYSDATETIME()) BETWEEN d.ngay_bat_dau AND d.ngay_het_han
            ) THEN 1 ELSE 0 END)
            """
        results = [compare(db, "VĐ1 · Đọc quyền vào", valid.format(hint="WITH (INDEX(0))"),
                           valid.format(hint="WITH (INDEX(ix_dk_check_in))"), members[0])]
        capture = """
            BEGIN TRANSACTION;
            EXEC dbo.sp_check_in ?,?;
            ROLLBACK TRANSACTION;
            """
        elapsed = []
        for hv, cn in members:
            start = perf_counter()
            assert rows(db, capture, hv, f"QR-{cn}") == [("hop_le",)]
            # Đảm bảo câu ROLLBACK đã xong trước lượt tiếp theo.
            rows(db, "IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;")
            elapsed.append((perf_counter() - start) * 1000)
        results.append(("VĐ1 · Xác thực và ghi log", "24 lượt tuần tự, có quay lui",
                        "", median(elapsed), sorted(elapsed)[ceil(.95 * len(elapsed)) - 1]))

        # Bảng đối chứng giống bố trí ban đầu, chỉ có clustered index theo thời gian.
        rows(db, """SELECT ma_check_in,ma_cua,thoi_gian_vao,thoi_gian_ra,ket_qua
                    INTO #log_before FROM dbo.check_in;""")
        rows(db, "CREATE CLUSTERED INDEX c ON #log_before(thoi_gian_vao,ma_check_in);")
        root = Path(__file__).resolve().parents[1]
        m1 = (root / "sql/10_m1_hoi_vien.sql").read_text(encoding="utf-8")
        definition = re.search(r"^CREATE OR ALTER PROCEDURE dbo\.sp_lap_day\b(.*?)^GO\b", m1, re.M | re.S)[1]
        rows(db, "CREATE PROCEDURE #lap_day_before" + definition.replace("FROM dbo.check_in i", "FROM #log_before i"))
        results.append(compare(db, "VĐ3 · Lấp đầy CN01 tháng 10", "EXEC #lap_day_before 'CN01',?,?",
                               "EXEC dbo.sp_lap_day 'CN01',?,?", (a, b)))
        results.append(compare(db, "VĐ3 · Doanh thu CN01 tháng 10", """
            SELECT t.loai,SUM(t.tien),COUNT(DISTINCT h.ma_hd)
            FROM dbo.hoa_don h CROSS APPLY dbo.tvf_tien_dong_hoa_don(h.ma_hd) t
            WHERE h.trang_thai='da_thanh_toan' AND h.ma_cn='CN01' AND h.ngay_lap>=? AND h.ngay_lap<?
            GROUP BY t.loai ORDER BY t.loai
            """, """
            SELECT loai_dich_vu,SUM(tong_doanh_thu),SUM(so_hoa_don)
            FROM dbo.doanh_thu_ngay WHERE ma_cn='CN01' AND ngay_doanh_thu>=? AND ngay_doanh_thu<?
            GROUP BY loai_dich_vu ORDER BY loai_dich_vu
            """, (a, b)))
        rows(db, "SELECT TOP(500) ma_hv INTO #mau FROM dbo.hoi_vien ORDER BY ma_hv")
        results.append(compare(db, "VĐ4 · Hạng và điểm 500 hội viên", """
            SELECT m.ma_hv,t.chi_tieu,p.diem,k.ma_hang FROM #mau m
            CROSS APPLY (SELECT COALESCE(SUM(tong_thanh_toan),0) chi_tieu FROM dbo.hoa_don
                WHERE ma_hv=m.ma_hv AND trang_thai='da_thanh_toan'
                  AND ngay_lap>DATEADD(MONTH,-12,CONVERT(date,SYSDATETIME()))
                  AND ngay_lap<=CONVERT(date,SYSDATETIME())) t
            CROSS APPLY (SELECT COALESCE(SUM(diem_thay_doi),0) diem FROM dbo.lich_su_diem WHERE ma_hv=m.ma_hv) p
            CROSS APPLY (SELECT TOP(1) ma_hang FROM dbo.hang_thanh_vien
                WHERE nguong_chi_tieu_tu<=t.chi_tieu ORDER BY nguong_chi_tieu_tu DESC) k
            ORDER BY m.ma_hv
            """, """
            SELECT m.ma_hv,l.tong_chi_tieu_12t,l.diem_tich_luy,l.ma_hang FROM #mau m
            JOIN dbo.loyalty_hoi_vien l ON l.ma_hv=m.ma_hv ORDER BY m.ma_hv
            """))
        queries = (root / "sql/05_truy_van_mang_quan.sql").read_text(encoding="utf-8")
        before = re.search(r"^--@id QM07C[^\n]*\n(.*?)^GO\b", queries, re.M | re.S)[1]
        after = re.search(r"^--@id QM07B[^\n]*\n(.*?)^GO\b", queries, re.M | re.S)[1]
        results.append(compare(db, "VĐ5 · Hoa hồng theo chi nhánh tháng 6", before, after))
    with args.output.open("w", newline="", encoding="utf-8") as file:
        writer = csv.writer(file)
        writer.writerow(("Hang muc", "Phep do", "Truoc ms (trung vi)", "Sau ms (trung vi)", "Sau ms (P95)"))
        for label, method, before, after, p95 in results:
            writer.writerow((label, method, round(before, 3) if before != "" else "",
                             round(after, 3), round(p95, 3) if p95 != "" else ""))
            print(label, before, after, p95)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--server", default=r"localhost\SQLEXPRESS")
    parser.add_argument("--database", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if not args.database.startswith("FitLifeHub_") or not args.database.replace("_", "").isalnum():
        parser.error("Chỉ đo trên CSDL kiểm thử có tiền tố FitLifeHub_.")
    run(args)
