-- Report_BusServiceCost_align_border.sql
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 140;
SET PAGESIZE 500;

DECLARE
  -- Outer cursor: list all buses
  CURSOR c_bus IS
    SELECT busid, bustype, busbrand, licenseplate
    FROM bus
    ORDER BY busid;

  -- Nested cursor: services for a given bus
  CURSOR c_service(p_busid VARCHAR2) IS
    SELECT s.servicetypeid,
           st.servicetype,
           s.servicedate,
           s.servicetime,
           s.serviceamount,
           s.servicestatus
    FROM service s
    LEFT JOIN servicetype st ON s.servicetypeid = st.servicetypeid
    WHERE s.busid = p_busid
    ORDER BY s.servicedate NULLS FIRST, s.servicetime NULLS FIRST;

  r_bus   c_bus%ROWTYPE;
  r_serv  c_service%ROWTYPE;

  v_bus_total     NUMBER := 0;
  v_bus_count     NUMBER := 0;
  v_overall_total NUMBER := 0;
  v_overall_count NUMBER := 0;

  -- column widths (tuned so "Total: " fits)
  w_typeid CONSTANT PLS_INTEGER := 10;   -- ServiceTypeId
  w_date   CONSTANT PLS_INTEGER := 14;  -- ServiceDate
  w_time   CONSTANT PLS_INTEGER := 8;   -- Time
  w_stype  CONSTANT PLS_INTEGER := 36;  -- ServiceType
  w_amount CONSTANT PLS_INTEGER := 20;  -- Amount column (includes space for "Total: ")

  v_total_width PLS_INTEGER := w_typeid + w_date + w_time + w_stype + w_amount;

  PROCEDURE print_sep IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('+' || RPAD('-', v_total_width, '-') || '+');
  END;

  PROCEDURE print_boxed(p_text VARCHAR2) IS
  BEGIN
    -- left-align the text inside the box
    DBMS_OUTPUT.PUT_LINE('|' || RPAD(p_text, v_total_width) || '|');
  END;

  PROCEDURE print_header IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(
      '|' ||
      RPAD('ServiceId', w_typeid) ||
      RPAD('Date', w_date) ||
      RPAD('Time', w_time) ||
      RPAD('Service Type', w_stype) ||
      LPAD('Amount', w_amount) || '|'
    );
  END;

  PROCEDURE print_service_row(p_typeid VARCHAR2, p_date VARCHAR2, p_time VARCHAR2, p_type VARCHAR2, p_amount NUMBER) IS
    v_amount_str VARCHAR2(100);
    v_line VARCHAR2(4000);
  BEGIN
    v_amount_str := TO_CHAR(NVL(p_amount,0),'FM999,999,990.00');

    v_line := '|' ||
              RPAD(NVL(p_typeid,'-'), w_typeid) ||
              RPAD(NVL(p_date,'-'), w_date) ||
              RPAD(NVL(p_time,'-'), w_time) ||
              RPAD(SUBSTR(NVL(p_type,'-'),1,w_stype), w_stype) ||
              LPAD(v_amount_str, w_amount) || '|';

    -- Ensure exact width (debug safety) - optionally trim/pad:
    IF LENGTH(v_line) <> v_total_width + 2 THEN
      v_line := SUBSTR(v_line || RPAD(' ', v_total_width+2), 1, v_total_width+2);
    END IF;

    DBMS_OUTPUT.PUT_LINE(v_line);
  END;

  PROCEDURE print_services_and_total_line(p_count NUMBER, p_total NUMBER) IS
    v_left  VARCHAR2(4000);
    v_right_formatted VARCHAR2(4000);
    v_left_padded VARCHAR2(4000);
    v_right     VARCHAR2(4000);
    v_line VARCHAR2(4000);
  BEGIN
    v_left := 'Services: ' || TO_CHAR(p_count);
    v_right_formatted := 'Total: ' || TO_CHAR(NVL(p_total,0),'FM999,999,990.00');

    -- left area gets v_total_width - w_amount chars
    v_left_padded := RPAD(v_left, v_total_width - w_amount);

    -- right area is right-aligned in w_amount width
    v_right := LPAD(v_right_formatted, w_amount);

    v_line := '|' || v_left_padded || v_right || '|';

    -- safety ensure exact total width
    IF LENGTH(v_line) <> v_total_width + 2 THEN
      v_line := SUBSTR(v_line || RPAD(' ', v_total_width+2), 1, v_total_width+2);
    END IF;

    DBMS_OUTPUT.PUT_LINE(v_line);
  END;

BEGIN
  -- Title
  print_sep;
  print_boxed('TOTAL SERVICE COST REPORT (All time)');
  print_sep;
  DBMS_OUTPUT.PUT_LINE('');

  FOR r_bus IN c_bus LOOP
    v_bus_total := 0;
    v_bus_count := 0;

    -- Bus header (one boxed line)
    print_sep;
    print_boxed('Bus ID : ' || r_bus.busid || '   Brand: ' || NVL(r_bus.busbrand,'-') || '   Type: ' || NVL(r_bus.bustype,'-') || '   Plate: ' || NVL(r_bus.licenseplate,'-'));
    print_sep;
    print_header;
    print_sep;

    OPEN c_service(r_bus.busid);
    LOOP
      FETCH c_service INTO r_serv;
      EXIT WHEN c_service%NOTFOUND;

      -- format date/time for display
      DECLARE
        v_dt VARCHAR2(30);
        v_tm VARCHAR2(30);
      BEGIN
        IF r_serv.servicedate IS NOT NULL THEN
          v_dt := TO_CHAR(r_serv.servicedate,'DD-MON-YYYY');
        ELSE
          v_dt := 'N/A';
        END IF;
        v_tm := NVL(r_serv.servicetime,'N/A');

        print_service_row(r_serv.servicetypeid, v_dt, v_tm, r_serv.servicetype, r_serv.serviceamount);

        v_bus_total := v_bus_total + NVL(r_serv.serviceamount,0);
        v_bus_count := v_bus_count + 1;
      END;
    END LOOP;
    CLOSE c_service;

    IF v_bus_count = 0 THEN
      print_boxed('No services found for this bus.');
    END IF;

    print_sep;
    -- Print services count and total on the same line (left and right aligned)
    print_services_and_total_line(v_bus_count, v_bus_total);
    print_sep;
    DBMS_OUTPUT.PUT_LINE(CHR(10));

    v_overall_total := v_overall_total + v_bus_total;
    v_overall_count := v_overall_count + v_bus_count;
  END LOOP;

  -- overall summary
  print_sep;
  print_boxed('OVERALL SUMMARY');
  print_sep;
  print_services_and_total_line(v_overall_count, v_overall_total);
  print_sep;

EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
END;
/
