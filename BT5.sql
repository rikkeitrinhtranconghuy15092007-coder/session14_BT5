-- =============================================
-- PROCEDURE PHỤ: Tìm giường trống
-- =============================================
DROP PROCEDURE IF EXISTS FindEmptyBed;

DELIMITER //
CREATE PROCEDURE FindEmptyBed(
    IN  p_department_id INT,
    OUT p_bed_id        INT,
    OUT p_found         BOOLEAN
)
BEGIN
    SET p_found = FALSE;
    SET p_bed_id = NULL;

    SELECT bed_id INTO p_bed_id
    FROM Beds 
    WHERE department_id = p_department_id 
      AND patient_id IS NULL
    LIMIT 1;

    IF p_bed_id IS NOT NULL THEN
        SET p_found = TRUE;
    END IF;
END //
DELIMITER ;


-- =============================================
-- PROCEDURE MASTER: Nhập viện khẩn cấp
-- =============================================
DROP PROCEDURE IF EXISTS EmergencyAdmission;

DELIMITER //
CREATE PROCEDURE EmergencyAdmission(
    IN  p_patient_id      INT,
    IN  p_doctor_id       INT,
    IN  p_admission_time  DATETIME,
    IN  p_department_id   INT,
    OUT p_message         VARCHAR(150)
)
BEGIN
    DECLARE v_bed_id INT;
    DECLARE v_found  BOOLEAN;
    DECLARE v_exists INT;

    -- Handler bắt lỗi hệ thống
    DECLARE EXIT HANDLER FOR SQLEXCEPTION 
    BEGIN
        ROLLBACK;
        SET p_message = 'Lỗi hệ thống: Giao dịch bị hủy';
        RESIGNAL;
    END;

    START TRANSACTION;

    -- Kiểm tra 1: Bệnh nhân đang nội trú?
    SELECT COUNT(*) INTO v_exists
    FROM Beds 
    WHERE patient_id = p_patient_id;

    IF v_exists > 0 THEN
        ROLLBACK;
        SET p_message = 'Từ chối: Bệnh nhân đang lưu trú';
    ELSE
        -- Kiểm tra 2: Khoa có tồn tại?
        SELECT COUNT(*) INTO v_exists
        FROM Departments 
        WHERE department_id = p_department_id;

        IF v_exists = 0 THEN
            ROLLBACK;
            SET p_message = 'Lỗi: Khoa không tồn tại';
        ELSE
            -- Gọi Procedure phụ tìm giường trống
            CALL FindEmptyBed(p_department_id, v_bed_id, v_found);

            -- Kiểm tra 3: Có giường trống?
            IF v_found = FALSE THEN
                ROLLBACK;
                SET p_message = 'Từ chối: Khoa hiện đã hết giường';
            ELSE
                -- Tạo lịch khám (Appointment)
                INSERT INTO Appointments (patient_id, doctor_id, appointment_time, department_id, status)
                VALUES (p_patient_id, p_doctor_id, p_admission_time, p_department_id, 'Admitted');

                -- Gán giường
                UPDATE Beds 
                SET patient_id = p_patient_id 
                WHERE bed_id = v_bed_id;

                COMMIT;
                SET p_message = CONCAT('Nhập viện khẩn cấp thành công. Giường số: ', v_bed_id);
            END IF;
        END IF;
    END IF;
END //
DELIMITER ;

SET @msg = '';

-- Test 1: Nhập viện thành công
CALL EmergencyAdmission(1, 101, NOW(), 1, @msg);
SELECT @msg AS Ket_qua;

-- Test 2: Hết giường trống
CALL EmergencyAdmission(2, 102, NOW(), 999, @msg);   -- Khoa hết giường
SELECT @msg AS Ket_qua;

-- Test 3: Bệnh nhân đang nội trú
CALL EmergencyAdmission(3, 103, NOW(), 1, @msg);     -- Đang có giường
SELECT @msg AS Ket_qua;

-- Test 4: Khoa không tồn tại
CALL EmergencyAdmission(4, 104, NOW(), 9999, @msg);
SELECT @msg AS Ket_qua;