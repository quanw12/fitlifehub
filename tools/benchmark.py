#!/usr/bin/env python3
"""Công cụ đo benchmark dùng chung cho cả nhóm (chỉ cần Python và sqlcmd).

Cách dùng:
  python tools/benchmark.py --nhan TRUOC --sql sql/05_truy_van_mang_quan.sql --ra sql/ket_qua/mang_quan
  python tools/benchmark.py --so-sanh sql/ket_qua/mang_quan

Mỗi truy vấn được chạy --lan lần, trước mỗi lần xóa buffer pool và plan cache
(đo cold cache). Số liệu đọc từ actual execution plan. Kết quả:
  <ra>/<NHAN>.csv              số đo từng truy vấn
  <ra>/plan/<NHAN>_<id>.sqlplan  mở bằng SSMS để chụp hình execution plan
  <ra>/SO_SANH.md              bảng so sánh TRUOC/SAU (khi dùng --so-sanh)
"""
import argparse
import csv
import re
import statistics
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

NS = {"p": "http://schemas.microsoft.com/sqlserver/2004/07/showplan"}
MO_DAU = "SET NOCOUNT ON;\nCHECKPOINT;\nDBCC DROPCLEANBUFFERS WITH NO_INFOMSGS;\nALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;\n"


def doc_truy_van(path):
    ds = []
    for khoi in re.split(r"^\s*GO\s*$", Path(path).read_text(encoding="utf-8-sig"), flags=re.M | re.I):
        m = re.search(r"^--@id\s+(\S+)\s*\|\s*(.*?)\s*\|\s*(.*)$", khoi, flags=re.M)
        if m:
            ds.append({"id": m[1], "tan_suat": m[2], "mo_ta": m[3], "sql": khoi[m.end():].strip()})
    if not ds:
        sys.exit("Không tìm thấy dòng --@id nào trong file truy vấn.")
    return ds


def chay_sqlcmd(server, db, sql):
    with tempfile.NamedTemporaryFile("w", suffix=".sql", delete=False, encoding="utf-8") as f:
        f.write(sql)
        ten = f.name
    try:
        kq = subprocess.run(
            ["sqlcmd", "-S", server, "-E", "-C", "-d", db, "-f", "65001", "-I", "-b", "-y", "0", "-i", ten],
            capture_output=True, timeout=1800,
        )
    finally:
        Path(ten).unlink(missing_ok=True)
    ra = kq.stdout.decode("utf-8", "replace")
    if kq.returncode != 0:
        sys.exit(f"Lỗi sqlcmd:\n{ra}\n{kq.stderr.decode('utf-8', 'replace')}")
    return ra


def tach_plan(ra):
    """Lấy showplan của câu truy vấn: plan cuối cùng trong kết quả."""
    plans = re.findall(r"<ShowPlanXML.*?</ShowPlanXML>", ra, flags=re.S)
    if not plans:
        sys.exit("Không đọc được actual plan từ sqlcmd.\n" + ra[:800])
    return plans[-1]


def phan_tich_plan(xml):
    root = ET.fromstring(xml)
    stmt = root.find(".//p:StmtSimple", NS)
    qp = stmt.find("p:QueryPlan", NS)
    tg = qp.find("p:QueryTimeStats", NS)
    doc, vat_ly = 0, 0
    for c in root.iter("{%s}RunTimeCountersPerThread" % NS["p"]):
        doc += int(c.get("ActualLogicalReads", 0))
        vat_ly += int(c.get("ActualPhysicalReads", 0)) + int(c.get("ActualReadAheads", 0))
    tb = {}
    for op in root.iter("{%s}RelOp" % NS["p"]):
        tb[op.get("PhysicalOp")] = tb.get(op.get("PhysicalOp"), 0) + 1
    so_dong = 0
    for op in root.iter("{%s}RelOp" % NS["p"]):  # toán tử trên cùng có số đo (Compute Scalar có thể không có)
        dem = op.findall("p:RunTimeInformation/p:RunTimeCountersPerThread", NS)
        if dem:
            so_dong = sum(int(c.get("ActualRows", 0)) for c in dem)
            break
    return {
        "elapsed_ms": int(tg.get("ElapsedTime")), "cpu_ms": int(tg.get("CpuTime")),
        "logical_reads": doc, "physical_reads": vat_ly, "so_dong": so_dong,
        "cost": float(stmt.get("StatementSubTreeCost")),
        "toan_tu": ", ".join(f"{k}×{v}" for k, v in sorted(tb.items(), key=lambda x: -x[1])),
    }


