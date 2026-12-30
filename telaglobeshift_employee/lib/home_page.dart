
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import 'app_theme.dart';
import 'attendance_service.dart';
import 'attendance_page.dart';
import 'reports_page.dart';
import 'profile_page.dart';

class HomePage extends StatefulWidget {
  final Map<String, dynamic> employee;

  const HomePage({
    super.key,
    required this.employee,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _attendanceService = AttendanceService();

  late final Stream<
      DocumentSnapshot<Map<String, dynamic>>> _shiftStream;

  DateTime _now = DateTime.now();
  Timer? _timer;

  int _selectedIndex = 0;
  bool _loading = false;

  @override
  void initState() {
    super.initState();

    _shiftStream = _attendanceService.activeShift();

    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        if (mounted && _selectedIndex == 0) {
          setState(() {
            _now = DateTime.now();
          });
        }
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get greeting {
    if (_now.hour < 12) return 'Good morning';
    if (_now.hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  String formatDuration(Timestamp? clockIn) {
    if (clockIn == null) return '00:00:00';

    final difference =
        _now.difference(clockIn.toDate());

    final duration = difference.isNegative
        ? Duration.zero
        : difference;

    final hours =
        duration.inHours.toString().padLeft(2, '0');

    final minutes = duration.inMinutes
        .remainder(60)
        .toString()
        .padLeft(2, '0');

    final seconds = duration.inSeconds
        .remainder(60)
        .toString()
        .padLeft(2, '0');

    return '$hours:$minutes:$seconds';
  }

  Future<void> _handleAttendance(bool working) async {
    if (_loading) return;

    setState(() => _loading = true);

    try {
      if (working) {
        await _attendanceService.clockOut();
      } else {
        await _attendanceService.clockIn(
          widget.employee,
        );
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.primary,
          content: Text(
            working
                ? 'Successfully clocked out.'
                : 'Successfully clocked in.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade700,
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildDashboard(),
      const AttendancePage(),
      const ReportsPage(),
      ProfilePage(employee: widget.employee),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        title: const Text(
          'TelaglobeShift',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 20),
            child: Icon(Icons.access_time_rounded),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 650,
          ),
          child: pages[_selectedIndex],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFE1F2EB),
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
            _now = DateTime.now();
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Attendance',
          ),
          NavigationDestination(
            icon: Icon(Icons.description_outlined),
            selectedIcon: Icon(Icons.description),
            label: 'Reports',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _buildDashboard() {
    return StreamBuilder<
        DocumentSnapshot<Map<String, dynamic>>>(
      stream: _shiftStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text(
              'Unable to retrieve your attendance status.',
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        final working = snapshot.data!.exists;
        final shift = snapshot.data!.data();

        final rawClockIn = shift?['clockIn'];

        final clockIn = rawClockIn is Timestamp
            ? rawClockIn
            : null;

        final clockInText = clockIn != null
            ? DateFormat('hh:mm a')
                .format(clockIn.toDate().toLocal())
            : '--:--';

        final verifiedState =
            !snapshot.data!.metadata.isFromCache &&
            !snapshot.data!.metadata.hasPendingWrites;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.stretch,
            children: [
              _buildWelcomeCard(),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                      BorderRadius.circular(22),
                  border: Border.all(
                    color: AppTheme.border,
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      DateFormat('EEEE, d MMMM yyyy')
                          .format(_now),
                      style: const TextStyle(
                        color: AppTheme.textLight,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      DateFormat('hh:mm:ss a')
                          .format(_now),
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textDark,
                        letterSpacing: -1,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: working
                            ? const Color(0xFFE1F2EB)
                            : const Color(0xFFFFF3DF),
                        borderRadius:
                            BorderRadius.circular(30),
                      ),
                      child: Text(
                        working
                            ? 'You are on duty'
                            : 'Not clocked in',
                        style: TextStyle(
                          color: working
                              ? AppTheme.primary
                              : Colors.orange.shade800,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 26),
                    _buildClockButton(
                      working,
                      verifiedState,
                    ),
                    const SizedBox(height: 20),
                    const Row(
                      mainAxisAlignment:
                          MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 17,
                          color: AppTheme.primary,
                        ),
                        SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'GPS location recorded at attendance',
                            style: TextStyle(
                              color: AppTheme.textLight,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (!verifiedState) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Connecting to attendance server...',
                        style: TextStyle(
                          color: Colors.orange,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    const Divider(),
                    const SizedBox(height: 12),
                    Text(
                      'Clocked in at $clockInText',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF5EF),
                        borderRadius:
                            BorderRadius.circular(15),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'Working duration',
                            style: TextStyle(
                              color: AppTheme.textLight,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            formatDuration(clockIn),
                            style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.primary,
                              letterSpacing: 2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _quickAction(
                Icons.assignment_outlined,
                'Daily work reports',
                'Submit your completed tasks',
                2,
              ),
              const SizedBox(height: 12),
              _quickAction(
                Icons.calendar_month_outlined,
                'Attendance history',
                'View your previous shifts',
                1,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildWelcomeCard() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            AppTheme.primary,
            AppTheme.darkGreen,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  '$greeting,',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.employee['fullName'] ??
                      'Employee',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  '${widget.employee['employeeId'] ?? ''}'
                  ' • '
                  '${widget.employee['department'] ?? ''}',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const CircleAvatar(
            radius: 28,
            backgroundColor: Colors.white,
            child: Icon(
              Icons.person_rounded,
              color: AppTheme.primary,
              size: 32,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClockButton(
    bool working,
    bool verifiedState,
  ) {
    final color = working
        ? const Color(0xFFC73E3E)
        : AppTheme.primary;

    return Container(
      width: 190,
      height: 190,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        shape: BoxShape.circle,
      ),
      child: Material(
        color: color,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: _loading || !verifiedState
              ? null
              : () => _handleAttendance(working),
          child: Center(
            child: _loading
                ? const CircularProgressIndicator(
                    color: Colors.white,
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.access_time_rounded,
                        size: 42,
                        color: Colors.white,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        working
                            ? 'CLOCK OUT'
                            : 'CLOCK IN',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        working
                            ? 'End your shift'
                            : 'Start your shift',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _quickAction(
    IconData icon,
    String title,
    String subtitle,
    int index,
  ) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () {
          setState(() => _selectedIndex = index);
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF5EF),
                  borderRadius:
                      BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppTheme.textLight,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right,
                color: AppTheme.textLight,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
