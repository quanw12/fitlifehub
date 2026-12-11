# Chương vật lý và cài đặt: mảng Chi nhánh, Nhân sự, Sản phẩm, Tồn kho

Người thực hiện: Nguyễn Kiều Anh Quân. Phần này để ghép vào báo cáo cuối.

## 1. Quy mô dữ liệu thực nghiệm

| Bảng | Số dòng | Ghi chú |
|---|---:|---|
| `nhat_ky_ton_kho` | 77.626 | Bảng lớn của mảng, đạt ngưỡng 70.000 dòng |
| `buoi_day_pt` | 84.284 | Dữ liệu tạm, thay bằng dữ liệu mảng PT |
| `lich_su_cong_tac` | 532 | Giữ quy mô thật theo mục 2.4.7 báo cáo GĐ1 |
| `nhan_vien` | 300 | 50 HLV, 12 quản lý, 72 lễ tân, 166 bán hàng |
| `ton_kho` | 720 | 60 sản phẩm × 12 chi nhánh |

Dữ liệu sinh bằng T-SQL với hàm `seed.rng`, nên mọi lần chạy cho cùng kết quả. Khóa ngoại và các quy tắc, 12 phép kiểm tại thời điểm đo M4 ngày 30/11 (bản tích hợp có 23 phép) được kiểm tra bằng `sql/99_kiem_tra_toan_ven.sql`, kết quả 0 lỗi.

## 2. Phân tích tần suất và giải pháp

| Truy vấn | Tần suất (GĐ1) | Đặc điểm | Giải pháp |
|---|---|---|---|
| QT-F09 Xem tồn theo chi nhánh | 400–800/ngày | Bảng nhỏ, tìm theo `ma_cn` | `ix_ton_kho_cn`, lợi ích nhỏ |
| QT-F02 Nhân sự đang làm | 40–80/ngày | Đọc cột dẫn xuất `ma_cn_hien_tai` | `ix_nhan_vien_cn_hien_tai` lọc |
| QT-F14 Thẻ kho | 12 báo cáo/ngày | Lọc sản phẩm, chi nhánh, khoảng ngày | `ix_nktk_sp_cn_tg` bao phủ |
| QT-F14 Bán chạy, doanh thu hàng hóa | 12 báo cáo/ngày | Đọc dòng `xuat_ban` và `hoan_huy` theo kỳ (trừ hàng của hóa đơn đã hủy) | `ix_nktk_xuat_ban_tg` lọc |
| QT-F07 PT ở chi nhánh nào tại ngày T | 1–2 lần/tháng, 4.500–12.000 buổi | Khoảng hiệu lực | Inline TVF, `ix_lsct_nv_khoang` |
| PT-RB19 Hoa hồng theo tháng | 1–2 lần/tháng | Nối khoảng ngày với buổi dạy | Viết lại truy vấn, `ix_buoi_day_pt_hlv_tg` |
| QT-F11 Bán lẻ | 200–400 dòng/ngày | Ghi đồng thời trên cùng dòng tồn | UPDATE có điều kiện, khóa dòng |

## 3. Quyết định thiết kế

- **Định danh tồn theo `(ma_sp, ma_cn)`.** Khóa ngoại ghép `QT_FK04_nk_ton` liên kết mỗi dòng nhật ký với đúng cặp tồn. CSDL cũ được kiểm tra dữ liệu trước khi thay các khóa ngoại riêng.
- **Một mã phiếu điều chuyển cho một cặp xuất và nhập của một sản phẩm.** Thủ tục khóa mã phiếu để ngăn ghi lặp, kiểm tra nguồn khác đích và khóa hai dòng tồn theo cùng thứ tự. Hai vế thành công hoặc hoàn tác trong cùng giao dịch.
- **Kiểm kê và chứng từ.** Kiểm kê có chênh lệch phải có lý do và phải tìm được cặp tồn. Xuất bán và hoàn hủy đối chiếu chi nhánh và nhân viên của hóa đơn trước khi ghi biến động.
- **Không phân vùng `nhat_ky_ton_kho`.** Mức tăng thật 8.000–15.000 dòng mỗi tháng, chỉ mục đã thu hẹp đủ theo kỳ.
- **Giữ `ma_cn_hien_tai` nhưng không dùng tính hoa hồng.** Cột phục vụ QT-F02, được trigger đồng bộ (RB-Q12).
- **Chỉ mục lọc cho `xuat_ban`.** Dòng xuất bán chiếm 86% nhật ký, chỉ mục loại được các dòng còn lại và không cần cột `loai_gd`.
- **Thủ tục dùng TRY/CATCH với XACT_ABORT.** Kiểm thử cho thấy thiếu TRY/CATCH thì nơi gọi nhận giao dịch ở trạng thái không commit được.