def do(args):
    ra_dir = Path(args.ra)
    (ra_dir / "plan").mkdir(parents=True, exist_ok=True)
    dong = []
    for q in doc_truy_van(args.sql):
        mau = []
        for _ in range(args.lan):
            xml = tach_plan(chay_sqlcmd(args.server, args.db, MO_DAU + "SET STATISTICS XML ON;\n" + q["sql"] + "\nGO\n"))
            mau.append(phan_tich_plan(xml))
        (ra_dir / "plan" / f"{args.nhan}_{q['id']}.sqlplan").write_text(xml, encoding="utf-16")
        cuoi = mau[-1]
        ket = {
            "id": q["id"], "tan_suat": q["tan_suat"], "mo_ta": q["mo_ta"],
            "elapsed_ms_trung_vi": int(statistics.median(m["elapsed_ms"] for m in mau)),
            "cpu_ms_trung_vi": int(statistics.median(m["cpu_ms"] for m in mau)),
            "elapsed_ms_min": min(m["elapsed_ms"] for m in mau),
            "elapsed_ms_max": max(m["elapsed_ms"] for m in mau),
            "logical_reads": cuoi["logical_reads"], "so_dong": cuoi["so_dong"],
            "cost": round(cuoi["cost"], 4), "toan_tu": cuoi["toan_tu"], "so_lan": args.lan,
        }
        dong.append(ket)
        print(f"{q['id']:8} {ket['elapsed_ms_trung_vi']:>7} ms  {ket['logical_reads']:>9} reads  {ket['so_dong']:>7} dòng  {ket['toan_tu'][:70]}", flush=True)
    with open(ra_dir / f"{args.nhan}.csv", "w", newline="", encoding="utf-8-sig") as f:
        w = csv.DictWriter(f, fieldnames=list(dong[0]))
        w.writeheader()
        w.writerows(dong)


def so_sanh(thu_muc):
    d = Path(thu_muc)
    def nap(n):
        with open(d / f"{n}.csv", encoding="utf-8-sig") as f:
            return {r["id"]: r for r in csv.DictReader(f)}
    a, b = nap("TRUOC"), nap("SAU")
    out = ["| Mã | Tần suất | Truy vấn | TRƯỚC ms | SAU ms | TRƯỚC reads | SAU reads | Giảm reads |",
           "|---|---|---|---:|---:|---:|---:|---:|"]
    for k, r in a.items():
        if k not in b:
            continue
        x, y = int(r["logical_reads"]), int(b[k]["logical_reads"])
        giam = f"{(x - y) * 100 / x:.1f}%" if x else "0%"
        out.append(f"| {k} | {r['tan_suat']} | {r['mo_ta']} | {r['elapsed_ms_trung_vi']} | {b[k]['elapsed_ms_trung_vi']} | {x:,} | {y:,} | {giam} |")
    (d / "SO_SANH.md").write_text("\n".join(out) + "\n", encoding="utf-8")
    print("\n".join(out))


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--server", default=r"localhost\SQLEXPRESS")
    ap.add_argument("--db", default="FitLifeHub")
    ap.add_argument("--sql")
    ap.add_argument("--nhan", choices=["TRUOC", "SAU"])
    ap.add_argument("--ra")
    ap.add_argument("--lan", type=int, default=5)
    ap.add_argument("--so-sanh", dest="so_sanh")
    a = ap.parse_args()
    if sys.stdout.encoding.lower() != "utf-8":
        sys.stdout.reconfigure(encoding="utf-8")
    if a.so_sanh:
        so_sanh(a.so_sanh)
    elif a.sql and a.nhan and a.ra:
        do(a)
    else:
        ap.error("cần --sql --nhan --ra, hoặc --so-sanh")
