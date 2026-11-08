#!/usr/bin/env python3
"""Ghép kết quả benchmark của cả nhóm thành docs/TONG_HOP_BENCHMARK_NHOM.md.

Đọc sql/ket_qua/mang_<ten>/TRUOC.csv và SAU.csv. Mảng chưa đo sẽ được liệt kê là còn thiếu.
Chạy lại sau mỗi lần có thành viên đo xong:  python tools/tong_hop_benchmark.py
"""
import csv
from pathlib import Path

GOC = Path(__file__).resolve().parent.parent
MANG = {"mang_thuan": "Thuận: Hội viên, Check-in (VĐ1, lấp đầy)",
        "mang_phong": "Phong: HLV, Lịch hẹn (VĐ2)",
        "mang_thanh": "Thanh: Hóa đơn, Loyalty (VĐ3, VĐ4)",
        "mang_quan": "Quân: Nhân sự, Tồn kho (VĐ5)"}


def nap(p):
    with open(p, encoding="utf-8-sig") as f:
        return {r["id"]: r for r in csv.DictReader(f)}


def main():
    out = ["# Tổng hợp benchmark cả nhóm", "",
           "Tệp này do `tools/tong_hop_benchmark.py` tạo, không sửa tay.", ""]
    thieu = []
    for thu_muc, ten in MANG.items():
        d = GOC / "sql" / "ket_qua" / thu_muc
        if not (d / "TRUOC.csv").exists() or not (d / "SAU.csv").exists():
            thieu.append(ten)
            continue
        a, b = nap(d / "TRUOC.csv"), nap(d / "SAU.csv")
        out += [f"## {ten}", "",
                "| Mã | Tần suất | Truy vấn | TRƯỚC ms | SAU ms | TRƯỚC reads | SAU reads | Giảm reads |",
                "|---|---|---|---:|---:|---:|---:|---:|"]
        for k, r in a.items():
            if k in b:
                x, y = int(r["logical_reads"]), int(b[k]["logical_reads"])
                giam = f"{(x - y) * 100 / x:.1f}%" if x else "0%"
                out.append(f"| {k} | {r['tan_suat']} | {r['mo_ta']} | {r['elapsed_ms_trung_vi']} | "
                           f"{b[k]['elapsed_ms_trung_vi']} | {x:,} | {y:,} | {giam} |")
        out.append("")
    if thieu:
        out += ["## Chưa có số đo", ""] + [f"- {t}" for t in thieu] + [""]
    (GOC / "docs" / "TONG_HOP_BENCHMARK_NHOM.md").write_text("\n".join(out), encoding="utf-8")
    print("Mảng còn thiếu:", ", ".join(thieu) or "không")


if __name__ == "__main__":
    main()
