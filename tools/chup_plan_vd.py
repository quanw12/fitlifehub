"""Chụp actual execution plan trước/sau cho VĐ1, VĐ3 (lấp đầy, doanh thu) và VĐ4.

Các câu truy vấn được copy nguyên văn từ tools/do_tong_ket.py. Script chỉ đọc CSDL,
trừ các bảng tạm # và thủ tục tạm #lap_day_before (không ghi vào bảng thật).

Kết quả:
  docs/nop/plan/<ten>.sqlplan   plan thực tế (XML, mở được bằng SSMS)
  docs/nop/plan/<ten>.png       ảnh cây plan
  docs/nop/KetQua_Plan_VD1_VD4.md   bảng số liệu

Cách chạy:
  python tools/chup_plan_vd.py --database FitLifeHub_PrPlan
"""

import argparse
import heapq
import itertools
import math
import re
from datetime import date
from pathlib import Path
from statistics import median
from time import perf_counter
import xml.etree.ElementTree as ET

import pyodbc
from PIL import Image, ImageDraw, ImageFont


ten_cot_plan = "Microsoft SQL Server 2005 XML Showplan"
thu_muc_font = Path("C:/Windows/Fonts")
mau_scan = (255, 224, 179)   # cam nhạt
mau_seek = (207, 232, 255)   # xanh nhạt
mau_khac = (235, 235, 235)   # xám nhạt

# ---- Truy vấn copy nguyên văn từ tools/do_tong_ket.py ----

sql_thanh_vien = """
            SELECT TOP(24) d.ma_hv,MIN(d.ma_cn)
            FROM dbo.dang_ky_goi d JOIN dbo.hoi_vien h ON h.ma_hv=d.ma_hv
            WHERE d.trang_thai='con_hieu_luc' AND h.trang_thai='hoat_dong'
              AND CONVERT(date,SYSDATETIME()) BETWEEN d.ngay_bat_dau AND d.ngay_het_han
              AND NOT EXISTS(SELECT 1 FROM dbo.check_in c WHERE c.ma_hv=d.ma_hv
                             AND c.ket_qua='hop_le' AND c.thoi_gian_ra IS NULL)
            GROUP BY d.ma_hv ORDER BY d.ma_hv
            """

# VĐ1: {hint} được thay bằng WITH (INDEX(0)) hoặc WITH (INDEX(ix_dk_check_in))
sql_quyen_vao = """
            SELECT CONVERT(int,CASE WHEN EXISTS (
                SELECT 1 FROM dbo.dang_ky_goi d {hint}
                WHERE d.ma_hv=? AND d.ma_cn=? AND d.trang_thai='con_hieu_luc'
                  AND CONVERT(date,SYSDATETIME()) BETWEEN d.ngay_bat_dau AND d.ngay_het_han
            ) THEN 1 ELSE 0 END)
            """

# VĐ3 lấp đầy: bảng đối chứng giống bố trí ban đầu, chỉ có clustered index theo thời gian
sql_tao_log_before = """SELECT ma_check_in,ma_cua,thoi_gian_vao,thoi_gian_ra,ket_qua
                    INTO #log_before FROM dbo.check_in;"""
sql_index_log_before = "CREATE CLUSTERED INDEX c ON #log_before(thoi_gian_vao,ma_check_in);"
sql_lap_day_truoc = "EXEC #lap_day_before 'CN01',?,?"
sql_lap_day_sau = "EXEC dbo.sp_lap_day 'CN01',?,?"

# VĐ3 doanh thu
sql_doanh_thu_truoc = """
            SELECT t.loai,SUM(t.tien),COUNT(DISTINCT h.ma_hd)
            FROM dbo.hoa_don h CROSS APPLY dbo.tvf_tien_dong_hoa_don(h.ma_hd) t
            WHERE h.trang_thai='da_thanh_toan' AND h.ma_cn='CN01' AND h.ngay_lap>=? AND h.ngay_lap<?
            GROUP BY t.loai ORDER BY t.loai
            """