## 4. Kịch bản K7 và K8

K7: kiểm tra hoa hồng trước và sau ngày điều chuyển. Lịch còn đặt ở chi nhánh cũ phải chặn điều chuyển hoặc nghỉ việc. `07_kiem_thu_nghiep_vu.sql` đạt 25/25 ca trên CSDL thử sau khi cập nhật khóa ngoại.

K8: `sp_ghi_bien_dong_ton` trừ tồn bằng một lệnh UPDATE có điều kiện `so_luong + @thay_doi >= 0`. Hai quầy bán món cuối thì lệnh sau không khớp dòng và báo hết hàng. Thử 10 vòng hai phiên song song: mỗi vòng đúng một phiên thành công, tồn về 0, một dòng nhật ký.

Đo lại ngày 30/11/2026 trên bộ dữ liệu mô phỏng sau khi cập nhật khóa ngoại. Cùng câu SQL, 5 lượt đo mỗi trạng thái với cache lạnh. Thời gian là trung vị. Lượt đọc logic lấy từ actual plan của lượt cuối.

| Mã | Trước (ms) | Sau (ms) | Đọc logic trước | Đọc logic sau |
|---|---:|---:|---:|---:|
| QM03 | 30 | 2 | 837 | 5 |
| QM04 | 38 | 9 | 939 | 43 |
| QM07B | 71 | 48 | 768 | 240 |
| QM08 | 59 | 37 | 766 | 238 |

Kết quả trả về của bốn truy vấn giữ cùng số dòng trước và sau. Báo cáo VĐ5 lưu kết quả đợt đo đầu và giải thích sự thay đổi toán tử.

## 5. Cài đặt module M4

ASP.NET Core MVC (net8.0) với ADO.NET để giữ nguyên câu SQL đã đo.

| Trang | Chức năng | Truy vấn hoặc thủ tục |
|---|---|---|
| Nhân sự | Nhân viên đang làm tại chi nhánh | QM02 |
| NV tại thời điểm | Chi nhánh công tác tại ngày T | `tvf_nv_chi_nhanh_tai_thoi_diem` |
| Điều chuyển | Lịch sử và ghi nhận điều chuyển | `sp_dieu_chuyen_nv` |
| Tồn kho, Thẻ kho, Bán chạy | Xem và thống kê tồn | QM01, QM03, QM04 |
| Dashboard | Nhân sự, hoa hồng, đối soát, cần nhập | `sp_tinh_hoa_hong_pt`, QM08 |

Tham số được khai báo đúng kiểu. Tham số `DATETIME2` được CAST về `DATETIME2(0)` trong câu SQL vì SqlClient gửi `datetime2(7)`.

Build .NET 8 đạt 0 lỗi và 0 cảnh báo. Đã kiểm tra qua HTTP tám tuyến GET và ba tình huống POST điều chuyển trên CSDL thử. Ba màn hình theo tháng dùng mốc ngày đầu tháng, kể cả khi người dùng chọn ngày giữa tháng.

## 6. Việc cần kiểm tra khi tích hợp

- M3 gọi `sp_xuat_ban_ton` trong giao dịch ghi hóa đơn. M2 dùng cùng khóa dòng HLV với thủ tục điều chuyển của M4.
- Khi ghép xong dữ liệu PT và hóa đơn của nhóm, dùng cùng bộ truy vấn và điều kiện đo để cập nhật phần so sánh trước và sau.
