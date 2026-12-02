# Kịch bản demo K1–K8

Dựng CSDL và chạy app theo [README](../README.md). Trên dữ liệu mẫu, chọn nhân viên đang công tác cùng chi nhánh. Trong các kịch bản liên mảng, dùng hội viên mới để có thể xác định đúng lượt vào, gói và điểm phát sinh.

| Kịch bản | Thao tác trên ứng dụng | Kết quả cần quan sát |
|---|---|---|
| K1 · Mua gói | Tạo hội viên. Lập một hóa đơn có dòng GOI06 và dòng SP001 ở CN01. | Hai loại dòng tách riêng. Hàng đã được giữ tại kho CN01. Gói xuất hiện sau khi thu đủ. |
| K2 · Check-in | Quét hội viên tại QR-CN02 rồi QR-CN01. Quét ra ở CN01. | CN02 bị từ chối có log. CN01 cho vào và chỉ có một lượt đang mở. |
| K3 · Đặt lịch | Mở một khung tương lai của HLV CN01. Đặt bằng đúng gói, thử hai phiên cùng khung rồi hủy lịch thắng. | Một người đặt thành công. Hủy trước giờ hẹn cho phép đặt lại. |
| K4 · Kết quả | Ghi kết quả cho một lịch đã diễn ra. Chấm điểm bằng mã hội viên đứng tên. | Trừ một buổi, ghi một kết quả. Mỗi lịch hoàn thành có tối đa một đánh giá. |
| K5 · Loyalty | Ghi hai khoản thanh toán của một hóa đơn, lặp mã giao dịch ngoài và tra hạng. | Giao dịch lặp giữ nguyên tổng đã thu. Khi thu đủ, điểm và chi tiêu tăng tương ứng. |
| K6 · Báo cáo | Chọn CN01, tháng 10/2026 ở màn hình lấp đầy và doanh thu. | Lấp đầy phân bổ thời lượng theo giờ. Doanh thu tổng hợp theo nhóm dòng và tháng. |
| K7 · Hoa hồng | Tra ngày công tác của HLV ở hai giai đoạn, xem Dashboard rồi chạy kiểm thử M4. | Buổi trước và sau điều chuyển tính theo hai chi nhánh tương ứng. |
| K8 · Bán vượt tồn | Chạy công cụ hai phiên bán món cuối. Hủy hóa đơn hỗn hợp còn đủ điều kiện hoàn. | Một quầy bán được món cuối. Hoàn hàng và tiền đúng một lần, không âm kho. |

Không cần chờ lịch PT tới giờ khi chạy [kiểm thử liên mảng](../tools/kiem_thu_lien_mang.py). Bộ kiểm thử tạo một lịch mô phỏng đã qua để kiểm kết quả, đánh giá và chặn hoàn gói đã dùng.

Để chạy K8 trong Git Bash, tại thư mục repo đặt `FITLIFE_DB` thành tên CSDL thử rồi chạy:

~~~bash
FITLIFE_DB=FitLifeHub_Demo bash tools/test_ban_dong_thoi.sh
~~~