sql_doanh_thu_sau = """
            SELECT loai_dich_vu,SUM(tong_doanh_thu),SUM(so_hoa_don)
            FROM dbo.doanh_thu_ngay WHERE ma_cn='CN01' AND ngay_doanh_thu>=? AND ngay_doanh_thu<?
            GROUP BY loai_dich_vu ORDER BY loai_dich_vu
            """

# VĐ4: hạng và điểm 500 hội viên
sql_tao_mau = "SELECT TOP(500) ma_hv INTO #mau FROM dbo.hoi_vien ORDER BY ma_hv"
sql_hang_truoc = """
            SELECT m.ma_hv,t.chi_tieu,p.diem,k.ma_hang FROM #mau m
            CROSS APPLY (SELECT COALESCE(SUM(tong_thanh_toan),0) chi_tieu FROM dbo.hoa_don
                WHERE ma_hv=m.ma_hv AND trang_thai='da_thanh_toan'
                  AND ngay_lap>DATEADD(MONTH,-12,CONVERT(date,SYSDATETIME()))
                  AND ngay_lap<=CONVERT(date,SYSDATETIME())) t
            CROSS APPLY (SELECT COALESCE(SUM(diem_thay_doi),0) diem FROM dbo.lich_su_diem WHERE ma_hv=m.ma_hv) p
            CROSS APPLY (SELECT TOP(1) ma_hang FROM dbo.hang_thanh_vien
                WHERE nguong_chi_tieu_tu<=t.chi_tieu ORDER BY nguong_chi_tieu_tu DESC) k
            ORDER BY m.ma_hv
            """
sql_hang_sau = """
            SELECT m.ma_hv,l.tong_chi_tieu_12t,l.diem_tich_luy,l.ma_hang FROM #mau m
            JOIN dbo.loyalty_hoi_vien l ON l.ma_hv=m.ma_hv ORDER BY m.ma_hv
            """


def rows(db, sql, *params):
    """Chạy câu lệnh và trả về tập dòng đầu tiên có dữ liệu (giống do_tong_ket.py)."""
    with db.cursor() as cursor:
        cursor.execute(sql, *params)
        while cursor.description is None:
            if not cursor.nextset():
                return []
        return [tuple(row) for row in cursor.fetchall()]


def tong_logical_reads(thong_bao):
    """Cộng mọi số 'logical reads' trong thông báo STATISTICS IO."""
    tong = 0
    for thong in thong_bao:
        van = thong[1] if isinstance(thong, tuple) else str(thong)
        for so in re.findall(r"logical reads (\d+)", van):
            tong += int(so)
    return tong


def chay_va_do(db, sql, params=()):
    """Chạy một lần với STATISTICS XML và STATISTICS IO bật.

    Trả về (danh sách XML plan thực tế, tổng logical reads, dòng dữ liệu, thông báo).
    Mọi tập kết quả đều được đọc hết, kể cả tập chứa XML plan.
    """
    rows(db, "SET STATISTICS XML ON;")
    rows(db, "SET STATISTICS IO ON;")
    xml_list = []
    du_lieu = None
    thong_bao = []
    with db.cursor() as cursor:
        cursor.execute(sql, *params)
        while True:
            if cursor.description is not None:
                if cursor.description[0][0] == ten_cot_plan:
                    xml_list.append("".join(str(dong[0]) for dong in cursor.fetchall()))
                else:
                    ket = [tuple(dong) for dong in cursor.fetchall()]
                    if du_lieu is None:
                        du_lieu = ket
            con_tiep = cursor.nextset()
            # pyodbc chỉ đưa thông báo STATISTICS IO sau mỗi lần nextset(), và xóa khi sang tập tiếp.
            # Chỉ lấy sau nextset() để tránh đếm trùng.
            thong_bao.extend(cursor.messages)
            if not con_tiep:
                break
    rows(db, "SET STATISTICS XML OFF;")
    rows(db, "SET STATISTICS IO OFF;")
    return xml_list, tong_logical_reads(thong_bao), du_lieu or [], thong_bao


