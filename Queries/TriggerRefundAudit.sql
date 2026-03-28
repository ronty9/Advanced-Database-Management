-- Refund audit trail (AFTER INSERT / UPDATE / DELETE)

SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 200

-- Safe drops (idempotent)
BEGIN
  EXECUTE IMMEDIATE 'DROP TRIGGER trg_audit_refund_insert';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/
BEGIN
  EXECUTE IMMEDIATE 'DROP TRIGGER trg_audit_refund_update';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/
BEGIN
  EXECUTE IMMEDIATE 'DROP TRIGGER trg_audit_refund_delete';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/
BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE Refund_Audit CASCADE CONSTRAINTS';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/
BEGIN
  EXECUTE IMMEDIATE 'DROP SEQUENCE refund_audit_seq';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

-- Create audit table
CREATE TABLE Refund_Audit (
  AuditID         VARCHAR2(9) PRIMARY KEY, -- e.g. AUR00001
  RefundId        VARCHAR2(9),
  OldReason       VARCHAR2(30),
  NewReason       VARCHAR2(30),
  OldAmount       NUMBER(12,2),
  NewAmount       NUMBER(12,2),
  OldStatus       VARCHAR2(20),
  NewStatus       VARCHAR2(20),
  Action          VARCHAR2(10),        -- INSERT / UPDATE / DELETE
  ChangedBy       VARCHAR2(30),
  ChangeTS        DATE
);


-- Create sequence for audit id
CREATE SEQUENCE refund_audit_seq
  START WITH 1
  INCREMENT BY 1
  NOCACHE
  NOCYCLE;


-- Trigger: AFTER INSERT on Refund
CREATE OR REPLACE TRIGGER trg_audit_refund_insert
AFTER INSERT ON Refund
FOR EACH ROW
DECLARE
  v_audit_id VARCHAR2(10);
  v_user     VARCHAR2(30);
BEGIN
  v_audit_id := 'AUR' || LPAD(refund_audit_seq.NEXTVAL, 5, '0');
  v_user := USER;

  INSERT INTO Refund_Audit (
    AuditID,
    RefundId,
    OldReason,
    NewReason,
    OldAmount,
    NewAmount,
    OldStatus,
    NewStatus,
    Action,
    ChangedBy,
    ChangeTS
  ) VALUES (
    v_audit_id,
    :NEW.RefundId,
    NULL,
    :NEW.RefundReason,
    NULL,
    NVL(:NEW.RefundAmt,0),
    NULL,
    :NEW.Refundstatus,
    'INSERT',
    v_user,
    SYSDATE
  );

  DBMS_OUTPUT.PUT_LINE('REFUND AUDIT INSERT: ' || v_audit_id || ' Refund ' || :NEW.RefundId);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('ERROR in trg_audit_refund_insert: ' || SQLERRM);
    NULL;
END;
/

-- Trigger: AFTER UPDATE on Refund
CREATE OR REPLACE TRIGGER trg_audit_refund_update
AFTER UPDATE ON Refund
FOR EACH ROW
DECLARE
  v_audit_id VARCHAR2(10);
  v_user     VARCHAR2(30);
BEGIN
  v_audit_id := 'AUR' || LPAD(refund_audit_seq.NEXTVAL, 5, '0');
  v_user := USER;

  INSERT INTO Refund_Audit (
    AuditID,
    RefundId,
    OldReason,
    NewReason,
    OldAmount,
    NewAmount,
    OldStatus,
    NewStatus,
    Action,
    ChangedBy,
    ChangeTS
  ) VALUES (
    v_audit_id,
    NVL(:OLD.RefundId, :NEW.RefundId),
    :OLD.RefundReason,
    :NEW.RefundReason,
    :OLD.RefundAmt,
    :NEW.RefundAmt,
    :OLD.Refundstatus,
    :NEW.Refundstatus,
    'UPDATE',
    v_user,
    SYSDATE
  );

  DBMS_OUTPUT.PUT_LINE('REFUND AUDIT UPDATE: ' || v_audit_id || ' Refund ' || NVL(:OLD.RefundId, :NEW.RefundId));
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('ERROR in trg_audit_refund_update: ' || SQLERRM);
    NULL;
END;
/

-- Trigger: AFTER DELETE on Refund
CREATE OR REPLACE TRIGGER trg_audit_refund_delete
AFTER DELETE ON Refund
FOR EACH ROW
DECLARE
  v_audit_id VARCHAR2(10);
  v_user     VARCHAR2(30);
BEGIN
  v_audit_id := 'AUR' || LPAD(refund_audit_seq.NEXTVAL, 5, '0');
  v_user := USER;

  INSERT INTO Refund_Audit (
    AuditID,
    RefundId,
    OldReason,
    NewReason,
    OldAmount,
    NewAmount,
    OldStatus,
    NewStatus,
    Action,
    ChangedBy,
    ChangeTS
  ) VALUES (
    v_audit_id,
    :OLD.RefundId,
    :OLD.RefundReason,
    NULL,
    :OLD.RefundAmt,
    NULL,
    :OLD.Refundstatus,
    NULL,
    'DELETE',
    v_user,
    SYSDATE
  );

  DBMS_OUTPUT.PUT_LINE('REFUND AUDIT DELETE: ' || v_audit_id || ' Refund ' || :OLD.RefundId);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('ERROR in trg_audit_refund_delete: ' || SQLERRM);
    NULL;
END;
/

-- Quick sample check: show latest audit rows (uncomment to use)
-- SELECT * FROM Refund_Audit ORDER BY ChangeTS DESC;

