# Hồ sơ tổng kết FitLife Hub

Nhóm ADB.24C03.09 · CSC12002 · Hạn Moodle 23:00 ngày 13/12/2026.

| Tài liệu | Nội dung |
|---|---|
| [Báo cáo tổng kết Word](FitLifeHub_BaoCao_TongKet.docx) | Bản tích hợp hiện tại gồm phân công, đặc tả, ERD, thiết kế logic và vật lý, cài đặt và kết quả đã kiểm chứng. Các phần M1–M3 được đánh dấu theo tình trạng cài đặt. |
| [Báo cáo giai đoạn 1](FitLifeHub_BaoCao_GiaiDoan1_ThamChieu.docx) | Đặc tả chi tiết và tần suất, dùng để tham chiếu khi ghép báo cáo. |
| [ERD Draw.io](ERD_FitLifeHub_HieuChinh.drawio) · [ERD PDF](ERD_FitLifeHub_HieuChinh.pdf) | ERD tổng và bốn phân hệ sau vấn đáp. Trang logic là ảnh chụp lược đồ tại commit `692b6bc`. SQL hiện tại dùng khóa ngoại ghép cho nhật ký tồn kho. |
| [Báo cáo M4 và VĐ5](FitLifeHub_BaoCao_M4_Quan.docx) | Phần Word của Quân, có ánh xạ ERD, thiết kế chỉ mục, kết quả benchmark và kiểm thử. |
| [ZIP minh chứng M4 và VĐ5](FitLifeHub_MinhChung_M4_Quan.zip) | SQL đo, CSV trước/sau, actual execution plan, kịch bản kiểm thử và log chạy. |
| [Rà soát và danh sách việc còn thiếu](RaSoat_TongKet_FitLifeHub.md) | Điểm đã sửa sau vấn đáp, dữ liệu mẫu và thứ tự ghép các phân hệ. |

Mã nguồn ở [app](../../app), script CSDL và dữ liệu mô phỏng ở [sql](../../sql). Xem [thứ tự dựng CSDL](../THU_TU_SINH_DU_LIEU.md), [cách đo](../MAU_DO_BENCHMARK.md) và [kịch bản demo](../KICH_BAN_DEMO.md).

Trước khi nộp, ghép M1–M3, cập nhật lược đồ, chạy thử các luồng liên phân hệ, điền kết quả VĐ1–VĐ4 và đánh giá của nhóm vào Word. Nộp báo cáo cùng mã nguồn, SQL và minh chứng tại [Moodle](https://courses.ctda.hcmus.edu.vn/mod/assign/view.php?id=117083).