def do_thoi_gian(db, truoc, sau, params, so_lan=5):
    """Đo thời gian mỗi cách 5 lần, xen kẽ (không bật STATISTICS). Trả về (trung vị trước, trung vị sau) ms."""
    a, b = [], []
    for _ in range(so_lan):
        for sql, luu in ((truoc, a), (sau, b)):
            bat_dau = perf_counter()
            rows(db, sql, *params)
            luu.append((perf_counter() - bat_dau) * 1000)
    return median(a), median(b)


# ---- Đọc XML plan ----

def ten_the(el):
    """Tên thẻ XML không có namespace."""
    return el.tag.rsplit("}", 1)[-1]


def relop_con(el):
    """Các RelOp gần nhất nằm bên dưới el (không đi qua RelOp khác)."""
    ket = []
    for con in el:
        if ten_the(con) == "RelOp":
            ket.append(con)
        else:
            ket.extend(relop_con(con))
    return ket


def mo_ta_doi_tuong(el):
    """Bảng.index của toán tử (lấy từ thẻ Object con, không đi vào toán tử con)."""
    obj = tim_object(el)
    if obj is None:
        return ""
    bang = (obj.get("Table") or "").strip("[]")
    chi_muc = (obj.get("Index") or "").strip("[]")
    if bang and chi_muc:
        return f"{bang}.{chi_muc}"
    return bang or chi_muc


def tim_object(el):
    for con in el:
        if ten_the(con) == "RelOp":
            continue
        if ten_the(con) == "Object":
            return con
        ket = tim_object(con)
        if ket is not None:
            return ket
    return None


def dong_thuc_te(el):
    """Tổng ActualRows của mọi luồng (None nếu plan không có thông tin thực tế)."""
    thong_tin = next((c for c in el if ten_the(c) == "RunTimeInformation"), None)
    if thong_tin is None:
        return None
    return sum(int(t.get("ActualRows") or 0) for t in thong_tin if ten_the(t) == "RunTimeCountersPerThread")


def dung_cay(el):
    """Chuyển một RelOp thành cây dict đệ quy."""
    return {
        "op": el.get("PhysicalOp", ""),
        "logic": el.get("LogicalOp", ""),
        "obj": mo_ta_doi_tuong(el),
        "rows_thuc": dong_thuc_te(el),
        "rows_ut": float(el.get("EstimateRows") or el.get("EstimatedRows") or 0),
        "cost_con": float(el.get("EstimatedTotalSubtreeCost") or 0),
        # RelOp không có EstimatedOperatorCost: chi phí toán tử = EstimateIO + EstimateCPU
        "cost_op": float(el.get("EstimateIO") or 0) + float(el.get("EstimateCPU") or 0),
        "con": [dung_cay(c) for c in relop_con(el)],
    }


def dem_nut(nut):
    return 1 + sum(dem_nut(c) for c in nut["con"])


def phang_nut(nut):
    ket = [nut]
    for con in nut["con"]:
        ket.extend(phang_nut(con))
    return ket


def rut_gon(goc, toi_da=40, sau_toi_da=8):
    """Nếu plan lớn hơn toi_da toán tử, giữ nhánh có chi phí con lớn nhất (sâu tối đa sau_toi_da).

    Trả về (cây đã rút gọn, số toán tử được giữ, tổng số toán tử).
    """
    tong = dem_nut(goc)
    if tong <= toi_da:
        return goc, tong, tong
    dem_day = itertools.count()
    hang = []
    giu = {id(goc)}

    def them_con(nut, do_sau):
        if do_sau + 1 > sau_toi_da:
            return
        for con in nut["con"]:
            heapq.heappush(hang, (-con["cost_con"], next(dem_day), con, do_sau + 1))

    them_con(goc, 0)
    while hang and len(giu) < toi_da:
        _, _, nut, do_sau = heapq.heappop(hang)
        giu.add(id(nut))
        them_con(nut, do_sau)

    def loc(nut):
        return {**nut, "con": [loc(c) for c in nut["con"] if id(c) in giu]}

    return loc(goc), len(giu), tong


