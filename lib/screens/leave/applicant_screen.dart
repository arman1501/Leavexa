import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../models/leave_application_model.dart';
import '../../widgets/app_avatar.dart';
import '../../widgets/app_widgets.dart';

/// The present profile of the faculty member who applied, only to read.
class ApplicantScreen extends StatelessWidget {
  final LeaveApplicationModel leave;

  const ApplicantScreen(this.leave, {super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return AppPage(
      title: 'Faculty Profile',
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              AppAvatar(
                name: leave.applicantName,
                photoUrl: leave.applicantPhoto,
                size: 64,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      leave.applicantName,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                    Text(
                      leave.applicantDesignation,
                      style: TextStyle(fontSize: 14, color: palette.sub),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          DetailRows({
            'Employee ID': leave.applicantEmployeeId,
            'Email': leave.applicantEmail,
            'Phone': leave.applicantPhone ?? '',
            'Department': leave.departmentName,
            'Office': leave.applicantOffice ?? '',
          }),
        ],
      ),
    );
  }
}
