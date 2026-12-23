USE leavexa;

INSERT IGNORE INTO departments (id, name, short_code) VALUES
  ('dept_cse', 'Computer Science & Engineering', 'CSE'),
  ('dept_eee', 'Electrical & Electronic Engineering', 'EEE'),
  ('dept_bba', 'Business Administration', 'BBA'),
  ('dept_civil', 'Civil Engineering', 'CE'),
  ('dept_law', 'Department of Law', 'LAW'),
  ('dept_arch', 'Department of Architecture', 'ARCH'),
  ('dept_public_health', 'Department of Public Health', 'MPH'),
  ('dept_thm', 'Tourism & Hospitality Management', 'THM'),
  ('dept_islamic_studies', 'Department of Islamic Studies', 'IS'),
  ('dept_english', 'Department of English', 'ENG'),
  ('dept_bangla', 'Department of Bangla', 'BNG');

INSERT IGNORE INTO leave_types (id, name, code, default_days, requires_document) VALUES
  ('casual', 'Casual Leave', 'CL', 10, FALSE),
  ('medical', 'Medical Leave', 'ML', 14, TRUE),
  ('earned', 'Earned Leave', 'EL', 30, FALSE),
  ('duty', 'Duty Leave', 'DL', 14, FALSE),
  ('station', 'Station Leave', 'STL', 5, FALSE),
  ('study', 'Study Leave', 'SL', 30, TRUE);

INSERT IGNORE INTO settings (name, value) VALUES
  ('university', JSON_OBJECT(
    'name', 'Leading University',
    'shortName', 'LU',
    'address', 'Ragibnagar, South Surma, Sylhet-3112, Bangladesh',
    'phone', '01313084499',
    'email', 'info@lus.ac.bd',
    'website', 'https://lus.ac.bd/'
  ));