def chon_plan_lon_nhat(xml_list):
    """Chọn XML có chi phí gốc lớn nhất trong các kết quả STATISTICS XML.

    Trả về (văn bản XML đã chọn, thẻ RelOp gốc của câu có chi phí lớn nhất trong XML đó,
    số kết quả XML có plan, số toán tử trong XML đó).
    """
    ung_vien = []
    for xml_text in xml_list:
        text = re.sub(r"^\s*<\?xml[^>]*\?>", "", xml_text.lstrip("\ufeff")).strip()
        if not text:
            continue
        goc_xml = ET.fromstring(text)
        goc_relop = []
        for el in goc_xml.iter():
            if ten_the(el) == "QueryPlan":
                goc_relop.extend(c for c in el if ten_the(c) == "RelOp")
        if not goc_relop:
            continue
        tong_relop = sum(1 for el in goc_xml.iter() if ten_the(el) == "RelOp")
        chi_phi = max(float(r.get("EstimatedTotalSubtreeCost") or 0) for r in goc_relop)
        ung_vien.append((chi_phi, tong_relop, text, goc_relop))
    if not ung_vien:
        raise RuntimeError("Không có plan thực tế nào trong kết quả STATISTICS XML.")
    ung_vien.sort(key=lambda u: (u[0], u[1]), reverse=True)
    _, tong_relop, text, goc_relop = ung_vien[0]
    goc_chon = max(goc_relop, key=lambda r: float(r.get("EstimatedTotalSubtreeCost") or 0))
    return text, goc_chon, len(xml_list), tong_relop


def ghi_sqlplan(duong_dan, text):
    duong_dan.write_text('<?xml version="1.0" encoding="utf-8"?>\n' + text + "\n", encoding="utf-8")


def toan_tu_chinh(cay):
    """Toán tử có EstimatedOperatorCost lớn nhất, kèm tỷ lệ trên tổng chi phí toán tử."""
    nut_all = phang_nut(cay)
    tong_op = sum(n["cost_op"] for n in nut_all) or 1.0
    nut = max(nut_all, key=lambda n: n["cost_op"])
    nhan = f"{nut['op']} ({nut['obj']})" if nut["obj"] else nut["op"]
    return f"{nhan}, {100 * nut['cost_op'] / tong_op:.0f}% chi phí toán tử"


# ---- Vẽ cây plan ----

def tai_font(co, dam=False):
    ten = "segoeuib.ttf" if dam else "segoeui.ttf"
    try:
        return ImageFont.truetype(str(thu_muc_font / ten), co)
    except OSError:
        return ImageFont.truetype(str(thu_muc_font / "segoeui.ttf"), co)


def dinh_dang(so):
    if so is None:
        return "—"
    return f"{so:,.0f}"


def cat_dong(van, font, rong):
    """Ngắt dòng theo độ rộng pixel; từ quá dài được cắt theo ký tự."""
    ket = []
    for doan in str(van).split("\n"):
        dong = ""
        for tu in doan.split():
            while font.getlength(tu) > rong:
                cat = len(tu)
                while cat > 1 and font.getlength(tu[:cat]) > rong:
                    cat -= 1
                if dong:
                    ket.append(dong)
                    dong = ""
                ket.append(tu[:cat])
                tu = tu[cat:]
            thu = f"{dong} {tu}".strip()
            if dong and font.getlength(thu) > rong:
                ket.append(dong)
                dong = tu
            else:
                dong = thu
        ket.append(dong)
    return ket


