CREATE OR REPLACE TRIGGER trg_staff_validate
BEFORE INSERT OR UPDATE ON Staff
FOR EACH ROW
DECLARE
  v_staffid   VARCHAR2(100) := NVL(:NEW.StaffId, '');
  v_first     VARCHAR2(4000) := NVL(:NEW.StaffFirstName, '');
  v_last      VARCHAR2(4000) := NVL(:NEW.StaffLastName, '');
  v_ic        VARCHAR2(50) := NVL(:NEW.StaffIc, '');
  v_email     VARCHAR2(4000) := NVL(:NEW.StaffEmail, '');
  v_phone     VARCHAR2(50) := NVL(:NEW.StaffPhoneNo, '');
  v_salary    NUMBER := NVL(:NEW.StaffSalary, 0);
  v_birth     DATE := :NEW.StaffBirthDate;
BEGIN
  -- StaffId required and format 2 letters + 4 digits e.g. ST0001
  IF TRIM(v_staffid) IS NULL THEN
    RAISE_APPLICATION_ERROR(-20020, 'StaffId is required.');
  END IF;
  IF NOT REGEXP_LIKE(UPPER(TRIM(v_staffid)), '^[A-Z]{2}[0-9]{4}$') THEN
    RAISE_APPLICATION_ERROR(-20021, 'StaffId must be 2 letters followed by 4 digits (e.g. ST0001).');
  END IF;

  -- First/Last name required
  IF TRIM(v_first) IS NULL THEN
    RAISE_APPLICATION_ERROR(-20022, 'Staff first name is required.');
  END IF;
  IF TRIM(v_last) IS NULL THEN
    RAISE_APPLICATION_ERROR(-20023, 'Staff last name is required.');
  END IF;

  -- IC required and format YYMMDD-SS-NNNN
  IF TRIM(v_ic) IS NULL THEN
    RAISE_APPLICATION_ERROR(-20024, 'Staff IC is required.');
  END IF;
  IF NOT REGEXP_LIKE(TRIM(v_ic), '^\d{6}-\d{2}-\d{4}$') THEN
    RAISE_APPLICATION_ERROR(-20025, 'Staff IC must be in format YYMMDD-SS-NNNN.');
  END IF;

  -- Email required and restrict to gmail.com (per original rules)
  IF TRIM(v_email) IS NULL THEN
    RAISE_APPLICATION_ERROR(-20026, 'Staff email is required.');
  END IF;
  IF NOT REGEXP_LIKE(LOWER(TRIM(v_email)), '^[a-z0-9._%+-]+@gmail\.com$') THEN
    RAISE_APPLICATION_ERROR(-20027, 'Staff email must be a valid @gmail.com address.');
  END IF;

  -- Phone required and Malaysian mobile format 01Xxxxxxxxx (9-10 digits after 0)
  IF TRIM(v_phone) IS NULL THEN
    RAISE_APPLICATION_ERROR(-20028, 'Staff phone number is required.');
  END IF;
  IF NOT REGEXP_LIKE(TRIM(v_phone), '^01[0-9]{8,9}$') THEN
    RAISE_APPLICATION_ERROR(-20029, 'Staff phone must be Malaysian mobile format (e.g. 0101234567 or 01123456789).');
  END IF;

  -- Salary non-negative
  IF v_salary < 0 THEN
    RAISE_APPLICATION_ERROR(-20030, 'Staff salary must be non-negative.');
  END IF;

  -- Birthdate must exist and not be in future
  IF v_birth IS NULL THEN
    RAISE_APPLICATION_ERROR(-20031, 'Staff birth date is required.');
  END IF;
  IF v_birth > TRUNC(SYSDATE) THEN
    RAISE_APPLICATION_ERROR(-20032, 'Staff birth date cannot be in the future.');
  END IF;

  -- Additional policy: enforce reasonable length limits (optional)
  IF LENGTH(v_first) > 50 OR LENGTH(v_last) > 50 THEN
    RAISE_APPLICATION_ERROR(-20033, 'Name too long (max 50 chars).');
  END IF;

  -- If we reach here, validation passed; allow operation to continue.
END trg_staff_validate;
/