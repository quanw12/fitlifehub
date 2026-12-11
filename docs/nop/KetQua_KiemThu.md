# Kết quả kiểm thử tích hợp

Ngày 02/12/2026 · SQL Server 2025 Express, ODBC Driver 18, .NET SDK 8.0.428. Bộ dữ liệu nền sinh 434.000 lượt check-in trong tháng 10/2026, 58.400 hóa đơn và 78.627 lịch PT.

| Phạm vi | Kết quả | Cách chạy lại |
|---|---|---|
| M1 | 9/9 (ca bảo lưu có lịch PT chỉ dựng được khi chạy trong khung 06–20 giờ; ngoài khung script báo 7/7 và ghi rõ BỎ QUA). Kiểm sai chi nhánh, một lượt vào đang mở, lượt ra, lấp đầy, bảo lưu và mở lại, lượt vào bỏ quên đóng lúc 00:00 ngày kế tiếp, bảo lưu hủy buổi chưa tới, bị chặn khi còn buổi đã bắt đầu chưa ghi kết quả. | `sql/12_kiem_thu_m1.sql` |
| M2 và luồng liên mảng | Hai người đặt một khung chỉ có một người thắng. Sai chi nhánh bị chặn. Hủy và bảo lưu trả khung. Ghi kết quả chỉ trừ một lượt, đánh giá đúng người tham dự. | `tools/kiem_thu_lien_mang.py` |
| M3 | 10/10. Kiểm giá khác nhau giữa chi nhánh, đơn giá hóa đơn giữ nguyên khi đổi giá, giảm giá, xuất hàng, thanh toán lặp, cấp gói, điểm, doanh thu và hoàn hủy. Kiểm thêm từ chối gói ngừng bán hoặc dịch vụ chưa bắt đầu và hai thanh toán đồng thời. | `sql/23_kiem_thu_m3.sql` và `tools/kiem_thu_lien_mang.py` |
| M4 | 25/25 (gồm chặn điều chuyển có hiệu lực tương lai). Hai quầy bán món cuối đạt 10/10 vòng. Mỗi vòng tồn về 0 và có một dòng xuất. | `sql/07_kiem_thu_nghiep_vu.sql` và `tools/test_ban_dong_thoi.sh` |
| Dữ liệu liên mảng | 23 phép đối soát, tất cả bằng 0 sai lệch. | `sql/99_kiem_tra_toan_ven.sql` |
| Ứng dụng | Build 0 lỗi, 0 cảnh báo. 10 GET và 6 POST đạt. POST gồm tạo hội viên, lập hóa đơn, thanh toán, quét vào, mở khung và đặt lịch. | [Kịch bản demo](../KICH_BAN_DEMO.md) |

## Điều kiện đo

[CSV đo VĐ1–VĐ5](KetQua_VD1_VD5.csv) lưu thời gian qua ODBC. Mỗi cặp truy vấn chạy 5 lần trên cache nóng sau khi đối chiếu từng dòng kết quả. Trung vị của các cặp đo phụ thuộc cấu hình và dữ liệu thử. Đối chứng báo cáo lấp đầy dùng bản sao log với chỉ mục cụm thời gian và truy vấn theo giao khoảng. Truy vấn sau tối ưu phân bổ mỗi lượt vào các giờ nó thực sự đi qua.

VĐ1 có thêm phép đo 24 lượt xác thực và ghi log tuần tự, P95 **7,98 ms**. Cấu hình thử này chưa kiểm chứng 10.000 lượt đồng thời. VĐ2 kiểm trực tiếp hai kết nối tranh một khung và đo theo số lịch giữ chỗ thành công.

Hướng dẫn dựng lại ở [README](../../README.md) và [thứ tự script](../THU_TU_SINH_DU_LIEU.md).
