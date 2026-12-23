// ─────────────────────────────────────────────────────────────────────────────
//  app_constants.dart  –  Leavexa App-wide Non-string Constants
// ─────────────────────────────────────────────────────────────────────────────

class AppConstants {
  AppConstants._();

  // ── Assets ─────────────────────────────────────────────────────────────────
  static const String logoPath = 'assets/main_logo.png';

  /// Used on the register screen only when the server cannot be reached.
  static const Map<String, String> departments = {
    'dept_cse': 'Computer Science & Engineering',
    'dept_eee': 'Electrical & Electronic Engineering',
    'dept_bba': 'Business Administration',
    'dept_civil': 'Civil Engineering',
    'dept_law': 'Department of Law',
    'dept_arch': 'Department of Architecture',
    'dept_public_health': 'Department of Public Health',
    'dept_thm': 'Tourism & Hospitality Management',
    'dept_islamic_studies': 'Department of Islamic Studies',
    'dept_english': 'Department of English',
    'dept_bangla': 'Department of Bangla',
  };

  // ── Reserved Administrative Staff Emails ────────────────────────────────────
  static const Set<String> reservedStaffEmails = {
    'admin.lu@gmail.com',
    'registrar.lu@gmail.com',
    'department.head.lu@gmail.com',
    'head.cse.lu@gmail.com',
    'head.eee.lu@gmail.com',
    'head.bba.lu@gmail.com',
    'head.ce.lu@gmail.com',
    'head.law.lu@gmail.com',
    'head.arch.lu@gmail.com',
    'head.ph.lu@gmail.com',
    'head.thm.lu@gmail.com',
    'head.islamic.lu@gmail.com',
    'head.english.lu@gmail.com',
  };

  static bool isReservedStaffEmail(String email) {
    return reservedStaffEmails.contains(email.trim().toLowerCase());
  }
}
