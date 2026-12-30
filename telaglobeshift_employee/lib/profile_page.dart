
import 'package:flutter/material.dart';
import 'app_theme.dart';
import 'auth_service.dart';

class ProfilePage extends StatelessWidget {
  final Map<String, dynamic> employee;

  const ProfilePage({
    super.key,
    required this.employee,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const CircleAvatar(
            radius: 48,
            backgroundColor: Color(0xFFE1F2EB),
            child: Icon(
              Icons.person_rounded,
              size: 50,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            employee['fullName'] ?? 'Employee',
            style: const TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Active employee',
            style: TextStyle(
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(height: 30),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppTheme.border,
              ),
            ),
            child: Column(
              children: [
                _item(
                  Icons.badge_outlined,
                  'Employee ID',
                  employee['employeeId'],
                ),
                const Divider(height: 1),
                _item(
                  Icons.email_outlined,
                  'Email address',
                  employee['email'],
                ),
                const Divider(height: 1),
                _item(
                  Icons.business_outlined,
                  'Company',
                  employee['companyId'],
                ),
                const Divider(height: 1),
                _item(
                  Icons.work_outline,
                  'Department',
                  employee['department'],
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          ElevatedButton.icon(
            onPressed: () async {
              await AuthService().signOut();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade50,
              foregroundColor: Colors.red,
            ),
            icon: const Icon(Icons.logout),
            label: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  Widget _item(
    IconData icon,
    String label,
    dynamic value,
  ) {
    return ListTile(
      leading: Icon(
        icon,
        color: AppTheme.primary,
      ),
      title: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          color: AppTheme.textLight,
        ),
      ),
      subtitle: Text(
        value?.toString() ?? 'Not assigned',
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          color: AppTheme.textDark,
        ),
      ),
    );
  }
}
