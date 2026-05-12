
-- =============================================================================
-- THAO TÁC 1: THIẾT KẾ TẦNG DỮ LIỆU (DDL)
-- =============================================================================

-- Xóa bảng cũ để làm sạch môi trường (theo thứ tự bảng con trước, bảng cha sau)
DROP TABLE IF EXISTS Vitals_Logs;
DROP TABLE IF EXISTS Patients;

-- 1. Tạo bảng Patients (Thông tin bệnh nhân)
CREATE TABLE Patients (
    Patient_ID CHAR(5) PRIMARY KEY, -- Ví dụ: BN001
    Full_Name VARCHAR(100) NOT NULL,
    Admission_Time DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- 2. Tạo bảng Vitals_Logs (Nhật ký chỉ số sinh tồn)
CREATE TABLE Vitals_Logs (
    Log_ID INT AUTO_INCREMENT PRIMARY KEY,
    Patient_ID CHAR(5),
    Heart_Rate INT CHECK (Heart_Rate > 0), -- Nhịp tim phải > 0
    Blood_Pressure VARCHAR(20), -- Ví dụ: "120/80"
    Record_Time DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (Patient_ID) REFERENCES Patients(Patient_ID)
);

-- =============================================================================
-- THAO TÁC 2: TỐI ƯU HÓA TRUY VẤN (INDEXING)
-- =============================================================================

/* GIẢI THÍCH: 
   Hệ thống thường xuyên lọc theo Patient_ID và lấy Record_Time mới nhất (giảm dần).
   Việc tạo Composite Index giúp SQL nhảy thẳng đến dữ liệu của bệnh nhân đó 
   và truy xuất ngay các bản ghi thời gian gần đây mà không cần quét toàn bảng.
*/

CREATE INDEX idx_patient_record_time 
ON Vitals_Logs (Patient_ID, Record_Time DESC);

-- =============================================================================
-- THAO TÁC 3: XÂY DỰNG DASHBOARD HIỂN THỊ (VIEW)
-- =============================================================================

/* LOGIC XỬ LÝ:
   - Sử dụng LEFT JOIN để bệnh nhân mới nhập viện (chưa có Log) vẫn hiện tên.
   - Sử dụng Subquery để lấy bản ghi sinh tồn MỚI NHẤT của mỗi bệnh nhân.
   - Sử dụng COALESCE để xử lý giá trị NULL (hiển thị 'Pending').
*/

CREATE VIEW ER_Dashboard_View AS
SELECT 
    p.Patient_ID,
    p.Full_Name,
    COALESCE(CAST(v.Heart_Rate AS CHAR), 'Pending') AS Heart_Rate,
    COALESCE(v.Blood_Pressure, 'Pending') AS Blood_Pressure,
    v.Record_Time AS Latest_Update,
    CASE 
        WHEN v.Heart_Rate IS NULL THEN 'STABLE' -- Mới nhập viện, chưa có dữ liệu
        WHEN v.Heart_Rate > 120 OR v.Heart_Rate < 50 THEN 'CRITICAL'
        ELSE 'STABLE'
    END AS Urgency_Level
FROM 
    Patients p
LEFT JOIN 
    Vitals_Logs v ON p.Patient_ID = v.Patient_ID 
    AND v.Record_Time = (
        SELECT MAX(Record_Time) 
        FROM Vitals_Logs 
        WHERE Patient_ID = p.Patient_ID
    );

-- =============================================================================
-- THAO TÁC 4: KIỂM TRA TÍNH BẢO MẬT (SECURITY CHECK)
-- =============================================================================

/* THỬ NGHIỆM: Cập nhật dữ liệu trực tiếp qua View.
   LỆNH: UPDATE ER_Dashboard_View SET Heart_Rate = 150 WHERE Patient_ID = 'BN001';
   
   PHÂN TÍCH KẾT QUẢ: 
   - Hệ thống sẽ ngăn chặn (ERROR). 
   - Nguyên nhân: View này chứa các phép kết nối (JOIN) và truy vấn con (Subquery) 
     để tính toán giá trị mới nhất. Theo chuẩn SQL, đây là "Non-updatable View".
   - Ý nghĩa: Điều này đảm bảo Dashboard chỉ đóng vai trò "màn hình hiển thị", 
     không cho phép người dùng sửa đổi số liệu sinh tồn một cách tùy tiện, 
     bảo vệ tính minh bạch của lịch sử khám bệnh.
*/

-- =============================================================================
-- DỮ LIỆU KIỂM THỬ (TEST DATA)
-- =============================================================================

-- 1. Thêm bệnh nhân
INSERT INTO Patients (Patient_ID, Full_Name) VALUES ('BN001', N'Nguyễn Văn A'), ('BN002', N'Lê Thị B');

-- 2. Thêm nhật ký sinh tồn (Bệnh nhân A có 2 bản ghi, B chưa có)
INSERT INTO Vitals_Logs (Patient_ID, Heart_Rate, Blood_Pressure) VALUES ('BN001', 75, '120/80');
INSERT INTO Vitals_Logs (Patient_ID, Heart_Rate, Blood_Pressure) VALUES ('BN001', 130, '140/90'); -- Mới nhất, Critical

-- 3. Kiểm tra Dashboard
SELECT * FROM ER_Dashboard_View;

-- KẾT THÚC BÀI LÀM