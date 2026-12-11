# Rà soát đồ án FitLifeHub

> Số liệu trong biên bản (25 bảng, 38 FK, 12 phép kiểm, 21/21 ca) là của commit `692b6bc` ngày 30/11. Bản tích hợp có 27 bảng dbo, 46 FK, 23 phép đối soát ở sql/99 và 25/25 ca ở sql/07; ba lỗi ở mục 4 đã được sửa. ERD hiện có 5 trang; trang lược đồ logic đã bỏ, xem docs/LUOC_DO_TICH_HOP.md.

Đây là bản rà soát ngày 30/11/2026. Trạng thái cài đặt và kết quả kiểm thử mới nằm trong [hồ sơ tổng kết](nop/README.md).

Nhóm ADB.24C03.09 · CSC12002 · Đối chiếu ngày 30/11/2026  
Mã nguồn kiểm tra trên `quanw12/fitlifehub`, nhánh `main`, commit `692b6bcb03bc7cd72dc292e43724fe96fdc302c5`.

## 1. Nội dung nộp đồ án tổng kết

Hạn Moodle là **23:00 Chủ nhật 13/12/2026**. Biểu mẫu có mục nộp tệp, tối đa 20 tệp, 20 MB mỗi tệp. Báo cáo vẫn phải ghi **họ tên và MSSV tất cả thành viên** dù đã chọn thành viên trong biểu mẫu. [Bài nộp Moodle](https://courses.ctda.hcmus.edu.vn/mod/assign/view.php?id=117083)

- **Báo cáo tổng kết** gồm thông tin cá nhân, thông tin nhóm, đánh giá cá nhân và nhóm, các phần phân tích, thiết kế quan niệm, thiết kế logic, thiết kế vật lý, cài đặt và đánh giá giải pháp. Dùng ER đã hiệu chỉnh, trình bày cách chuyển sang lược đồ quan hệ, ràng buộc và dạng chuẩn.
- **Thiết kế vật lý và minh chứng** gồm phân tích 5–8 kịch bản có liên hệ, tần suất truy vấn, ma trận truy vấn–bảng, quyết định thiết kế, kết quả trước/sau, ảnh và giải thích execution plan. Trình bày đủ năm vấn đề của đề. VĐ1 cần kiểm chứng tra quyền vào cổng dưới 50 ms. Khi đo hiệu quả chỉ mục, sinh dữ liệu có khóa ngoại hợp lệ, đạt ít nhất 70.000 dòng cho một số bảng minh họa.
- **Mã nguồn và SQL** gồm ứng dụng mô phỏng các chức năng có tần suất cao và thấp, script tạo CSDL, sinh dữ liệu, truy vấn, chỉ mục, phân vùng và các đối tượng SQL đã dùng. Ứng dụng đáp ứng tối thiểu các thao tác xem, tra cứu, thống kê cho hội viên, HLV và cấp quản lý. Kèm cách dựng lại và các bước demo để người chấm chạy được.
- **Theo dõi công việc** là yêu cầu của đề. Đề yêu cầu một công cụ quản lý phân công và tiến độ, nhóm đang dùng Notion. Đề và bài nộp Moodle đã kiểm tra không nêu GitHub là điều kiện nộp hay tiêu chí chấm. Repo hiện riêng tư. Cách đóng gói đề xuất là báo cáo PDF cùng ZIP chứa source, SQL và minh chứng vừa giới hạn Moodle. [Đề đồ án và tài liệu Lab](https://courses.ctda.hcmus.edu.vn/mod/resource/view.php?id=117052)

Thang điểm công bố: quan niệm **20%**, logic **10%**, vật lý **50%**, ứng dụng **20%**. Mọi thành viên tham gia các giai đoạn theo đề. Các mốc 01–03/12 trong Notion là mốc nội bộ của nhóm. [Bảng công việc](https://app.notion.com/p/36f774ec321d47259eb15ffa73566e8a?v=fe495d3fbc89432fb051afa21b6c21ca)

## 2. Tình trạng code và việc còn thiếu

| Mảng | Bằng chứng trên GitHub / Notion | Cần hoàn thành trước khi chốt |
|---|---|---|
| **Thuận · M1, VĐ1 và lấp đầy VĐ3** | M1 là **Done** trên Notion. Nhánh `main` hiện chỉ có app M4, chưa thấy controller, repository hoặc view M1. Task VĐ1, sinh dữ liệu và đo VĐ1/lấp đầy đang **Not started** trong bảng. | Lấy bản M1 đã làm để tích hợp. Bổ sung dữ liệu cửa/check-in, kiểm tra quyền vào, check-in/out, tra cứu hội viên và lịch sử. Đo dưới 50 ms với tải mô phỏng đã mô tả, chứng minh báo cáo lấp đầy theo chi nhánh/khung giờ và ràng buộc một lượt đang mở xuyên kỳ. |
| **Phong · M2, VĐ2** | Notion đánh dấu M2 và VĐ2 **Not started**. Đã có bảng PT và dữ liệu tạm cho lịch, buổi. Chưa thấy code ứng dụng M2, chỉ mục slot hoặc thủ tục đặt/hủy/hoàn thành trên `main`. | Dữ liệu thật cho phân hệ, kể cả đánh giá. Khóa đặt lịch trong giao dịch cùng quy ước với thủ tục điều chuyển. Minh chứng hai phiên tranh cùng slot, hủy giải phóng slot và kết quả buổi/khấu trừ quyền lợi cập nhật nguyên tử. |
| **Thanh · M3, VĐ3/VĐ4** | Notion ghi đã làm script dữ liệu hóa đơn và thiết kế VĐ4/doanh thu, đang đo SAU, M3 **Not started**. `main` chỉ có schema và hóa đơn tạm. Chưa thấy tích hợp thanh toán, doanh thu, cộng/hoàn điểm, xét hạng và kết quả trước/sau. | Xin bản SQL đang làm, ghép M3, báo cáo doanh thu và Loyalty. Kiểm thử nguyên tử hóa đơn–tồn–thanh toán–điểm, thử thanh toán lặp, hủy/hoàn, hết hạn cửa sổ 12 tháng. Đo doanh thu VĐ3 và thanh toán/xét hạng VĐ4. |
| **Quân · M4, VĐ5** | Có MVC M4, thủ tục nhân sự/kho, benchmark và bộ `.sqlplan`. Với cùng QM07B, dữ liệu tạm cho 768 → 240 logical reads và 75 → 43 ms. Tài liệu chương vật lý của Quân đã có dù việc viết chương chung trên Notion là **Not started**. | Đo lại trên bộ dữ liệu tích hợp, ghép nội dung chương và ảnh plan. Dùng cùng truy vấn để cô lập tác động chỉ mục. Nếu đổi truy vấn lẫn chỉ mục, ghi rõ hai thay đổi. QM05 đã lưu 86 → 88 ms dù logical reads giảm. |
| **Cả nhóm** | Có schema nền 25 bảng và dữ liệu tạm. Báo cáo benchmark tổng hợp trên `main` mới có phần Quân. Một số đầu việc trên Notion có cả bản gốc và bản “(1)”. | Ghép M1–M4 trên cùng CSDL, kiểm tra dữ liệu và các kịch bản K1–K8, đối chiếu khóa/trigger thực có với báo cáo, điền đánh giá và đóng gói. Bảng tính số đo cần nêu kích thước dữ liệu, tải, lần chạy, các chỉ số và kết quả đầu ra. |

Nguồn đối chiếu: [GitHub tại commit đã kiểm tra](https://github.com/quanw12/fitlifehub/tree/692b6bcb03bc7cd72dc292e43724fe96fdc302c5) · [Notion](https://app.notion.com/p/36f774ec321d47259eb15ffa73566e8a?v=fe495d3fbc89432fb051afa21b6c21ca).

SQL Server cục bộ có 25 bảng `dbo`: 91.683 lịch PT, 84.284 buổi PT, 77.626 dòng nhật ký kho và 75.105 dòng chi tiết hóa đơn. Các bảng `check_in`, `cua_kiem_soat`, `thanh_toan`, `danh_gia_hlv`, `doanh_thu_ngay` và các bảng Loyalty đang rỗng. Chạy lại `99_kiem_tra_toan_ven.sql` cho 12 phép kiểm hiện có đều bằng 0 lỗi. Đây là kiểm tra trên dữ liệu tạm, phạm vi chưa bao gồm các luồng thiếu dữ liệu. Môi trường Windows hiện có .NET Runtime nhưng lệnh build không tìm thấy .NET SDK. Kết quả chạy của M4 trong README là minh chứng đã lưu của nhóm.

## 3. Bản hiệu chỉnh ERD theo buổi vấn đáp

Dùng [bản ERD sáu trang](nop/ERD_FitLifeHub_HieuChinh.pdf) thay các hình ở Chương 3 và Chương 5. Trang 1 là ERD tổng mức quan niệm. Trang 2–5 vẽ bốn phân hệ và liệt kê thuộc tính theo từng dòng. Trang 6 ghi lại lược đồ logic tại commit `692b6bc` với 25 bảng và 38 FK. Bản SQL mảng Quân đã thay hai khóa ngoại đơn của nhật ký bằng một khóa ngoại ghép. Cập nhật hình logic tổng theo bản SQL cuối khi ghép các mảng.

### 3.1 Những điểm cô hỏi và cách sửa

| Mốc trong bản chép vấn đáp | Điều chỉnh trên ERD mức quan niệm |
|---|---|
| 00:00–02:30 · Một hóa đơn mua cả gói và sản phẩm, phân biệt từng dòng. Cô yêu cầu bỏ khóa ngoại khỏi mức quan niệm. | Hóa đơn gồm nhiều **Chi tiết hóa đơn**. Chi tiết là thực thể yếu, định danh bởi hóa đơn và STT. Vòng **d** với dây kép thể hiện chuyên biệt hóa toàn phần, loại trừ. **Dòng mua gói** gắn một gói, **Dòng bán sản phẩm** gắn một sản phẩm. Khóa ngoại được biểu diễn bằng đường kết hợp. |
| 02:30–08:30 · HLV là nhân viên. Vai trò lễ tân và người được hẹn cần phân biệt. | **Huấn luyện viên** và **Lễ tân** là hai kiểu con của **Nhân viên**. Dây đơn tới vòng **d** thể hiện chuyên biệt hóa bộ phận và loại trừ theo chức vụ. HLV sở hữu khung làm việc. Lễ tân chỉ tham gia vai trò đặt hộ, nên một lịch có 0 hoặc 1 lễ tân đặt hộ. |
| 05:30–14:30 · Cần phân biệt lịch làm việc, lần hội viên đặt và sự kiện thực tế. Cô hỏi chống trùng cùng giờ, lúc nào mở lại và đánh giá lần nào. | **Khung làm việc PT** xác định HLV, chi nhánh, ngày, giờ bắt đầu, giờ kết thúc. **Lịch hẹn PT** dùng đúng một khung và một đăng ký gói PT. Kết quả tham dự và giờ thực tế thuộc lần hẹn. **Đánh giá lịch PT** gắn với đúng lịch đã hoàn thành và có tham dự, mỗi lịch tối đa một đánh giá. |
| 11:30–14:30 · Dịch vụ có thể khác giữa chi nhánh. Đăng ký chi nhánh A có dùng HLV ở B được không? | **Cung cấp dịch vụ** nối chi nhánh với dịch vụ. **Gói tại chi nhánh** nối gói được bán với dịch vụ mà địa điểm đó cung cấp. **Đăng ký gói** cấp quyền ở một nơi cụ thể. Chi nhánh của khung PT phải trùng chi nhánh của đăng ký và nơi HLV công tác ngày hẹn. |
| 14:30–17:30 · Hình tổng thiếu thuộc tính và có chi tiết đứng rời. | Dùng định danh gạch chân, thực thể yếu viền đôi, thực thể kết hợp góc bo. Bốn hình chi tiết có thuộc tính theo từng dòng. Bản số Crow’s Foot đặt ở đầu xa khi đọc từ một thực thể. Mỗi thực thể ở hình tổng đều có liên kết. |
| 17:30–20:30 · Hội viên thuộc hạng trực tiếp. Điểm và chi tiêu là giá trị suy diễn. | **Hội viên** nối thẳng với **Hạng thành viên**, có `[Điểm tích lũy]` và `[Chi tiêu 12 tháng]`. Điểm lấy từ biến động điểm. Hạng xét theo chi tiêu hợp lệ trong 12 tháng. Bảng `loyalty_hoi_vien` thuộc phương án lưu kết quả ở mức vật lý. |
| 20:30–23:41 · Tồn kho và nhật ký cần cùng một ngữ nghĩa giữa hình tổng và hình chi tiết. | **Tồn kho** là thực thể kết hợp Chi nhánh–Sản phẩm, giữ `[Số lượng tồn]` và mức cảnh báo. **Biến động kho** thuộc đúng cặp tồn, ghi sự kiện nhập, xuất, điều chuyển, kiểm kê hoặc hoàn. Hóa đơn làm chứng từ cho xuất/hoàn. Bản tổng hiện định danh và thuộc tính số lượng tồn, bản chi tiết ghi đầy đủ thuộc tính. |

Quy ước hình được đối chiếu ảnh bảng và bài mẫu trong ZIP, đặc biệt ảnh sơ đồ **CT_HoaDon**, ảnh **Practice #1** và ảnh bảng bài **Phiếu yêu cầu**. [Hướng dẫn Crow’s Foot trong draw.io](https://www.drawio.com/docs/tutorials/crows-foot-notation/)

### 3.2 Dữ liệu mẫu để giải thích khi nhìn vào hình tổng

| Tình huống | Dữ liệu và kết quả cần thấy |
|---|---|
| Một hóa đơn bán hai loại | HĐ01 ở CN-A có STT 1 mua gói PT-10 và STT 2 bán bình nước. Chỉ STT 1 có thể kích hoạt đăng ký sau thanh toán. Một STT thuộc đúng một loại. |
| Hai HLV cùng giờ | HLV An và HLV Bình đều có khung 14:00–15:00 ngày 07/12/2026 tại CN-A. Đó là hai khung riêng. Hai người tranh khung của An chỉ có một lịch đang đặt thành công. Khung của Bình vẫn có thể đặt. |
| Hủy, vắng và đánh giá | Hủy trước giờ mở lại khung nếu khung chưa bị khóa. Một khung có thể có nhiều lịch cũ đã hủy. Người đã tham dự và hoàn thành mới được chấm điểm tối đa một lần. Vắng mặt được lưu ở lịch của người đó. |
| Gói khác chi nhánh | Đăng ký PT-10 ở CN-A đặt khung HLV của CN-A. Khung tại CN-B bị từ chối với đăng ký này. Lượt quét ở CN-B có thể ghi log từ chối. Mã hội viên và điểm Loyalty vẫn dùng toàn hệ thống. |
| Tồn và biến động | CN-A có 10 bình nước, bán 2 thì còn 8. Điều chuyển 3 bình từ A sang B ghi −3 cho cặp A–Bình nước và +3 cho cặp B–Bình nước. Nhật ký ghi biến động có dấu, số tồn tra theo cặp. |

**Quyết định cần ghi rõ trong báo cáo.** Bản này lấy câu trả lời của nhóm lúc vấn đáp làm chính sách cho gói trong phạm vi bài: quyền tập và quyền đặt PT theo chi nhánh đăng ký. Gói được kích hoạt từ hóa đơn đã trả tiền và giả định chi nhánh đăng ký trùng chi nhánh bán. Chọn khung 60 phút bắt đầu đúng giờ, theo giả định cũ của nhóm. Trạng thái rảnh suy từ khung đang mở, giờ bắt đầu chưa qua và không có lịch đang chiếm khung. Căn cứ xét hạng là chi tiêu hợp lệ trong 12 tháng theo đề, điểm là phép tính riêng.

### 3.3 Chênh lệch giữa ERD hiệu chỉnh và SQL hiện tại

| Mảng | Việc cần ánh xạ hoặc làm rõ trước khi ghép báo cáo cuối |
|---|---|
| Dịch vụ theo chi nhánh | Bổ sung quan hệ gói–dịch vụ và bảng gói được bán theo chi nhánh, liên kết cặp chi nhánh–dịch vụ hiện có. Gắn đăng ký với một gói tại chi nhánh, kiểm gói trên dòng mua và chi nhánh hóa đơn. Check-in đối chiếu chi nhánh qua cửa. |
| Khung PT và giao dịch | Bổ sung dữ liệu khung làm việc. Mỗi HLV có tối đa một khung cùng giờ, kiểm thêm chồng khoảng nếu dùng độ dài biến đổi. Đặt lịch khóa khung và kiểm gói còn hạn, đúng chi nhánh, còn quyền lợi. Unique lọc hoặc ràng buộc tương đương giới hạn một lịch đang đặt. Cập nhật hủy và kết quả tham dự trong giao dịch. |
| Đánh giá và hoa hồng | Đánh giá định danh theo **lần hẹn**, chỉ cho hội viên đứng tên gói và lịch hoàn thành có tham dự. SQL hiện đặt FK qua `buoi_day_pt`. Khi giữ bảng này để lưu giờ thực tế, quan hệ một-một bằng UNIQUE `ma_lich` cần được bảo toàn và tài liệu phải nói rõ cách ánh xạ. VĐ5 vẫn tính hoa hồng theo nơi HLV công tác tại ngày dạy, với các điều kiện trả công đã đặc tả. |
| Chi tiết hóa đơn | Có thể ánh xạ hai kiểu con vào một bảng dùng `loai_dong`, khóa thay thế `ma_cthd`, UNIQUE `(ma_hd, stt)` và CHECK loại trừ giữa hai cột tham chiếu. Giải thích cùng một hóa đơn có cả hai loại dòng. |
| Loyalty | Chuyển phần mô tả `loyalty_hoi_vien`, `loyalty_job` và `doanh_thu_ngay` vào giải pháp lưu/tổng hợp vật lý. Ghi công thức, mốc 12 tháng và cơ chế đồng bộ tích/hoàn/hết cửa sổ tính. |
| Tồn kho | Bản SQL mảng Quân buộc nhật ký thuộc đúng cặp tồn bằng FK ghép tới `ton_kho(ma_sp, ma_cn)`. Script cập nhật kiểm tra dữ liệu lịch sử. Nhật ký xuất bán và hoàn hủy vẫn tham chiếu hóa đơn, với kiểm tra chi nhánh và nhân viên khớp chứng từ. |
| Khóa và dạng chuẩn | Sơ đồ logic phải có `nhan_vien.ma_cn_hien_tai` và ghi **UNIQUE (ma_nv, tu_ngay)** ở lịch sử công tác. Rà lại BCNF từng quan hệ theo khóa dự tuyển và phụ thuộc hàm. Phụ thuộc chỉ đúng theo điều kiện, quan hệ liên bảng và thuộc tính lưu dẫn xuất cần được giải thích riêng. |

Khi ghép bản cuối, cập nhật mục lục, chú thích hình, lược đồ quan hệ, ràng buộc liên phân hệ và các kịch bản K1–K8 liên quan. Báo cáo giai đoạn 1 còn ô **[ĐIỀN: ngày bắt đầu]**. Các mốc phản hồi trên lấy từ bản chép lời vấn đáp người dùng cung cấp.

## 4. Ba lỗi ràng buộc nên xử lý khi ghép SQL

1. **Gói PT có thể lọt `so_buoi_pt = NULL`.** `CHECK RB04_goi_pt` dùng `so_buoi_pt > 0`. Khi loại là PT và số buổi là NULL, biểu thức có thể thành UNKNOWN, được SQL Server cho qua. Cần kiểm `IS NOT NULL` trong nhánh PT.
2. **`HD_KT12 UNIQUE(ma_hd, ly_do)` chặn nhiều điều chỉnh tay.** Dòng điều chỉnh tay buộc có `ma_hd IS NULL` và chung lý do `dieu_chinh_tay`. SQL Server chỉ chấp nhận một cặp khóa như vậy. Dùng unique index lọc cho dòng có hóa đơn để giữ tính duy nhất của các sự kiện tích/hoàn.
3. **Script đối soát PT coi cả lịch hủy là trùng slot.** `99_kiem_tra_toan_ven.sql` đang GROUP BY toàn bộ lịch. PT-RB03 trong báo cáo chỉ khóa lịch `da_dat` và cho đặt lại sau khi hủy. Phép đối soát, index lọc, thủ tục và kiểm thử hai phiên phải dùng cùng định nghĩa slot.

Nguồn: [DDL](https://github.com/quanw12/fitlifehub/blob/692b6bcb03bc7cd72dc292e43724fe96fdc302c5/sql/00_tao_csdl_tong.sql) · [Script đối soát](https://github.com/quanw12/fitlifehub/blob/692b6bcb03bc7cd72dc292e43724fe96fdc302c5/sql/99_kiem_tra_toan_ven.sql) · [Microsoft Learn về UNIQUE và CHECK](https://learn.microsoft.com/en-us/sql/relational-databases/tables/unique-constraints-and-check-constraints).

## 5. Thứ tự triển khai đến lúc nộp

Kiểm lại ngày 30/11/2026. GitHub có một nhánh `main` tại `692b6bc`, hiện có M4. Notion đánh dấu M1 hoàn thành, M2 và M3 chưa bắt đầu, tích hợp và tổng hợp benchmark đang làm. Các mốc 01–03/12 trên Notion là mốc nội bộ. [GitHub](https://github.com/quanw12/fitlifehub/tree/692b6bcb03bc7cd72dc292e43724fe96fdc302c5) · [Notion](https://app.notion.com/p/36f774ec321d47259eb15ffa73566e8a?v=fe495d3fbc89432fb051afa21b6c21ca)

| Thứ tự | Phụ trách theo phân công | Kết quả cần có |
|---|---|---|
| 1. Chốt schema để ghép | Quân điều phối, Thuận–Phong–Thanh xác nhận phần gọi chung | Dùng một lược đồ cho gói theo chi nhánh, đăng ký phát sinh từ dòng đã thanh toán, khung PT và trạng thái chiếm khung. Có mapping đến `buoi_day_pt` để giữ dữ liệu tính hoa hồng. Lấy bản M1 của Thuận và xin bản làm dở của Phong, Thanh nếu có ngoài repo. |
| 2. Ghép SQL, dữ liệu và ứng dụng | Thuận M1, Phong M2, Thanh M3, Quân M4 | Dựng được SQL và ứng dụng từ đầu trên CSDL thử. Có lịch chạy seed chung và dữ liệu ở các bảng đang rỗng như `check_in`, `thanh_toan`, `danh_gia_hlv`. Soát tính nhất quán sau ghép theo mục 3.3 và sửa ba ràng buộc ở mục 4. |
| 3. Chốt luồng demo và đo | Cả nhóm kiểm theo VĐ1–VĐ5, Quân tổng hợp | Chạy một hóa đơn có cả gói PT và sản phẩm, thanh toán, kích hoạt gói, thử vào đúng/sai chi nhánh, đặt đồng thời cùng khung, hủy rồi đặt lại, hoàn thành và đánh giá. Kiểm thêm báo cáo lấp đầy, doanh thu, Loyalty, tồn và hoa hồng sau điều chuyển. Mỗi vấn đề kèm kết quả đúng/sai và số đo phù hợp. |
| 4. Ghép báo cáo và đóng gói | Thanh phụ trách ghép bản tổng, cả nhóm gửi mục vật lý/cài đặt và đánh giá | Lấy `ADB.24C03.09.docx` làm bản gốc. Thay Hình 3.1–3.4 và 5.1, đồng bộ đặc tả, lược đồ, ràng buộc và K1–K8. Ghép thiết kế vật lý, bảng trước/sau, ảnh plan, kết luận và đánh giá cá nhân/nhóm. Nộp báo cáo cùng mã nguồn, SQL và minh chứng qua Moodle trước 23:00 ngày 13/12/2026. |

**Phần Quân có thể làm ngay.** Chốt tên bảng, khóa và giao dịch liên phân hệ ở bước 1. Ghép nội dung VĐ5 và M4 từ `fitlifehub/docs/CHUONG_VAT_LY_MANG_QUAN.md` vào bản báo cáo đang soạn. Bản `ADB.24C03.09.docx` hiện có Chương 1–6 và các hình cũ nên có thể dùng làm bản gốc để cập nhật.

**Kết quả phần Quân sau cập nhật.** SQL chạy đạt 21/21 ca, hai quầy cùng bán món cuối đạt 10/10 vòng, và M4 đạt 11 ca HTTP. [Báo cáo Word](nop/FitLifeHub_BaoCao_M4_Quan.docx) · [Minh chứng M4 và VĐ5](nop/FitLifeHub_MinhChung_M4_Quan.zip)

**Chốt cách đo trước khi thu kết quả.** Mẫu Word `07_TongHopBenchmark_Nhom.docx` ghi trung bình hai lượt cache nóng. `tools/benchmark.py` mặc định chạy năm lượt cache lạnh và lấy trung vị thời gian. Ghi phương pháp thực tế cạnh mỗi số liệu và dùng cùng điều kiện cho cặp đo trước/sau. Mục tiêu dưới 50 ms cho quyền vào cổng nên có phép đo luồng check-in với tải được mô tả bên cạnh số liệu truy vấn.

