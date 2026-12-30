
import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'auth_service.dart';
import 'dashboard_page.dart';
import 'employees_page.dart';
import 'admin_attendance_page.dart';
import 'workplaces_page.dart';
import 'admin_reports_page.dart';
import 'analytics_page.dart';

class AdminLayout extends StatefulWidget {
  final Map<String, dynamic> admin;

  const AdminLayout({
    super.key,
    required this.admin,
  });

  @override
  State<AdminLayout> createState() => _AdminLayoutState();
}

class _AdminLayoutState extends State<AdminLayout> {
  int _selectedIndex = 0;

  final _authService = AuthService();

  final List<String> _titles = [
    'Dashboard',
    'Employees',
    'Attendance',
    'Workplaces',
    'Work Reports',
    'Analytics',
    'Settings',
  ];

  final List<IconData> _icons = [
    Icons.dashboard_outlined,
    Icons.people_outline,
    Icons.access_time,
    Icons.location_on_outlined,
    Icons.assignment_outlined,
    Icons.bar_chart_outlined,
    Icons.settings_outlined,
  ];

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Sign out'),
          content: const Text(
            'Are you sure you want to sign out?',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.pop(context, true),
              child: const Text('Sign Out'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      try {
        await _authService.signOut();
      } catch (_) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to sign out. Try again.'),
          ),
        );
      }
    }
  }

Widget _currentPage() {
  if (_selectedIndex == 0) {
  return DashboardPage(
    admin: widget.admin,
  );
}

if (_selectedIndex == 1) {
  return EmployeesPage(
    key: ValueKey(widget.admin['companyId']),
    admin: widget.admin,
  );
}

if (_selectedIndex == 2) {
  return AdminAttendancePage(
    key: ValueKey(widget.admin['companyId']),
    admin: widget.admin,
  );
}

if (_selectedIndex == 3) {
  return WorkplacesPage(
    key: ValueKey(widget.admin['companyId']),
    admin: widget.admin,
  );
}

if (_selectedIndex == 4) {
  return AdminReportsPage(
    key: ValueKey(widget.admin['companyId']),
    admin: widget.admin,
  );
}

if (_selectedIndex == 5) {
  return AnalyticsPage(
    key: ValueKey(widget.admin['companyId']),
    admin: widget.admin,
  );
}
  // Keep your existing remaining code here.

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment:
              MainAxisAlignment.center,
          children: [
            Icon(
              _icons[_selectedIndex],
              color: AppTheme.primary,
              size: 65,
            ),
            const SizedBox(height: 20),
            Text(
              _titles[_selectedIndex],
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'This module will be implemented next.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textLight,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final desktop =
        MediaQuery.sizeOf(context).width >= 1000;

    return Scaffold(
      appBar: desktop
          ? null
          : AppBar(
              title: Text(
                _titles[_selectedIndex],
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                ),
              ),
              actions: [
                IconButton(
                  onPressed: _logout,
                  icon: const Icon(Icons.logout),
                ),
              ],
            ),

      drawer: desktop
          ? null
          : Drawer(
              backgroundColor: AppTheme.sidebar,
              child: SafeArea(
                child: _sidebar(mobile: true),
              ),
            ),

      body: desktop
          ? Row(
              children: [
                SizedBox(
                  width: 255,
                  child: _sidebar(mobile: false),
                ),
                Expanded(
                  child: Column(
                    children: [
                      _topBar(),
                      Expanded(
                        child: _currentPage(),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : SafeArea(
              top: false,
              child: _currentPage(),
            ),
    );
  }

  Widget _topBar() {
    return Container(
      height: 76,
      padding: const EdgeInsets.symmetric(
        horizontal: 26,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(
            color: AppTheme.border,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _titles[_selectedIndex],
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),

          const CircleAvatar(
            backgroundColor: Color(0xFFE5F3ED),
            child: Icon(
              Icons.person_outline,
              color: AppTheme.primary,
            ),
          ),

          const SizedBox(width: 12),

          Column(
            mainAxisAlignment:
                MainAxisAlignment.center,
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                widget.admin['fullName']?.toString()
                    ?? 'Administrator',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const Text(
                'Administrator',
                style: TextStyle(
                  color: AppTheme.textLight,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sidebar({
    required bool mobile,
  }) {
    return Container(
      color: AppTheme.sidebar,
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(
              20, 30, 16, 24,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.admin_panel_settings_outlined,
                  color: Colors.white,
                  size: 32,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TelaglobeShift',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'ADMIN PORTAL',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 10,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const Divider(
            color: Colors.white12,
          ),

          const Padding(
            padding: EdgeInsets.fromLTRB(
              22, 18, 12, 12,
            ),
            child: Text(
              'WORKSPACE',
              style: TextStyle(
                color: Colors.white54,
                fontSize: 10,
                letterSpacing: 1.5,
              ),
            ),
          ),

          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
              ),
              itemCount: _titles.length,
              itemBuilder: (context, index) {
                final selected =
                    _selectedIndex == index;

                return Padding(
                  padding: const EdgeInsets.only(
                    bottom: 5,
                  ),
                  child: Material(
                    color: selected
                        ? AppTheme.primary
                        : Colors.transparent,
                    borderRadius:
                        BorderRadius.circular(10),
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(10),
                      ),
                      leading: Icon(
                        _icons[index],
                        color: selected
                            ? Colors.white
                            : Colors.white70,
                        size: 22,
                      ),
                      title: Text(
                        _titles[index],
                        style: TextStyle(
                          color: selected
                              ? Colors.white
                              : Colors.white70,
                          fontSize: 14,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                      onTap: () {
                        setState(() {
                          _selectedIndex = index;
                        });

                        if (mobile) {
                          Navigator.pop(context);
                        }
                      },
                    ),
                  ),
                );
              },
            ),
          ),

          const Divider(
            color: Colors.white12,
          ),

          Padding(
            padding: const EdgeInsets.all(12),
            child: ListTile(
              leading: const Icon(
                Icons.logout,
                color: Colors.white70,
              ),
              title: const Text(
                'Sign out',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                ),
              ),
              onTap: _logout,
            ),
          ),

          const Padding(
            padding: EdgeInsets.only(bottom: 18),
            child: Text(
              'TelaglobeShift Admin v1.0',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white38,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