def xep_toa_do(nut, do_sau, bien):
    nut["do_sau"] = do_sau
    if not nut["con"]:
        nut["hang"] = bien["hang"]
        bien["hang"] += 1
        return
    for con in nut["con"]:
        xep_toa_do(con, do_sau + 1, bien)
    nut["hang"] = (nut["con"][0]["hang"] + nut["con"][-1]["hang"]) / 2


def ve_anh(goc, cost_goc, tieu_de, dong_phu, duong_dan):
    """Vẽ cây plan kiểu SSMS: gốc bên trái, toán tử con bên phải."""
    xep_toa_do(goc, 0, {"hang": 0})
    cac = phang_nut(goc)
    cot = max(n["do_sau"] for n in cac) + 1
    le = 30
    gap_h = 50 if cot > 6 else 70
    gap_v = 22
    box_w = max(170, min(280, (2400 - 2 * le - (cot - 1) * gap_h) // cot))
    f_tieu = tai_font(22, True)
    f_phu = tai_font(15)
    f_ten = tai_font(15, True)
    f_ct = tai_font(13)

    for n in cac:
        n["pct"] = 100 * n["cost_con"] / cost_goc if cost_goc > 0 else 0.0
        n["ds_ten"] = cat_dong(n["op"] or "?", f_ten, box_w - 18)
        n["ds_ct"] = (
            cat_dong("Đối tượng: " + (n["obj"] or "—"), f_ct, box_w - 18)
            + cat_dong(f"Dòng: thực tế {dinh_dang(n['rows_thuc'])} / ước lượng {dinh_dang(n['rows_ut'])}",
                       f_ct, box_w - 18)
            + cat_dong(f"Chi phí con: {n['pct']:.1f}% của gốc", f_ct, box_w - 18)
        )
        n["cao"] = 16 + 19 * len(n["ds_ten"]) + 17 * len(n["ds_ct"])
    box_h = max(n["cao"] for n in cac)

    hang_cuoi = max(n["hang"] for n in cac)
    top = 72 + 20 * len(dong_phu)
    chieu_rong = int(2 * le + cot * box_w + (cot - 1) * gap_h)
    chieu_cao = int(top + hang_cuoi * (box_h + gap_v) + box_h + 90)
    anh = Image.new("RGB", (chieu_rong, chieu_cao), "white")
    ve = ImageDraw.Draw(anh)
    ve.text((le, 18), tieu_de, font=f_tieu, fill=(20, 20, 20))
    for i, dong in enumerate(dong_phu):
        ve.text((le, 56 + 20 * i), dong, font=f_phu, fill=(70, 70, 70))

    def toa_do(nut):
        return le + nut["do_sau"] * (box_w + gap_h), top + nut["hang"] * (box_h + gap_v)

    # Đường nối trước, hộp sau để hộp đè lên đường
    for n in cac:
        for con in n["con"]:
            xp, yp = toa_do(n)
            xc, yc = toa_do(con)
            px = xp + box_w
            py = yp + box_h / 2
            cy = yc + box_h / 2
            xm = px + gap_h / 2
            so_dong = con["rows_thuc"] if con["rows_thuc"] is not None else con["rows_ut"]
            do_day = max(1, min(10, round(1 + 1.5 * math.log10(so_dong + 1))))
            ve.line([(xc, cy), (xm, cy), (xm, py), (px, py)], fill=(90, 90, 90), width=int(do_day))
            ve.polygon([(px, py), (px + 12, py - 6), (px + 12, py + 6)], fill=(90, 90, 90))

    for n in cac:
        x, y = toa_do(n)
        if "Scan" in n["op"]:
            fill = mau_scan
        elif "Seek" in n["op"]:
            fill = mau_seek
        else:
            fill = mau_khac
        ve.rounded_rectangle([x, y, x + box_w, y + box_h], radius=8, fill=fill, outline=(70, 70, 70), width=1)
        cy = y + 8
        for dong in n["ds_ten"]:
            ve.text((x + 9, cy), dong, font=f_ten, fill=(10, 10, 10))
            cy += 19
        for dong in n["ds_ct"]:
            ve.text((x + 9, cy), dong, font=f_ct, fill=(30, 30, 30))
            cy += 17

    y_chu = top + hang_cuoi * (box_h + gap_v) + box_h + 30
    x_chu = le
    for mau, nhan in ((mau_scan, "Scan"), (mau_seek, "Seek"), (mau_khac, "Toán tử khác")):
        ve.rectangle([x_chu, y_chu, x_chu + 18, y_chu + 14], fill=mau, outline=(90, 90, 90))
        ve.text((x_chu + 26, y_chu - 2), nhan, font=f_phu, fill=(40, 40, 40))
        x_chu += 150
    ve.text((le, y_chu + 26),
            "Mũi tên: dòng dữ liệu từ toán tử con về toán tử cha (gốc bên trái). "
            "Độ dày đường ~ log10(số dòng). Chi phí % tính trên chi phí gốc của plan.",
            font=f_ct, fill=(70, 70, 70))
    anh.save(duong_dan, optimize=True)


def xu_ly_mot_ben(thu_muc, ten_file, xml_list, ma, ten, nhan_ben, ms, reads):
    """Ghi .sqlplan và .png cho một phía (TRƯỚC hoặc SAU). Trả về thông tin cho báo cáo."""
    text, goc_xml, so_xml, tong_relop = chon_plan_lon_nhat(xml_list)
    ghi_sqlplan(thu_muc / f"{ten_file}.sqlplan", text)
    cay_day_du = dung_cay(goc_xml)
    cay, giu, tong = rut_gon(cay_day_du)
    cost_goc = cay_day_du["cost_con"]
    dong_phu = [
        f"Trung vị 5 lần chạy: {ms:.2f} ms   |   Logical reads (STATISTICS IO): {reads:,}   |   "
        f"Chi phí gốc ước lượng: {cost_goc:.4f}",
        f"Plan: {so_xml} kết quả STATISTICS XML có plan, chọn plan có chi phí gốc lớn nhất "
        f"({tong_relop} toán tử trong plan đó).",
    ]
    if giu < tong:
        dong_phu.append(f"Đã rút gọn: hiển thị {giu}/{tong} toán tử (nhánh có chi phí con lớn nhất, sâu tối đa 8).")
    ve_anh(cay, cost_goc, f"{ma} · {ten} — {nhan_ben}", dong_phu, thu_muc / f"{ten_file}.png")
    return {
        "toan_tu": toan_tu_chinh(cay_day_du),
        "so_xml": so_xml,
        "tong": tong,
        "giu": giu,
        "cost": cost_goc,
    }


def ghi_bao_cao(duong_dan, ket_qua, dem_bang, ten_db, server):
    dong = [
        "# Kết quả actual execution plan: VĐ1, VĐ3 (lấp đầy, doanh thu), VĐ4",
        "",
        f"CSDL: `{ten_db}` trên `{server}` (Windows auth, chỉ đọc; bảng tạm `#` là đối chứng).",
        "",
        "Phương pháp: một lần khởi động nóng; một lần chạy có `SET STATISTICS XML ON` và "
        "`SET STATISTICS IO ON` để lấy plan thực tế và logical reads (tổng mọi bảng/bảng tạm trong lần chạy); "
        "sau đó 5 lần đo xen kẽ, không bật STATISTICS, lấy trung vị (ms). Cache nóng.",
        "",
        "| Mã | Truy vấn | Trước ms | Sau ms | Trước reads | Sau reads | Toán tử chính trước | Toán tử chính sau |",
        "|---|---|---:|---:|---:|---:|---|---|",
    ]
    for kq in ket_qua:
        dong.append(
            f"| {kq['ma']} | {kq['ten']} | {kq['truoc_ms']:.2f} | {kq['sau_ms']:.2f} | "
            f"{kq['truoc_reads']:,} | {kq['sau_reads']:,} | {kq['truoc_toan_tu']} | {kq['sau_toan_tu']} |"
        )
    dong += ["", "Số dòng bảng liên quan (COUNT từ CSDL):", "", "| Bảng | Số dòng |", "|---|---:|"]
    for bang, so in dem_bang:
        dong.append(f"| {bang} | {so:,} |")
    dong += ["", "File plan:", ""]
    for kq in ket_qua:
        for ben in ("truoc", "sau"):
            dong.append(f"- `{kq['stem']}_{ben}.sqlplan` / `.png`: {kq[ben + '_ghi_chu']}")
    dong.append("")
    duong_dan.write_text("\n".join(dong), encoding="utf-8")


def chay(args):
    goc = Path(__file__).resolve().parents[1]
    thu_muc = goc / "docs" / "nop" / "plan"
    thu_muc.mkdir(parents=True, exist_ok=True)
    ket_noi = (
        "DRIVER={ODBC Driver 18 for SQL Server};"
        f"SERVER={args.server};DATABASE={args.database};"
        "Trusted_Connection=yes;TrustServerCertificate=yes;"
    )
    a, b = date(2026, 10, 1), date(2026, 11, 1)
    ket_qua = []
    dem_bang = []
    with pyodbc.connect(ket_noi, autocommit=True, timeout=10) as db:
        db.timeout = 120
        thanh_vien = rows(db, sql_thanh_vien)
        assert len(thanh_vien) == 24, "Cần 24 hội viên đủ điều kiện"
        hv_dau = thanh_vien[0]

        # Bảng tạm và thủ tục tạm cho VĐ3 lấp đầy (y như do_tong_ket.py)
        rows(db, sql_tao_log_before)
        rows(db, sql_index_log_before)
        m1 = (goc / "sql/10_m1_hoi_vien.sql").read_text(encoding="utf-8")
        dinh_nghia = re.search(r"^CREATE OR ALTER PROCEDURE dbo\.sp_lap_day\b(.*?)^GO\b", m1, re.M | re.S)[1]
        rows(db, "CREATE PROCEDURE #lap_day_before" + dinh_nghia.replace("FROM dbo.check_in i", "FROM #log_before i"))
        # Bảng tạm cho VĐ4 (y như do_tong_ket.py)
        rows(db, sql_tao_mau)

        muc_list = [
            {
                "ma": "VĐ1", "stem": "VD1", "ten": "Đọc quyền vào (WITH INDEX(0) vs ix_dk_check_in)",
                "truoc": sql_quyen_vao.format(hint="WITH (INDEX(0))"),
                "sau": sql_quyen_vao.format(hint="WITH (INDEX(ix_dk_check_in))"),
                "params": hv_dau,
            },
            {
                "ma": "VĐ3-LĐ", "stem": "VD3_lap_day", "ten": "Lấp đầy CN01 tháng 10",
                "truoc": sql_lap_day_truoc, "sau": sql_lap_day_sau, "params": (a, b),
            },
            {
                "ma": "VĐ3-DT", "stem": "VD3_doanh_thu", "ten": "Doanh thu CN01 tháng 10",
                "truoc": sql_doanh_thu_truoc, "sau": sql_doanh_thu_sau, "params": (a, b),
            },
            {
                "ma": "VĐ4", "stem": "VD4", "ten": "Hạng và điểm 500 hội viên",
                "truoc": sql_hang_truoc, "sau": sql_hang_sau, "params": (),
            },
        ]

        for muc in muc_list:
            truoc, sau, params = muc["truoc"], muc["sau"], muc["params"]
            ket_mong_doi = rows(db, truoc, *params)
            assert ket_mong_doi == rows(db, sau, *params), f"Kết quả khác nhau ở {muc['ma']}"
            # Khởi động nóng 1 lần
            rows(db, truoc, *params)
            rows(db, sau, *params)
            # Lần chạy có STATISTICS XML + IO
            xml_t, reads_t, dl_t, msg_t = chay_va_do(db, truoc, params)
            xml_s, reads_s, dl_s, msg_s = chay_va_do(db, sau, params)
            assert dl_t == ket_mong_doi and dl_s == ket_mong_doi, f"Dữ liệu lệch khi bật STATISTICS ở {muc['ma']}"
            print(f"{muc['ma']}: {len(msg_t)} thông báo IO/trước, {len(msg_s)} thông báo IO/sau; "
                  f"{len(xml_t)} XML trước, {len(xml_s)} XML sau")
            # Đo thời gian, không bật STATISTICS
            ms_t, ms_s = do_thoi_gian(db, truoc, sau, params)
            print(f"{muc['ma']}: trung vị trước {ms_t:.2f} ms, sau {ms_s:.2f} ms; "
                  f"logical reads trước {reads_t:,}, sau {reads_s:,}")

            thong_tin_t = xu_ly_mot_ben(thu_muc, f"{muc['stem']}_truoc", xml_t, muc["ma"], muc["ten"],
                                        "TRƯỚC", ms_t, reads_t)
            thong_tin_s = xu_ly_mot_ben(thu_muc, f"{muc['stem']}_sau", xml_s, muc["ma"], muc["ten"],
                                        "SAU", ms_s, reads_s)
            ket_qua.append({
                "ma": muc["ma"], "stem": muc["stem"], "ten": muc["ten"],
                "truoc_ms": ms_t, "sau_ms": ms_s,
                "truoc_reads": reads_t, "sau_reads": reads_s,
                "truoc_toan_tu": thong_tin_t["toan_tu"], "sau_toan_tu": thong_tin_s["toan_tu"],
                "truoc_ghi_chu": (f"{thong_tin_t['so_xml']} XML plan, toán tử {thong_tin_t['tong']}"
                                  + (f", rút gọn còn {thong_tin_t['giu']}" if thong_tin_t['giu'] < thong_tin_t['tong'] else "")),
                "sau_ghi_chu": (f"{thong_tin_s['so_xml']} XML plan, toán tử {thong_tin_s['tong']}"
                                + (f", rút gọn còn {thong_tin_s['giu']}" if thong_tin_s['giu'] < thong_tin_s['tong'] else "")),
            })

        for ten_bang in ("check_in", "dang_ky_goi", "hoi_vien", "hoa_don", "lich_su_diem",
                         "hang_thanh_vien", "loyalty_hoi_vien", "doanh_thu_ngay"):
            dem_bang.append((ten_bang, rows(db, f"SELECT COUNT_BIG(*) FROM dbo.{ten_bang}")[0][0]))

    ghi_bao_cao(goc / "docs" / "nop" / "KetQua_Plan_VD1_VD4.md", ket_qua, dem_bang, args.database, args.server)
    print()
    for kq in ket_qua:
        print(f"{kq['ma']} | {kq['ten']} | trước {kq['truoc_ms']:.2f} ms | sau {kq['sau_ms']:.2f} ms | "
              f"reads {kq['truoc_reads']:,} -> {kq['sau_reads']:,}")
        print(f"   trước: {kq['truoc_toan_tu']}")
        print(f"   sau:   {kq['sau_toan_tu']}")
    for bang, so in dem_bang:
        print(f"{bang}: {so:,}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--server", default=r"localhost\SQLEXPRESS")
    parser.add_argument("--database", required=True)
    args = parser.parse_args()
    if not args.database.startswith("FitLifeHub_") or not args.database.replace("_", "").isalnum():
        parser.error("Chỉ đo trên CSDL kiểm thử có tiền tố FitLifeHub_.")
    chay(args)
