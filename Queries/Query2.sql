-- schedule_occupancy_week_boxed_fixed_v2.sql
SET FEEDBACK OFF
SET VERIFY OFF
SET TRIMSPOOL ON
SET TRIMOUT ON
SET WRAP OFF
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 1000
SET PAGESIZE 200


PROMPT +===========================================================================================================+
PROMPT |                                Weekly Occupancy rate per schedule                                         |
PROMPT +===========================================================================================================+


DECLARE
  -- column widths (tweak if you have longer Route/Departure text)
  w_sched   CONSTANT PLS_INTEGER := 12;   
  w_route   CONSTANT PLS_INTEGER := 18; 
  w_depart  CONSTANT PLS_INTEGER := 22;  
  w_sold    CONSTANT PLS_INTEGER := 6;  
  w_cap     CONSTANT PLS_INTEGER := 7; 
  w_occ     CONSTANT PLS_INTEGER := 8; 
  w_rev     CONSTANT PLS_INTEGER := 13;  

  CURSOR c_rows IS
    SELECT sc.ScheduleId,
           sc.Route,
           sc.DepartureDisplay AS Departure,
           NVL(tw.tickets_sold,0) AS Sold,
           NVL(b.BusCapacity,0)   AS Capacity,
           CASE WHEN NVL(b.BusCapacity,0) <= 0 THEN 0
                ELSE ROUND( (NVL(tw.tickets_sold,0) / b.BusCapacity) * 100, 2) END AS Occupancy,
           NVL(tw.revenue,0) AS Revenue
    FROM (
      SELECT s.ScheduleId,
             s.Route,
             s.DepartureTime AS DepartureTime_raw,
             CASE
               WHEN REGEXP_LIKE(TO_CHAR(s.DepartureTime),'^\d{1,2}:\d{2}$') THEN LPAD(TO_CHAR(s.DepartureTime),5,'0')
               WHEN REGEXP_LIKE(TO_CHAR(s.DepartureTime),'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}$') THEN
                    TO_CHAR(TO_DATE(TO_CHAR(s.DepartureTime),'YYYY-MM-DD HH24:MI'),'DD-MON-YYYY HH24:MI')
               WHEN REGEXP_LIKE(TO_CHAR(s.DepartureTime),'^\d{2}/\d{2}/\d{4} \d{2}:\d{2}$') THEN
                    TO_CHAR(TO_DATE(TO_CHAR(s.DepartureTime),'DD/MM/YYYY HH24:MI'),'DD-MON-YYYY HH24:MI')
               ELSE
                    TO_CHAR(s.DepartureTime,'DD-MON-YYYY HH24:MI')
             END AS DepartureDisplay,
             CASE
               WHEN REGEXP_LIKE(TO_CHAR(s.DepartureTime),'^\d{1,2}:\d{2}$') THEN
                 (TO_NUMBER(SUBSTR(LPAD(TO_CHAR(s.DepartureTime),5,'0'),1,2)) * 60)
                 + TO_NUMBER(SUBSTR(LPAD(TO_CHAR(s.DepartureTime),5,'0'),4,2))
               WHEN REGEXP_LIKE(TO_CHAR(s.DepartureTime),'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}$') THEN
                 (TO_NUMBER(SUBSTR(TO_CHAR(s.DepartureTime),12,2)) * 60)
                 + TO_NUMBER(SUBSTR(TO_CHAR(s.DepartureTime),15,2))
               WHEN REGEXP_LIKE(TO_CHAR(s.DepartureTime),'^\d{2}/\d{2}/\d{4} \d{2}:\d{2}$') THEN
                 (TO_NUMBER(SUBSTR(TO_CHAR(s.DepartureTime),12,2)) * 60)
                 + TO_NUMBER(SUBSTR(TO_CHAR(s.DepartureTime),15,2))
               ELSE
                 (TO_NUMBER(TO_CHAR(s.DepartureTime,'HH24')) * 60)
                 + TO_NUMBER(TO_CHAR(s.DepartureTime,'MI'))
             END AS depart_minutes,
             s.BusId
      FROM Schedule s
    ) sc
    LEFT JOIN (
      SELECT ScheduleId,
             COUNT(*) AS tickets_sold,
             SUM(NVL(TicketAmount,0)) AS revenue
      FROM Ticket
      WHERE (
            '&p_start_date' = ''
         OR TicketDate BETWEEN TO_DATE('2025-05-05','YYYY-MM-DD')
                          AND TO_DATE('2025-05-11','YYYY-MM-DD') + 6
      )
      GROUP BY ScheduleId
    ) tw ON tw.ScheduleId = sc.ScheduleId
    LEFT JOIN Bus b ON sc.BusId = b.BusId
    ORDER BY sc.depart_minutes NULLS LAST, sc.ScheduleId;

  rec c_rows%ROWTYPE;

  v_total_sold     NUMBER := 0;
  v_total_capacity NUMBER := 0;
  v_total_revenue  NUMBER := 0;

  FUNCTION sep_line RETURN VARCHAR2 IS
    s VARCHAR2(2000) := '+';
  BEGIN
    s := s || RPAD('-', w_sched + 2, '-') || '+';
    s := s || RPAD('-', w_route + 2, '-') || '+';
    s := s || RPAD('-', w_depart + 2, '-') || '+';
    s := s || RPAD('-', w_sold  + 2, '-') || '+';
    s := s || RPAD('-', w_cap   + 2, '-') || '+';
    s := s || RPAD('-', w_occ   + 2, '-') || '+';
    s := s || RPAD('-', w_rev   + 2, '-') || '+';
    RETURN s;
  END;

  PROCEDURE print_header IS
    h VARCHAR2(2000);
  BEGIN
    DBMS_OUTPUT.PUT_LINE(sep_line);
    h := '|' ||
         ' ' || RPAD('Schedule ID', w_sched) || ' ' || '|' ||
         ' ' || RPAD('Route', w_route) || ' ' || '|' ||
         ' ' || RPAD('Departure', w_depart) || ' ' || '|' ||
         ' ' || RPAD('Sold', w_sold) || ' ' || '|' ||
         ' ' || RPAD('Capacity', w_cap) || ' ' || '|' ||
         ' ' || RPAD('Occup.%', w_occ) || ' ' || '|' ||
         ' ' || RPAD('Revenue', w_rev) || ' ' || '|';
    DBMS_OUTPUT.PUT_LINE(h);
    DBMS_OUTPUT.PUT_LINE(sep_line);
  END;

  PROCEDURE print_row(
    p_sched VARCHAR2, p_route VARCHAR2, p_depart VARCHAR2,
    p_sold NUMBER, p_cap NUMBER, p_occ NUMBER, p_rev NUMBER
  ) IS
    line VARCHAR2(2000);
    s_sold VARCHAR2(50) := TO_CHAR(NVL(p_sold,0));
    s_cap  VARCHAR2(50) := TO_CHAR(NVL(p_cap,0));
    s_occ  VARCHAR2(50) := TO_CHAR(NVL(p_occ,0),'FM99990.00');
    s_rev  VARCHAR2(100) := TO_CHAR(NVL(p_rev,0),'FM999,999,990.00');
  BEGIN
    line := '|' ||
            ' ' || RPAD(NVL(SUBSTR(p_sched,1,w_sched),'-'), w_sched) || ' ' || '|' ||
            ' ' || RPAD(NVL(SUBSTR(p_route,1,w_route),'-'), w_route) || ' ' || '|' ||
            ' ' || RPAD(NVL(SUBSTR(p_depart,1,w_depart),'-'), w_depart) || ' ' || '|' ||
            ' ' || LPAD(s_sold, w_sold) || ' ' || '|' ||
            ' ' || LPAD(s_cap,  w_cap)  || ' ' || '|' ||
            ' ' || LPAD(s_occ,  w_occ)  || ' ' || '|' ||
            ' ' || LPAD(s_rev,  w_rev)  || ' ' || '|';
    DBMS_OUTPUT.PUT_LINE(line);
  END;

  PROCEDURE print_totals IS
    s_rev VARCHAR2(100) := TO_CHAR(NVL(v_total_revenue,0),'FM999,999,990.00');
    tline VARCHAR2(2000);
  BEGIN
    DBMS_OUTPUT.PUT_LINE(sep_line);
    tline := '|' ||
             ' ' || RPAD('TOTAL', w_sched) || ' ' || '|' ||
             -- explicit space-filled cells to preserve alignment:
             ' ' || RPAD(' ', w_route)  || ' ' || '|' ||
             ' ' || RPAD(' ', w_depart) || ' ' || '|' ||
             ' ' || LPAD(TO_CHAR(NVL(v_total_sold,0)), w_sold) || ' ' || '|' ||
             ' ' || LPAD(TO_CHAR(NVL(v_total_capacity,0)), w_cap) || ' ' || '|' ||
             ' ' || RPAD(' ', w_occ) || ' ' || '|' ||
             ' ' || LPAD(s_rev, w_rev) || ' ' || '|';
    DBMS_OUTPUT.PUT_LINE(tline);
    DBMS_OUTPUT.PUT_LINE(sep_line);
  END;

BEGIN
  print_header;

  OPEN c_rows;
  LOOP
    FETCH c_rows INTO rec;
    EXIT WHEN c_rows%NOTFOUND;

    print_row(rec.ScheduleId, rec.Route, rec.Departure, rec.Sold, rec.Capacity, rec.Occupancy, rec.Revenue);

    v_total_sold := v_total_sold + NVL(rec.Sold,0);
    v_total_capacity := v_total_capacity + NVL(rec.Capacity,0);
    v_total_revenue := v_total_revenue + NVL(rec.Revenue,0);
  END LOOP;
  CLOSE c_rows;

  print_totals;

EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
END;
/
PROMPT +==========================================================================================================+
PROMPT |                                             End of Report                                                |
PROMPT +==========================================================================================================+
SET FEEDBACK ON
SET VERIFY ON
