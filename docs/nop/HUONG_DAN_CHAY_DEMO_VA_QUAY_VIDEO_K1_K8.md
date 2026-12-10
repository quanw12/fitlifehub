# Hướng dẫn Chạy Demo Web App, Chụp Ảnh Minh chứng & Quay Video 3–5 Phút (K1 – K8)

**Phụ trách:** Ngô Văn Phong (`24127487` — Người 2, Việc 1)  
**Áp dụng cho:** Máy Windows có cài `SQL Server 2025 Express`, `sqlcmd`, `.NET 8/9 SDK` và `Python 3` (kèm `pyodbc`).

---

## 1. Khởi tạo CSDL & Chạy Web App (2 phút)

Mở **PowerShell** tại thư mục gốc repo `fitlifehub`:

```powershell
# 1. Dựng CSDL demo (thêm -Nho nếu muốn khởi tạo nhanh trong ~15 giây để quay giao diện;
#    bỏ -Nho nếu muốn dữ liệu đầy đủ >= 70.000 dòng cho báo cáo Tháng 10 ở K6)
.\tools\khoi_tao.ps1 -Database FitLifeHub_Demo

# 2. Lấy sẵn 3 mã nhân sự hợp lệ đang trực tại CN01 để copy-paste khi quay video (không bao giờ sợ gõ nhầm mã!)
sqlcmd -S localhost\SQLEXPRESS -d FitLifeHub_Demo -E -C -Q @"
SET NOCOUNT ON;
SELECT TOP 1 N'Lễ tân CN01 (Lập HĐ / Đặt hộ PT)' AS VaiTro, l.ma_nv
FROM dbo.lich_su_cong_tac l JOIN dbo.nhan_vien n ON n.ma_nv=l.ma_nv
WHERE l.ma_cn='CN01' AND l.chuc_vu='le_tan' AND n.trang_thai='dang_lam' AND l.den_ngay IS NULL ORDER BY l.ma_nv;

SELECT TOP 1 N'HLV CN01 (Mở khung / Dạy PT)' AS VaiTro, l.ma_nv
FROM dbo.lich_su_cong_tac l JOIN dbo.hlv h ON h.ma_nv=l.ma_nv JOIN dbo.nhan_vien n ON n.ma_nv=l.ma_nv
WHERE l.ma_cn='CN01' AND l.chuc_vu='hlv' AND n.trang_thai='dang_lam' AND l.den_ngay IS NULL ORDER BY l.ma_nv;

SELECT TOP 1 N'HLV từng điều chuyển (Demo K7)' AS VaiTro, ma_nv
FROM dbo.lich_su_cong_tac WHERE chuc_vu='hlv' AND loai_thay_doi='dieu_chuyen' ORDER BY tu_ngay DESC;
"@

# 3. Chạy Web App tại cổng 5199
$env:ConnectionStrings__FitLifeHub = 'Server=localhost\SQLEXPRESS;Database=FitLifeHub_Demo;Trusted_Connection=True;TrustServerCertificate=True'
dotnet run --project app/FitLifeHub.App --urls http://127.0.0.1:5199
```

Mở trình duyệt tại **`http://127.0.0.1:5199`** (đặt zoom `100%`, độ phân giải cửa sổ `1440×900` hoặc Full HD `1920×1080` để chữ trên ảnh chụp vào Word/Slide rõ nét nhất).

> **Bộ minh chứng đã chụp sẵn:** Toàn bộ 17 ảnh giao diện & kết quả chạy đồng thời K1–K8 đã được lưu tại `docs/nop/anh_demo_k1_k8/`, kèm video ghi màn hình phiên trình duyệt thực tế tại `docs/nop/FitLifeHub_Demo_K1_K8_AutoRecording.mp4`.

---

## 2. Thao tác Từng Bước & Danh sách Ảnh Minh chứng thực tế (`docs/nop/anh_demo_k1_k8/`)

