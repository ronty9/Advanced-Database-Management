CREATE OR REPLACE PROCEDURE prc_insert_staff (
    p_staffid        IN Staff.StaffId%TYPE,
    p_stafffirstname IN Staff.StaffFirstName%TYPE,
    p_stafflastname  IN Staff.StaffLastName%TYPE,
    p_staffbirthdate IN VARCHAR2, -- Accept as string for flexibility
    p_staffic        IN Staff.StaffIc%TYPE,
    p_staffemail     IN Staff.StaffEmail%TYPE,
    p_staffphoneno   IN Staff.StaffPhoneNo%TYPE,
    p_staffsalary    IN Staff.StaffSalary%TYPE,
    p_staffrole      IN Staff.StaffRole%TYPE
) IS
    -- normalized local variables
    v_staffid        VARCHAR2(20)  := UPPER(TRIM(NVL(p_staffid,'')));
    v_stafffirstname VARCHAR2(100) := INITCAP(TRIM(NVL(p_stafffirstname,'')));
    v_stafflastname  VARCHAR2(100) := INITCAP(TRIM(NVL(p_stafflastname,'')));
    v_staffbirthdate DATE;
    v_staffic        VARCHAR2(40)  := TRIM(NVL(p_staffic,''));      -- fixed: removed extra ')'
    v_staffemail     VARCHAR2(100) := LOWER(TRIM(NVL(p_staffemail,'')));
    v_staffphoneno   VARCHAR2(40)  := TRIM(NVL(p_staffphoneno,'')); -- fixed: removed extra ')'
    v_staffsalary    NUMBER(12,2)  := NVL(p_staffsalary,0);
    v_staffrole      VARCHAR2(100) := INITCAP(TRIM(NVL(p_staffrole,'')));

    -- formatting constants for boxed output
    c_width      CONSTANT PLS_INTEGER := 76; -- total box width including borders
    c_inner      CONSTANT PLS_INTEGER := c_width - 4; -- space for text between "| " and " |"

    top_border   VARCHAR2(200) := '+' || RPAD('-', c_width - 2, '-') || '+';
    line_sep     VARCHAR2(200) := '|' || RPAD('-', c_width - 2, '-') || '|';

    -- helper to create a left-aligned boxed line
    FUNCTION box_line(p_text VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN '|' || ' ' || RPAD(SUBSTR(NVL(p_text,''),1,c_inner), c_inner, ' ') || ' ' || '|';
    END;
BEGIN
    -- parse birthdate (user-friendly error if it fails)
    BEGIN
        v_staffbirthdate := TO_DATE(p_staffbirthdate, 'YYYY-MM-DD');
    EXCEPTION
        WHEN OTHERS THEN
            RAISE_APPLICATION_ERROR(-20001, 'Invalid birth date format. Use YYYY-MM-DD.');
    END;

    -- perform the insert (normalization applied here; trigger will do full validation)
    INSERT INTO Staff (
        StaffId, StaffFirstName, StaffLastName, StaffBirthDate,
        StaffIc, StaffEmail, StaffPhoneNo, StaffSalary, StaffRole
    ) VALUES (
        v_staffid, v_stafffirstname, v_stafflastname, v_staffbirthdate,
        v_staffic, v_staffemail, v_staffphoneno, v_staffsalary, v_staffrole
    );

    COMMIT;

    -- boxed output
    DBMS_OUTPUT.PUT_LINE(top_border);
    DBMS_OUTPUT.PUT_LINE(box_line('Insert New Staff Record'));
    DBMS_OUTPUT.PUT_LINE(line_sep);
    DBMS_OUTPUT.PUT_LINE(box_line('Successfully inserted staff record:'));
    DBMS_OUTPUT.PUT_LINE(line_sep);

    DBMS_OUTPUT.PUT_LINE(box_line('> Staff ID       : ' || v_staffid));
    DBMS_OUTPUT.PUT_LINE(box_line('> First Name     : ' || v_stafffirstname));
    DBMS_OUTPUT.PUT_LINE(box_line('> Last Name      : ' || v_stafflastname));
    DBMS_OUTPUT.PUT_LINE(box_line('> Birth Date     : ' || TO_CHAR(v_staffbirthdate,'YYYY-MM-DD')));
    DBMS_OUTPUT.PUT_LINE(box_line('> IC Number      : ' || v_staffic));
    DBMS_OUTPUT.PUT_LINE(box_line('> Email          : ' || v_staffemail));
    DBMS_OUTPUT.PUT_LINE(box_line('> Phone Number   : ' || v_staffphoneno));
    DBMS_OUTPUT.PUT_LINE(box_line('> Salary         : RM ' || TO_CHAR(v_staffsalary,'FM9,990.00')));
    DBMS_OUTPUT.PUT_LINE(box_line('> Role           : ' || v_staffrole));

    DBMS_OUTPUT.PUT_LINE(line_sep);
    DBMS_OUTPUT.PUT_LINE(top_border);

EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
        ROLLBACK;
        RAISE_APPLICATION_ERROR(-20013, 'Duplicate Staff ID (already exists).');
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END prc_insert_staff;
/

-- EXEC prc_insert_staff('ST0061','Mo Kao','Ang','2004-12-27','041227-10-5678','angmokao@gmail.com','0137231852',4300.00,'Operation Manager');
-- EXEC prc_insert_staff('ST0062','Mo Kao','Ang','2004-12-27','041227-10-5','angmokao@gmail.com','0137231852',4300.00,'Operation Manager');
