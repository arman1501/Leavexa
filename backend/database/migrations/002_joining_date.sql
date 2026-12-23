-- Run once on a database that was made before the Joining Date was added
USE leavexa;

ALTER TABLE leave_requests
  ADD COLUMN expected_return_date DATE AFTER end_date,
  ADD COLUMN joining_date DATE AFTER expected_return_date,
  ADD COLUMN joining_submitted_at TIMESTAMP NULL AFTER joining_date,
  ADD COLUMN joining_confirmed_by INT AFTER joining_submitted_at,
  ADD COLUMN joining_confirmed_at TIMESTAMP NULL AFTER joining_confirmed_by,
  ADD COLUMN deducted_days INT NOT NULL DEFAULT 0 AFTER approved_days,
  ADD FOREIGN KEY (joining_confirmed_by) REFERENCES users(id);

UPDATE leave_requests SET deducted_days = approved_days WHERE status = 'approved';

-- One leave can be corrected more than once, so each correction gets a number
ALTER TABLE balance_history
  ADD COLUMN correction_no INT NOT NULL DEFAULT 0 AFTER action,
  ADD UNIQUE (request_id, action, correction_no),
  DROP INDEX request_id;
