import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../widgets/app_widgets.dart';

enum InfoPage {
  help('Help and Support', [
    'Apply for Leave: choose a leave type, dates and reason. You can attach a '
        'PDF, JPG or PNG file up to 10 MB.',
    'Approval: your Department Head reviews the request first. The Registrar '
        'then gives the final decision.',
    'Your balance is deducted only after the final approval of the Registrar.',
    'Medical Leave: the expected return date is only an estimate. When you are '
        'back, submit your joining date. Your Department Head confirms it, and '
        'only then the final days are deducted. The joining day is not counted.',
    'You can cancel a request until the first day of the leave. The days of an '
        'approved leave then go back to your balance.',
    'For account or department corrections, contact the Leavexa Admin at your '
        'university.',
  ]),
  privacy('Privacy and Security', [
    'Your leave requests are visible only to you, your Department Head, the '
        'Registrar and the Admin.',
    'Only the Admin can change your Employee ID, department and email.',
    'Attached files are shown only to you and the people who review the '
        'request.',
    'Use Change Password to set a new password. Nobody can see your old one.',
    'Logging out stops notifications on this phone.',
  ]),
  terms('Terms and Conditions', [
    'Leavexa is only for authorised faculty and staff of the university. The '
        'Admin approves every faculty account.',
    'You are responsible for the dates, reasons and documents you submit.',
    'Leave requests are a permanent record and cannot be deleted.',
    'Leave approval and balances follow the leave policy of the university.',
    'Keep your password private, and log out on shared phones.',
  ]),
  about('About Leavexa', [
    'Smart Faculty Leave Management System',
    'Version 1.0.0',
  ]);

  final String title;
  final List<String> texts;

  const InfoPage(this.title, this.texts);
}

class InfoScreen extends StatelessWidget {
  final InfoPage page;

  const InfoScreen(this.page, {super.key});

  @override
  Widget build(BuildContext context) => AppPage(
    title: page.title,
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        for (final text in page.texts)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 15,
                height: 1.5,
                color: AppPalette.of(context).text,
              ),
            ),
          ),
      ],
    ),
  );
}