Giả sử câu lệnh `sqlcmd` ở bước 1 trả ra:
- Mã Lễ tân `CN01`: `<MA_LE_TAN>` (ví dụ `NV0063`)
- Mã HLV `CN01`: `<MA_HLV>` (ví dụ `NV0001`)
- Mã HLV có điều chuyển: `<MA_HLV_DC>` (ví dụ `NV0003`)

### K1 · Hội viên mới mua gói PT & sản phẩm trên cùng hóa đơn hỗn hợp
1. Vào menu **Hội viên và cổng** (`/HoiVien`), cuộn xuống mục **Đăng ký hội viên**:
   - Họ tên: `Nguyễn Minh Khôi` · Điện thoại: `0918889901` · CCCD: `079204889901` · Ngày sinh: `2002-05-15` · Giới tính: `Nam` → bấm **Tạo hội viên**.
   - Ghi lại **Mã hội viên mới** trên thông báo xanh (ví dụ `HV...`, gọi là `<MA_HV>`) → **Chụp ảnh `K1_01_TaoHoiVien.png`**.
2. Vào menu **Hóa đơn** (`/HoaDon`), mục **Lập hóa đơn**:
   - Mã hội viên: `<MA_HV>` · Chi nhánh: `CN01` · Mã nhân viên: `<MA_LE_TAN>` · Giảm giá: `0`.
   - Dòng 1: Chọn `Gói` · Mã: `GOI06` · Số lượng: `1`.
   - Bấm **Thêm dòng** → Dòng 2: Chọn `Sản phẩm` · Mã: `SP001` · Số lượng: `1` → bấm **Lập hóa đơn**.
   - Trang hiện chi tiết hóa đơn `<MA_HD>` với 2 loại dòng tách riêng (`goi` và `san_pham`), trạng thái `chua_thanh_toan` (tồn kho `SP001` tại `CN01` đã được giữ ngay!) → **Chụp ảnh `K1_02_HoaDonHonHop.png`**.

### K5 (kết hợp kích hoạt K1) · Thanh toán 2 đợt, chống lặp mã giao dịch & xét hạng Loyalty
3. Ngay tại màn hình chi tiết hóa đơn `<MA_HD>`:
   - Nhìn cột `tong_thanh_toan` (ví dụ `6.650.000`).
   - Đợt 1: Nhập Số tiền `2000000` · Hình thức: `VNPay` · Mã tham chiếu: `VNP-DEMO-001` → bấm **Ghi thanh toán**.
   - Thử lặp lại y hệt (`2000000`, `VNPay`, `VNP-DEMO-001`) → bấm **Ghi thanh toán**: hệ thống nhận diện giao dịch lặp, **không cộng đúp tiền**!
   - Đợt 2: Nhập phần tiền còn lại (ví dụ `4650000`) · Hình thức: `Tiền mặt` · để trống mã tham chiếu → bấm **Ghi thanh toán**.
   - Hóa đơn chuyển sang `da_thanh_toan` → **Chụp ảnh `K5_03_ThanhToanVaChongLap.png`**.
4. Bấm link **Doanh thu và hạng thành viên** (`/HoaDon/BaoCao`), chọn `CN01`, ngày hôm nay, nhập `<MA_HV>` → bấm **Xem**: thấy điểm tích lũy & hạng hội viên đã cập nhật tức thì mà không cần quét lại 12 tháng hóa đơn → **Chụp ảnh `K5_04_HangVaDiemLoyalty.png`**.

### K2 · Check-in giờ cao điểm đúng / sai chi nhánh
5. Quay lại **Hội viên và cổng** (`/HoiVien`), nhập `<MA_HV>` bấm **Tra cứu** để thấy gói `GOI06` (`con_hieu_luc`, `12` buổi PT tại `CN01`), ghi lại `<MA_DK>`.
6. Ở mục **Quét tại cửa**:
   - Chọn cửa `Cổng QR FitLife Thủ Đức` (`QR-CN02`) → bấm **Ghi lượt vào**: báo kết quả **`tu_choi`** (do gói mua ở `CN01`, vẫn lưu log kiểm toán) → **Chụp ảnh `K2_05_CheckInSaiChiNhanh.png`**.
   - Chờ 2 giây, đổi sang `Cổng QR FitLife Quận 1` (`QR-CN01`) → bấm **Ghi lượt vào**: báo kết quả **`hop_le`** (`K2_06a_CheckInVaoCN01.png`). Bấm tiếp **Ghi lượt ra** tại `QR-CN01` để đóng lượt (`K2_06_CheckInHopLeCN01.png`).

