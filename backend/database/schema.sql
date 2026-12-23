CREATE DATABASE IF NOT EXISTS leavexa CHARACTER SET utf8mb4;
USE leavexa;

CREATE TABLE IF NOT EXISTS departments (
  id VARCHAR(40) PRIMARY KEY,
  name VARCHAR(120) NOT NULL UNIQUE,
  short_code VARCHAR(10) NOT NULL UNIQUE,
  is_active BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS users (
  id INT AUTO_INCREMENT PRIMARY KEY,
  firebase_uid VARCHAR(128) NOT NULL UNIQUE,
  full_name VARCHAR(120) NOT NULL,
  email VARCHAR(190) NOT NULL UNIQUE,
  employee_id VARCHAR(40) NOT NULL UNIQUE,
  role ENUM('faculty','department_head','registrar','admin') NOT NULL DEFAULT 'faculty',
  department_id VARCHAR(40),
  designation VARCHAR(80),
  phone VARCHAR(30),
  office VARCHAR(80),
  photo_url VARCHAR(500),
  appointment_date DATE,
  approval_status ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  reviewed_by INT,
  reviewed_at TIMESTAMP NULL,
  rejection_reason VARCHAR(255),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  FOREIGN KEY (department_id) REFERENCES departments(id),
  FOREIGN KEY (reviewed_by) REFERENCES users(id),
  INDEX (role, approval_status)
);

CREATE TABLE IF NOT EXISTS leave_types (
  id VARCHAR(20) PRIMARY KEY,
  name VARCHAR(60) NOT NULL UNIQUE,
  code VARCHAR(10) NOT NULL UNIQUE,
  default_days INT NOT NULL,
  requires_document BOOLEAN NOT NULL DEFAULT FALSE,
  is_active BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS leave_balances (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  leave_type_id VARCHAR(20) NOT NULL,
  year INT NOT NULL,
  total_days INT NOT NULL,
  used_days INT NOT NULL DEFAULT 0,
  UNIQUE (user_id, leave_type_id, year),
  CHECK (used_days >= 0 AND used_days <= total_days),
  FOREIGN KEY (user_id) REFERENCES users(id),
  FOREIGN KEY (leave_type_id) REFERENCES leave_types(id)
);

CREATE TABLE IF NOT EXISTS leave_requests (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  department_id VARCHAR(40) NOT NULL,
  leave_type_id VARCHAR(20) NOT NULL,
  start_date DATE NOT NULL,
  end_date DATE NOT NULL,
  expected_return_date DATE,
  joining_date DATE,
  joining_submitted_at TIMESTAMP NULL,
  joining_confirmed_by INT,
  joining_confirmed_at TIMESTAMP NULL,
  requested_days INT NOT NULL,
  approved_days INT,
  deducted_days INT NOT NULL DEFAULT 0,
  is_half_day BOOLEAN NOT NULL DEFAULT FALSE,
  reason TEXT NOT NULL,
  status ENUM('pending','forwarded','approved','rejected','cancelled') NOT NULL DEFAULT 'pending',
  submitted_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  final_approved_at TIMESTAMP NULL,
  cancelled_at TIMESTAMP NULL,
  cancel_reason VARCHAR(255),
  CHECK (end_date >= start_date),
  CHECK (requested_days > 0),
  FOREIGN KEY (user_id) REFERENCES users(id),
  FOREIGN KEY (department_id) REFERENCES departments(id),
  FOREIGN KEY (leave_type_id) REFERENCES leave_types(id),
  FOREIGN KEY (joining_confirmed_by) REFERENCES users(id),
  INDEX (department_id, status),
  INDEX (status)
);

CREATE TABLE IF NOT EXISTS leave_approvals (
  id INT AUTO_INCREMENT PRIMARY KEY,
  request_id INT NOT NULL,
  reviewer_id INT NOT NULL,
  step ENUM('department_head','registrar') NOT NULL,
  decision ENUM('forwarded','approved','rejected') NOT NULL,
  comment VARCHAR(500),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (request_id, step),
  FOREIGN KEY (request_id) REFERENCES leave_requests(id),
  FOREIGN KEY (reviewer_id) REFERENCES users(id)
);

CREATE TABLE IF NOT EXISTS balance_history (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  leave_type_id VARCHAR(20) NOT NULL,
  request_id INT,
  action ENUM('deduct','restore','adjust') NOT NULL,
  correction_no INT NOT NULL DEFAULT 0,
  previous_balance INT NOT NULL,
  deducted_days INT NOT NULL DEFAULT 0,
  restored_days INT NOT NULL DEFAULT 0,
  new_balance INT NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (request_id, action, correction_no),
  FOREIGN KEY (user_id) REFERENCES users(id),
  FOREIGN KEY (leave_type_id) REFERENCES leave_types(id),
  FOREIGN KEY (request_id) REFERENCES leave_requests(id)
);

CREATE TABLE IF NOT EXISTS documents (
  id INT AUTO_INCREMENT PRIMARY KEY,
  request_id INT NOT NULL UNIQUE,
  file_name VARCHAR(255) NOT NULL,
  storage_path VARCHAR(500) NOT NULL,
  content_type VARCHAR(60) NOT NULL,
  file_size INT NOT NULL,
  uploaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (request_id) REFERENCES leave_requests(id)
);

CREATE TABLE IF NOT EXISTS notifications (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  request_id INT,
  event_key VARCHAR(120) NOT NULL UNIQUE,
  type VARCHAR(40) NOT NULL,
  title VARCHAR(150) NOT NULL,
  body VARCHAR(500) NOT NULL,
  is_read BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES users(id),
  FOREIGN KEY (request_id) REFERENCES leave_requests(id),
  INDEX (user_id, is_read)
);

CREATE TABLE IF NOT EXISTS device_tokens (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  token VARCHAR(500) NOT NULL UNIQUE,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES users(id)
);

CREATE TABLE IF NOT EXISTS audit_logs (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT,
  action VARCHAR(60) NOT NULL,
  target_type VARCHAR(40) NOT NULL,
  target_id VARCHAR(60) NOT NULL,
  details JSON,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES users(id),
  INDEX (created_at)
);

CREATE TABLE IF NOT EXISTS settings (
  name VARCHAR(60) PRIMARY KEY,
  value JSON NOT NULL,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);
