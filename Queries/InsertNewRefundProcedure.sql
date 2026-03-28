CREATE OR REPLACE PROCEDURE prc_insert_refund (
    p_refundid   IN VARCHAR2,
    p_reason     IN VARCHAR2,
    p_amt        IN NUMBER,
    p_date       IN VARCHAR2,  -- expect 'YYYY-MM-DD'
    p_time       IN VARCHAR2,
    p_status     IN VARCHAR2
) IS
  -- locals (buffers sized generously to avoid "buffer too small")
  v_refundid   VARCHAR2(64)  := UPPER(TRIM(NVL(p_refundid,'')));
  v_reason     VARCHAR2(4000) := TRIM(NVL(p_reason,''));
  v_amt        NUMBER(15,2)  := NVL(p_amt,0);
  v_date_d     DATE;
  v_time       VARCHAR2(32)  := TRIM(NVL(p_time,''));
  v_status     VARCHAR2(32)  := INITCAP(TRIM(NVL(p_status,'')));

  -- box formatting
  v_box_width  CONSTANT PLS_INTEGER := 72; -- inner width between '|' chars
  v_top        VARCHAR2(32767) := '+' || RPAD('-', v_box_width, '-') || '+';
  v_sep        VARCHAR2(32767) := '|' || RPAD('-', v_box_width, '-') || '|';
  v_empty      VARCHAR2(32767) := '|' || RPAD(' ', v_box_width, ' ') || '|';

  -- custom exceptions
  e_bad_date   EXCEPTION;
  e_bad_amt    EXCEPTION;
  e_bad_id     EXCEPTION;
  e_bad_status EXCEPTION;
BEGIN
  -- parse/validate date (YYYY-MM-DD)
  BEGIN
    v_date_d := TO_DATE(p_date, 'YYYY-MM-DD');
  EXCEPTION
    WHEN OTHERS THEN
      RAISE e_bad_date;
  END;

  -- validations
  IF v_refundid IS NULL OR v_refundid = '' THEN
    RAISE_APPLICATION_ERROR(-20050, 'RefundId is required.');
  END IF;

  -- Expect something like RF0001 (two letters + digits) - adjust regex if your pattern differs
  IF NOT REGEXP_LIKE(v_refundid, '^[A-Za-z]{2}\d{3,}$') THEN
    RAISE e_bad_id;
  END IF;

  IF v_amt <= 0 THEN
    RAISE e_bad_amt;
  END IF;

  IF v_status IS NULL OR v_status = '' THEN
    RAISE_APPLICATION_ERROR(-20054, 'Refund status is required.');
  END IF;

  -- Accept a small set of status values (case-insensitive). Add/remove as required.
  IF NOT (UPPER(v_status) IN ('SUCCESS','FAILED','PENDING','FAIL','SUCCESSFUL')) THEN
    RAISE e_bad_status;
  END IF;

  -- perform insert using exact table column names in your dataset
  INSERT INTO Refund (
    RefundId,
    RefundReason,
    RefundAmt,
    RefundDate,
    RefundTime,
    Refundstatus
  ) VALUES (
    v_refundid,
    v_reason,
    v_amt,
    v_date_d,
    v_time,
    v_status
  );

  COMMIT;

  -- neat boxed output (right border aligned)
  DBMS_OUTPUT.PUT_LINE(v_top);
  DBMS_OUTPUT.PUT_LINE('|' || RPAD(' Insert New Refund Record', v_box_width, ' ') || '|');
  DBMS_OUTPUT.PUT_LINE(v_top);
  DBMS_OUTPUT.PUT_LINE('|' || RPAD(' Successfully inserted refund record:', v_box_width, ' ') || '|');
  DBMS_OUTPUT.PUT_LINE(v_empty);

  DBMS_OUTPUT.PUT_LINE('|' || RPAD(' > Refund ID   : ' || v_refundid, v_box_width, ' ') || '|');
  DBMS_OUTPUT.PUT_LINE('|' || RPAD(' > Reason      : ' || SUBSTR(v_reason,1, v_box_width-20), v_box_width, ' ') || '|');
  DBMS_OUTPUT.PUT_LINE('|' || RPAD(' > Amount (RM) : ' || TO_CHAR(v_amt,'FM999,999,990.00'), v_box_width, ' ') || '|');
  DBMS_OUTPUT.PUT_LINE('|' || RPAD(' > Date        : ' || TO_CHAR(v_date_d,'YYYY-MM-DD'), v_box_width, ' ') || '|');
  DBMS_OUTPUT.PUT_LINE('|' || RPAD(' > Time        : ' || v_time, v_box_width, ' ') || '|');
  DBMS_OUTPUT.PUT_LINE('|' || RPAD(' > Status      : ' || v_status, v_box_width, ' ') || '|');

  DBMS_OUTPUT.PUT_LINE(v_empty);
  DBMS_OUTPUT.PUT_LINE(v_top);
  DBMS_OUTPUT.PUT_LINE('|' || RPAD(' Operation completed successfully.', v_box_width, ' ') || '|');
  DBMS_OUTPUT.PUT_LINE(v_top);

EXCEPTION
  WHEN e_bad_date THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Error: Invalid refund date. Please use YYYY-MM-DD format.');
    RAISE_APPLICATION_ERROR(-20051,'Invalid refund date format.');

  WHEN e_bad_amt THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Error: Refund amount must be > 0.');
    RAISE_APPLICATION_ERROR(-20052,'Refund amount invalid.');

  WHEN e_bad_id THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Error: RefundId format invalid (expected like RF0001).');
    RAISE_APPLICATION_ERROR(-20053,'RefundId format invalid.');

  WHEN e_bad_status THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Error: Refund status invalid. Allowed: Success, Failed, Pending.');
    RAISE_APPLICATION_ERROR(-20055,'Refund status invalid.');

  WHEN DUP_VAL_ON_INDEX THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Error: RefundId already exists.');
    RAISE_APPLICATION_ERROR(-20056,'Duplicate RefundId.');

  WHEN OTHERS THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Unexpected error inserting refund record: ' || SQLERRM);
    RAISE;
END prc_insert_refund;
/

-- EXEC prc_insert_refund('RF0065','Changed plan',45.00,TO_DATE('2025-07-22','YYYY-MM-DD'),'11:20','Success');