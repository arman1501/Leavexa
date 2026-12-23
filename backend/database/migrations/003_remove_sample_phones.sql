-- Run once on a database that has the sample phone numbers of the staff.
-- A number that someone wrote later is not touched
USE leavexa;

UPDATE users SET phone = NULL
WHERE (employee_id, phone) IN (
  ('ADMIN-001', '+8801700000003'),
  ('REG-001', '+8801700000002'),
  ('HEAD-CSE-001', '+8801700000101'),
  ('HEAD-EEE-001', '+8801700000102'),
  ('HEAD-BBA-001', '+8801700000103'),
  ('HEAD-CE-001', '+8801700000104'),
  ('HEAD-LAW-001', '+8801700000105'),
  ('HEAD-ARCH-001', '+8801700000106'),
  ('HEAD-PH-001', '+8801700000107'),
  ('HEAD-THM-001', '+8801700000108'),
  ('HEAD-IS-001', '+8801700000109'),
  ('HEAD-ENG-001', '+8801700000110')
);