### K3 · Mở khung PT, đặt lịch đồng thời chống Overbooking & hủy mở lại slot
7. Vào menu **Lịch PT** (`/LichPt`):
   - Ở mục **Mở hoặc khóa khung của HLV**: Mã HLV `<MA_HLV>`, Chi nhánh `CN01`, Ngày: *chọn ngày mai*, Giờ bắt đầu: `10:00` → bấm **Mở khung**.
   - Trên thanh **Tra cứu** đầu trang: chọn `CN01`, Ngày hẹn = *ngày mai*, Mã hội viên `<MA_HV>` → bấm **Tra cứu**: thấy `<MA_KHUNG>` xuất hiện ở bảng **Khung còn trống** và `<MA_DK>` xuất hiện ở bảng **Gói PT của hội viên** → **Chụp ảnh `K3_07_KhungTrongVaGoiKhaDung.png`**.
8. Ở mục **Đặt lịch**: nhập `<MA_HV>`, `<MA_DK>`, `<MA_KHUNG>`, Mã lễ tân `<MA_LE_TAN>` → bấm **Đặt lịch** (báo `Đã đặt lịch.`).
   - *(Lưu ý nhỏ trên UI: sau khi bấm POST, chọn lại `CN01` + ngày mai + `<MA_HV>` rồi bấm **Tra cứu** để thấy khung `10:00` đã biến mất khỏi bảng Khung còn trống và `so_lich_dang_giu = 1` → ảnh **`K3_08_DatLichThanhCong.png`**)*.
   - Mở PowerShell chạy kiểm chứng 2 phiên tranh cùng 1 khung đồng thời:
     ```powershell
     python tools/kiem_thu_lien_mang.py --database FitLifeHub_Demo
     ```
     Chụp cửa sổ kết quả dòng `ĐẠT M2 · Sai chi nhánh bị chặn, đặt đồng thời chỉ một người thắng, hủy giải phóng khung` → **Ảnh `K3_K8_Terminal_Concurrency.png`**.

### K4 · Ghi nhận kết quả buổi PT & Đánh giá 1–5 sao đúng hội viên
9. Để không phải chờ tới ngày mai mới ghi được kết quả trên UI, tạo nhanh 1 lịch hẹn lúc `08:00` sáng nay (hoặc hôm qua) cho `<MA_HV>` bằng 1 lệnh `sqlcmd` ngắn:
   ```powershell
   sqlcmd -S localhost\SQLEXPRESS -d FitLifeHub_Demo -E -C -Q @"
   DECLARE @ngay DATE = DATEADD(DAY,-1,CONVERT(DATE,SYSDATETIME()));
   UPDATE dbo.dang_ky_goi SET ngay_bat_dau=@ngay WHERE ma_dk='<MA_DK>';
   INSERT dbo.khung_pt(ma_nv,ma_cn,ngay,gio_bat_dau) VALUES ('<MA_HLV>','CN01',@ngay,'08:00');
   DECLARE @k INT = SCOPE_IDENTITY();
   INSERT dbo.lich_hen_pt(ma_lich,ma_dk,ma_cn,ma_nv,ngay_hen,gio_bat_dau,trang_thai,ma_khung)
   VALUES ('LHDEMO01','<MA_DK>','CN01','<MA_HLV>',@ngay,'08:00','da_dat',@k);
   "@
   ```
