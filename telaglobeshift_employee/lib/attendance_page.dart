
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import 'attendance_service.dart';
import 'app_theme.dart';

class AttendancePage extends StatelessWidget {
  const AttendancePage({super.key});

  String formatTime(dynamic value) {
    if (value is! Timestamp) return '--:--';

    return DateFormat('hh:mm a')
        .format(value.toDate().toLocal());
  }

  String workingDuration(
    dynamic clockIn,
    dynamic clockOut,
  ) {
    if (clockIn is! Timestamp ||
        clockOut is! Timestamp) {
      return 'In progress';
    }

    final duration = clockOut
        .toDate()
        .difference(clockIn.toDate());

    return '${duration.inHours}h '
        '${duration.inMinutes.remainder(60)}m';
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<
        QuerySnapshot<Map<String, dynamic>>>(
      stream: AttendanceService().attendanceHistory(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text(
              'Unable to load attendance records.',
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        final records = snapshot.data!.docs.toList();

        records.sort((a, b) {
          final first = a.data()['clockIn'];
          final second = b.data()['clockIn'];

          final firstTime = first is Timestamp
              ? first.millisecondsSinceEpoch
              : 0;

          final secondTime = second is Timestamp
              ? second.millisecondsSinceEpoch
              : 0;

          return secondTime.compareTo(firstTime);
        });

        if (records.isEmpty) {
          return const Center(
            child: Text('No attendance records yet.'),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: records.length,
          itemBuilder: (context, index) {
            final data = records[index].data();

            final clockIn = data['clockIn'];
            final clockOut = data['clockOut'];

            final completed =
                data['status'] == 'completed';

            final date = clockIn is Timestamp
                ? DateFormat('EEEE, d MMM yyyy')
                    .format(clockIn.toDate().toLocal())
                : 'Recording attendance...';

            return Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppTheme.border,
                ),
              ),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          date,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Text(
                        completed ? 'Completed' : 'On duty',
                        style: const TextStyle(
                          color: AppTheme.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment:
                        MainAxisAlignment.spaceBetween,
                    children: [
                      _detail(
                        'Clock in',
                        formatTime(clockIn),
                      ),
                      _detail(
                        'Clock out',
                        formatTime(clockOut),
                      ),
                      _detail(
                        'Duration',
                        workingDuration(
                          clockIn,
                          clockOut,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _detail(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.textLight,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}
