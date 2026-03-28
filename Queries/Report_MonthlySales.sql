SET SERVEROUTPUT ON ;
SET LINESIZE 160;
SET PAGESIZE 500;

CREATE OR REPLACE PROCEDURE prc_monthly_sales_report (p_month IN VARCHAR2 DEFAULT NULL) IS
  ------------------------------------------------------------------
  -- Columns / vars
  ------------------------------------------------------------------
  v_month           VARCHAR2(7);
  v_total_monthly   NUMBER(15,2) := 0;
  v_overall_total   NUMBER(15,2) := 0;

  -- payment row
  v_paymentId       Payment.PaymentId%TYPE;
  v_reservationId   Payment.ReservationId%TYPE;
  v_amount          Payment.PaymentAmount%TYPE;
  v_paydate         Payment.PaymentDate%TYPE;
  v_method          Payment.PaymentMethod%TYPE;

  -- formatting
  c_line_width CONSTANT PLS_INTEGER := 102;  -- interior width
  v_row VARCHAR2(2000);
  v_len NUMBER;
  v_needed NUMBER;

  ------------------------------------------------------------------
  -- Collections for monthly subtotals (preserve order)
  ------------------------------------------------------------------
  TYPE month_tab_t IS TABLE OF NUMBER INDEX BY VARCHAR2(7);
  v_month_totals month_tab_t;

  TYPE month_list_t IS TABLE OF VARCHAR2(7);
  v_month_list month_list_t := month_list_t();

  ------------------------------------------------------------------
  -- Cursors
  ------------------------------------------------------------------
  CURSOR c_months (p_month_in IN VARCHAR2) IS
    SELECT TO_CHAR(PaymentDate,'YYYY-MM') AS sales_month
    FROM Payment
    WHERE PaymentDate IS NOT NULL
      AND (p_month_in IS NULL OR TO_CHAR(PaymentDate,'YYYY-MM') = p_month_in)
    GROUP BY TO_CHAR(PaymentDate,'YYYY-MM')
    ORDER BY sales_month;

  CURSOR c_sales (p_month_cursor IN VARCHAR2) IS
    SELECT PaymentId, ReservationId, PaymentAmount, PaymentDate, PaymentMethod
    FROM Payment
    WHERE TO_CHAR(PaymentDate,'YYYY-MM') = p_month_cursor
    ORDER BY PaymentDate, PaymentId;

  ------------------------------------------------------------------
  -- Helpers
  ------------------------------------------------------------------
  PROCEDURE put_sep(ch IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('+' || RPAD(ch, c_line_width, ch) || '+');
  END;

  PROCEDURE print_row(raw IN VARCHAR2) IS
  BEGIN
    v_row := raw;
    v_len := LENGTH(v_row);
    v_needed := (c_line_width + 2) - v_len; -- includes both borders
    IF v_needed > 0 THEN
      v_row := v_row || RPAD(' ', v_needed);
    ELSIF v_needed < 0 THEN
      v_row := SUBSTR(v_row, 1, c_line_width + 2);
    END IF;
    DBMS_OUTPUT.PUT_LINE(v_row);
  END;

  PROCEDURE print_row_right(left_txt IN VARCHAR2, right_txt IN VARCHAR2) IS
    inner_len PLS_INTEGER := c_line_width - 1;
    middle VARCHAR2(2000);
    pad_len PLS_INTEGER;
    l_left  VARCHAR2(1000) := NVL(left_txt,'');
    l_right VARCHAR2(1000) := NVL(right_txt,'');
  BEGIN
    pad_len := inner_len - LENGTH(l_left) - LENGTH(l_right);
    IF pad_len < 1 THEN
      IF LENGTH(l_left) > inner_len - LENGTH(l_right) THEN
        l_left := SUBSTR(l_left, 1, GREATEST(0, inner_len - LENGTH(l_right)));
      END IF;
      pad_len := 1;
    END IF;
    middle := l_left || RPAD(' ', pad_len) || l_right;
    print_row('| ' || RPAD(middle, inner_len) || '|');
  END;
BEGIN
  ----------------------------------------------------------------
  -- Header
  ----------------------------------------------------------------
  put_sep('=');
  print_row('|                                  MONTHLY SALES REPORT - STATION                                      |');
  put_sep('=');

  IF p_month IS NOT NULL THEN
    print_row('| ' || RPAD('Reporting : Month = ' || p_month, c_line_width-1) || '|');
  ELSE
    print_row('| ' || RPAD('Reporting : All months', c_line_width-1) || '|');
  END IF;
  print_row('| ' || RPAD('Filter    : pass YYYY-MM to p_month to limit report, or NULL for all months', c_line_width-1) || '|');
  print_row_right('Summary: grouped by month', 'Generated: ' || TO_CHAR(SYSDATE,'DD-MON-YYYY HH24:MI:SS'));
  put_sep('=');
  DBMS_OUTPUT.PUT_LINE(CHR(10));

  ----------------------------------------------------------------
  -- Detail by month
  ----------------------------------------------------------------
  OPEN c_months(p_month);
  LOOP
    FETCH c_months INTO v_month;
    EXIT WHEN c_months%NOTFOUND;

    -- keep month order and subtotal
    v_month_list.EXTEND;
    v_month_list(v_month_list.COUNT) := v_month;

    put_sep('=');
    print_row('| ' || RPAD('Sales Month: ' || NVL(v_month,'-'), c_line_width-1) || '|');
    put_sep('-');

    -- column header
    v_row := '| ' || RPAD('PAYMENT_ID',14) || ' | ' || RPAD('RESERVATION_ID',16) || ' | ' ||
             RPAD('AMOUNT(RM)',14) || ' | ' || RPAD('PAYMENT_DATE',12) || ' | ' || RPAD('METHOD',20) || ' |';
    print_row(v_row);
    put_sep('-');

    v_total_monthly := 0;
    OPEN c_sales(v_month);
    LOOP
      FETCH c_sales INTO v_paymentId, v_reservationId, v_amount, v_paydate, v_method;
      EXIT WHEN c_sales%NOTFOUND;

      v_row := '| ' ||
               RPAD(NVL(TO_CHAR(v_paymentId),'-'),14) || ' | ' ||
               RPAD(NVL(TO_CHAR(v_reservationId),'-'),16) || ' | ' ||
               RPAD(TO_CHAR(NVL(v_amount,0),'FM999,999,990.00'),14) || ' | ' ||
               RPAD(NVL(TO_CHAR(v_paydate,'YYYY-MM-DD'),'-'),14) || ' | ' ||
               RPAD(NVL(v_method,'-'),30) || ' |';
      print_row(v_row);

      v_total_monthly := v_total_monthly + NVL(v_amount,0);
    END LOOP;
    CLOSE c_sales;

    v_month_totals(v_month) := v_total_monthly;

    put_sep('-');
    print_row('| ' || RPAD('Total for ' || v_month || ' : RM ' ||
               TO_CHAR(v_total_monthly,'FM999,999,990.00'), c_line_width-1) || '|');
    put_sep('=');

    v_overall_total := v_overall_total + v_total_monthly;
    DBMS_OUTPUT.PUT_LINE(CHR(10));
  END LOOP;
  CLOSE c_months;

  ----------------------------------------------------------------
  -- Final box: MONTHLY SUBTOTALS (inside OVERALL SALES TOTAL box)
  ----------------------------------------------------------------
  put_sep('=');
  print_row('| ' || RPAD('OVERALL SALES TOTAL', c_line_width-1) || '|');
  put_sep('-');

  IF v_month_list.COUNT > 0 THEN
    -- header inside the same box
    print_row_right('MONTH', 'SUBTOTAL (RM)');
    put_sep('-');

    FOR i IN 1 .. v_month_list.COUNT LOOP
      DECLARE
        m   VARCHAR2(7) := v_month_list(i);
        amt NUMBER      := NVL(v_month_totals(m),0);
      BEGIN
        print_row_right(' ' || m, 'RM ' || TO_CHAR(amt,'FM999,999,990.00'));
      END;
    END LOOP;

    put_sep('-');
  ELSE
    print_row('| ' || RPAD('No data available', c_line_width-1) || '|');
    put_sep('-');
  END IF;

  -- overall total line at the bottom of the same box
  print_row('| ' || RPAD('Overall Total : RM ' ||
              TO_CHAR(v_overall_total,'FM999,999,990.00'), c_line_width-1) || '|');
  put_sep('=');
  print_row('============================================ End Of Report =============================================');

EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
    BEGIN
      IF c_months%ISOPEN THEN CLOSE c_months; END IF;
    EXCEPTION WHEN OTHERS THEN NULL;
    END;
END prc_monthly_sales_report;
/

-- EXEC prc_monthly_sales_report;
-- EXEC prc_monthly_sales_report('2025-04');