10. Trên trang **Lịch PT** (`/LichPt?maHv=<MA_HV>`):
    - Mục **Ghi kết quả**: Mã lịch `LHDEMO01`, Mã HLV `<MA_HLV>`, Bắt đầu thực tế: *08:00 hôm qua*, Kết thúc thực tế: *09:00 hôm qua*, Kết quả: `Hoàn thành` → bấm **Lưu kết quả** (`so_buoi_pt_con_lai` giảm từ `12` xuống `11`; ảnh K4 chụp với hội viên HV002514, gói PT 30 buổi).
    - Mục **Đánh giá lần hẹn**: Mã lịch `LHDEMO01`, Mã hội viên `<MA_HV>`, Điểm `5`, Nhận xét `HLV hướng dẫn kỹ thuật rất sát sao` → bấm **Ghi đánh giá** → thấy cột `diem = 5` trên bảng lịch sử (nếu bấm gửi lần 2 hoặc nhập mã HV khác sẽ báo lỗi chặn ngay!) → **Chụp ảnh `K4_09_KetQuaVaDanhGiaPT.png`**.

### K6 · Báo cáo định kỳ Lấp đầy theo giờ & Doanh thu tháng (VĐ3)
11. Vào **Hội viên và cổng** → bấm **Báo cáo lấp đầy theo giờ** (`/HoiVien/LapDay`), chọn `CN01`, Từ ngày `2026-10-01`, Đến trước ngày `2026-10-08` → bấm **Xem** → **Chụp ảnh `K6_10_BaoCaoLapDayGio.png`**.
    *(Có thể mở song song `/HoaDon/BaoCao` chọn `CN01`, ngày `2026-10-15` để thấy tổng doanh thu tháng 10 đọc tức thì < 1 ms từ `doanh_thu_ngay`)*.

### K7 · Điều chuyển HLV & Tính hoa hồng theo lịch sử công tác (VĐ5)
12. Vào menu **Điều chuyển** (`/NhanSu/LichSu?maNv=<MA_HLV_DC>`) để thấy các giai đoạn `[tu_ngay, den_ngay)` không chồng nhau (`K7_11b_LichSuDieuChuyen.png`), sau đó mở **Dashboard (M4)** (`/Dashboard?thang=2026-06-01`) để thấy bảng **Hoa hồng PT theo chi nhánh công tác tại ngày dạy** (tách riêng số buổi của cùng 1 HLV ở 2 chi nhánh trước và sau điều chuyển) cùng bảng **Đối soát buổi dạy lệch chi nhánh** → **Ảnh `K7_11_DashboardHoaHongVD5.png`**.

### K8 · Bán lẻ đồng thời món hàng cuối cùng & Hoàn hủy nguyên tử
13. Mở **Git Bash** tại thư mục repo và chạy kịch bản 2 quầy cùng bán sản phẩm tồn kho cuối cùng (10 vòng lặp):
    ```bash
    FITLIFE_DB=FitLifeHub_Demo bash tools/test_ban_dong_thoi.sh
    ```
    Màn hình in `10/10 vòng` đúng 1 quầy thành công, tồn kho = `0`, không âm kho (`K3_K8_Terminal_Concurrency.png`), kết hợp kiểm tra số lượng tồn kho & cảnh báo nhập hàng tại `/TonKho?maCn=CN01` → **Ảnh `K8_12_TonKhoCN01.png`**.

---

## 3. Kịch bản Lời dẫn Quay Video Demo (Đúng 4 phút — Gọn, Mượt, Phòng ngừa lỗi máy)

Dùng **OBS Studio** hoặc **Windows Snipping Tool / Xbox Game Bar (`Win + G`)**, mở sẵn 4 tab trình duyệt + 1 cửa sổ Terminal cỡ chữ 16pt:

- **`0:00 – 0:25` (Mở đầu & K1 – Mua gói + Sản phẩm):**
  > *"Xin chào cô, nhóm Clean4rchitecture (ADB.24C03.09) xin trình diễn chuỗi 8 kịch bản tích hợp K1–K8 trên ứng dụng FitLife Hub. Đầu tiên ở K1, em tạo hội viên mới Nguyễn Minh Khôi và lập một hóa đơn hỗn hợp tại CN01 gồm gói PT 1-1 GOI06 và sản phẩm SP001. Ngay khi lập hóa đơn, hai loại dòng được chuyên biệt hóa rõ ràng và hệ thống giữ ngay 1 đơn vị tồn kho SP001 tại CN01."*
