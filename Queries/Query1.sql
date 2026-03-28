-- ===================================================================
-- Company Monthly Revenue Summary (robust ASCII header, no TTITLE/BTITLE)
-- ===================================================================
SET FEEDBACK OFF
SET VERIFY OFF
SET TRIMSPOOL ON
SET TRIMOUT ON
SET WRAP OFF

SET LINESIZE 200  
SET PAGESIZE 200

-- capture the run date in &run_dt for use in header
COLUMN run_dt NEW_VALUE run_dt
SELECT TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_dt FROM DUAL;

-- Prompt for month & year

-- Use a column separator so columns are visually separated
SET COLSEP ' | '
SET UNDERLINE ON

-- ASCII boxed header using PROMPT 
PROMPT +-------------------------------------------------------------------------------------------------+
PROMPT | Company Monthly Revenue Summary for month &p_month  /  year &p_year                                      |
PROMPT +-------------------------------------------------------------------------------------------------+


BEGIN
  EXECUTE IMMEDIATE 'DROP VIEW VW_TICKET_PAYMENTS';
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE != -942 THEN RAISE; END IF;
END;
/
BEGIN
  EXECUTE IMMEDIATE 'DROP VIEW VW_COMPANY_REVENUE_MONTH';
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE != -942 THEN RAISE; END IF;
END;
/


DECLARE
  v_cnt NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_cnt FROM USER_INDEXES WHERE INDEX_NAME = 'IDX_PAYMENT_DATE';
  IF v_cnt = 0 THEN
    EXECUTE IMMEDIATE 'CREATE INDEX IDX_PAYMENT_DATE ON PAYMENT(PAYMENTDATE)';
  END IF;

  SELECT COUNT(*) INTO v_cnt FROM USER_INDEXES WHERE INDEX_NAME = 'IDX_TICKET_SCHEDULE';
  IF v_cnt = 0 THEN
    EXECUTE IMMEDIATE 'CREATE INDEX IDX_TICKET_SCHEDULE ON TICKET(SCHEDULEID)';
  END IF;

  SELECT COUNT(*) INTO v_cnt FROM USER_INDEXES WHERE INDEX_NAME = 'IDX_BUS_COMPANY';
  IF v_cnt = 0 THEN
    EXECUTE IMMEDIATE 'CREATE INDEX IDX_BUS_COMPANY ON BUS(COMPANYID)';
  END IF;
END;
/

-- -------------------------------------------------------------------
-- Detail view: link payments back to company
-- -------------------------------------------------------------------
CREATE OR REPLACE VIEW VW_TICKET_PAYMENTS AS
SELECT p.paymentid,
       p.paymentamount,
       p.paymentdate,
       r.reservationid,
       rd.ticketid,
       t.ticketamount,
       t.scheduleid,
       s.route,
       b.busid,
       b.companyid,
       c.companyname
  FROM payment p
  JOIN reservation r        ON p.reservationid = r.reservationid
  JOIN reservationdetail rd ON r.reservationid = rd.reservationid
  JOIN ticket t             ON rd.ticketid = t.ticketid
  JOIN schedule s           ON t.scheduleid = s.scheduleid
  JOIN bus b                ON s.busid = b.busid
  JOIN company c            ON b.companyid = c.companyid;
/

-- -------------------------------------------------------------------
-- Aggregated monthly revenue per company with % contribution
-- -------------------------------------------------------------------
CREATE OR REPLACE VIEW VW_COMPANY_REVENUE_MONTH AS
SELECT companyname                                    AS company,
       EXTRACT(MONTH  FROM paymentdate)               AS pay_month,
       EXTRACT(YEAR   FROM paymentdate)               AS pay_year,
       COUNT(DISTINCT ticketid)                       AS tickets_sold,
       SUM(paymentamount)                             AS total_revenue,
       ROUND(AVG(ticketamount),2)                     AS avg_ticket,
       ROUND(
         SUM(paymentamount)
         / NULLIF(
             SUM(SUM(paymentamount)) OVER (
               PARTITION BY
                 EXTRACT(MONTH FROM paymentdate),
                 EXTRACT(YEAR  FROM paymentdate)
             ),0
           )
         * 100,2
       )                                              AS pct_contribution
  FROM VW_TICKET_PAYMENTS
 GROUP BY companyname,
          EXTRACT(MONTH  FROM paymentdate),
          EXTRACT(YEAR   FROM paymentdate);
/

-- -------------------------------------------------------------------
-- Format columns and add footer total
-- -------------------------------------------------------------------

SET HEADING ON
COLUMN company           FORMAT A40    HEADING 'Company'
COLUMN tickets_sold      FORMAT 99999  HEADING 'Tickets Sold'
COLUMN total_revenue     FORMAT 999,999,990.00 HEADING 'Total Revenue'
COLUMN pct_contribution  FORMAT 990.99  HEADING 'Pct %'
COLUMN avg_ticket        FORMAT 999,999.90   HEADING 'Avg Ticket'

COMPUTE SUM LABEL 'Overall Total' OF total_revenue ON REPORT
BREAK ON REPORT

-- -------------------------------------------------------------------
-- Final report query
-- -------------------------------------------------------------------
SELECT company,
       tickets_sold,
       total_revenue,
       pct_contribution,
       avg_ticket
  FROM VW_COMPANY_REVENUE_MONTH
 WHERE pay_month = 03
   AND pay_year  = 2025
 ORDER BY total_revenue DESC;

-- ASCII boxed footer
PROMPT +-------------------------------------------------------------------------------------------------+
PROMPT | ** End of Report **                                                                             |
PROMPT +-------------------------------------------------------------------------------------------------+

-- restore defaults
SET COLSEP ' '
SET UNDERLINE OFF
SET FEEDBACK ON
SET VERIFY ON