- **`0:25 – 1:05` (K5 – Thanh toán chống lặp & Xét hạng VĐ4):**
  > *"Tiếp theo ở K5, em thanh toán đợt 1 qua VNPay với mã tham chiếu ngoài, thử gửi lặp lại cùng mã giao dịch hệ thống giữ nguyên tổng đã thu không cộng đúp. Khi thu đủ đợt 2, hóa đơn tự động kích hoạt đăng ký gói PT, đồng thời cập nhật tức thì điểm thưởng, hạng thành viên ở bảng tích lũy loyalty_hoi_vien và cộng doanh thu vào doanh_thu_ngay mà không cần quét lại 12 tháng hóa đơn."*
- **`1:05 – 1:40` (K2 – Check-in < 50 ms VĐ1):**
  > *"Sang K2, hội viên mang gói mua ở CN01 quét thử tại cổng QR-CN02: hệ thống từ chối quyền vào nhưng vẫn ghi nhận nhật ký kiểm toán. Khi quét tại đúng cổng QR-CN01, nhờ chỉ mục phủ ix_dk_check_in và chỉ mục lọc lượt mở, giao dịch xác thực và ghi log hoàn tất trung bình chỉ 4,4 ms — sâu dưới ngưỡng 50 ms của đề."*
- **`1:40 – 2:35` (K3 & K4 – Đặt lịch PT đồng thời VĐ2, Kết quả & Đánh giá):**
  > *"Ở phân hệ M2 cho K3 và K4, em mở khung 10:00 cho HLV tại CN01. Màn hình đặt lịch chỉ liệt kê gói PT đúng chi nhánh và còn lượt giữ chỗ khả dụng. Sau khi lễ tân CN01 đặt lịch thành công, khi chạy kiểm thử 2 kết nối tranh chấp đồng thời trên cùng 1 khung, nhờ khóa giao dịch có thứ tự và filtered unique index ux_lich_hen_pt_slot, chỉ đúng 1 hội viên đặt được và hủy trước giờ hẹn sẽ giải phóng lại khung. Với buổi đã diễn ra, HLV ghi nhận kết quả hoàn thành sẽ trừ nguyên tử 1 buổi PT và chỉ hội viên đứng tên mới gửi được đánh giá 5 sao duy nhất một lần; lúc này nếu thử hủy hoàn hóa đơn gốc sẽ bị chặn do gói đã sử dụng."*
- **`2:35 – 3:15` (K6 – Báo cáo Lấp đầy & Doanh thu VĐ3):**
  > *"Ở K6, màn hình báo cáo tỷ lệ lấp đầy theo giờ tại CN01 tháng 10 trên 434.000 lượt check-in, rút thời gian từ 27,6 giây xuống dưới 1 giây nhờ viết lại thủ tục và chỉ mục (đối chứng: thủ tục gốc trên bản sao chưa phân vùng); báo cáo doanh thu tháng đọc từ bảng tổng hợp chỉ mất 0,7 ms."*
- **`3:15 – 4:00` (K7 & K8 – Điều chuyển Hoa hồng VĐ5 & Bán đồng thời món cuối):**
  > *"Cuối cùng ở K7 và K8, khi HLV điều chuyển chi nhánh giữa tháng, hệ thống tự động đóng các khung trống tương lai ở chi nhánh cũ và Dashboard tính chuẩn xác hoa hồng từng buổi theo đúng chi nhánh HLV công tác tại ngày dạy. Trên cửa sổ terminal, công cụ chạy 10 vòng hai quầy cùng bán sản phẩm tồn kho cuối cùng đều đảm bảo đúng 1 quầy xuất được hàng, tồn kho về 0 và tuyệt đối không âm kho. Em xin kết thúc phần demo."*

