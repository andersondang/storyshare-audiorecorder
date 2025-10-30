import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/user_audio_stats_service.dart';
import '../services/logging_service.dart';
import '../models/user_audio_stats.dart';

/// Example showing different ways to query total minutes recorded per user
class QueryTotalMinutesExample {
  /// Get platform-wide statistics (all users combined)
  static Future<void> getPlatformWideTotalMinutes() async {
    try {
      LoggingService.firebase('Fetching platform-wide audio statistics...');

      final platformStats = await UserAudioStatsService.getPlatformStats();

      LoggingService.firebase('📊 Platform Statistics:');
      LoggingService.firebase(
        '  • Total Users: ${platformStats['totalUsers']}',
      );
      LoggingService.firebase(
        '  • Total Minutes Uploaded: ${platformStats['totalMinutesUploaded']}',
      );
      LoggingService.firebase(
        '  • Total Recordings: ${platformStats['totalRecordings']}',
      );
      LoggingService.firebase(
        '  • Active Users (30 days): ${platformStats['activeUsers']}',
      );
      LoggingService.firebase(
        '  • Average Minutes Per User: ${platformStats['averageMinutesPerUser']?.toStringAsFixed(1)}',
      );
      LoggingService.firebase(
        '  • Average Recordings Per User: ${platformStats['averageRecordingsPerUser']?.toStringAsFixed(1)}',
      );
    } catch (e) {
      LoggingService.error(
        'Error fetching platform stats: $e',
        'QueryTotalMinutesExample',
      );
    }
  }

  /// Get top users by total minutes recorded
  static Future<void> getTopUsersByMinutes({int limit = 20}) async {
    try {
      LoggingService.firebase('Fetching top $limit users by total minutes...');

      final topUsers = await UserAudioStatsService.getTopUsersByMinutes(
        limit: limit,
      );

      LoggingService.firebase('🏆 Top Users by Total Minutes:');
      for (int i = 0; i < topUsers.length; i++) {
        final user = topUsers[i];
        LoggingService.firebase(
          '  ${i + 1}. User ${user.userId.substring(0, 8)}...: ${user.totalMinutesUploaded} minutes (${user.totalRecordingsCount} recordings)',
        );
      }
    } catch (e) {
      LoggingService.error(
        'Error fetching top users: $e',
        'QueryTotalMinutesExample',
      );
    }
  }

  /// Get total minutes for a specific user
  static Future<void> getUserTotalMinutes(String userId) async {
    try {
      LoggingService.firebase('Fetching total minutes for user: $userId');

      final userStats = await UserAudioStatsService.getUserAudioStats(userId);

      if (userStats != null) {
        LoggingService.firebase('👤 User $userId Statistics:');
        LoggingService.firebase(
          '  • Total Minutes Uploaded: ${userStats.totalMinutesUploaded}',
        );
        LoggingService.firebase(
          '  • Total Recordings: ${userStats.totalRecordingsCount}',
        );
        LoggingService.firebase(
          '  • Average Minutes Per Recording: ${userStats.averageRecordingMinutes.toStringAsFixed(1)}',
        );
        LoggingService.firebase(
          '  • First Recording: ${userStats.formattedFirstRecordingDate}',
        );
        LoggingService.firebase(
          '  • Last Recording: ${userStats.formattedLastRecordingDate}',
        );
        LoggingService.firebase(
          '  • Days Since Last Recording: ${userStats.daysSinceLastRecording}',
        );
        LoggingService.firebase(
          '  • Is Active User: ${userStats.isActiveUser}',
        );
      } else {
        LoggingService.firebase('ℹ️ No statistics found for user $userId');
      }
    } catch (e) {
      LoggingService.error(
        'Error fetching user stats: $e',
        'QueryTotalMinutesExample',
      );
    }
  }

  /// Get all users with their total minutes (custom query)
  static Future<List<Map<String, dynamic>>>
  getAllUsersWithTotalMinutes() async {
    try {
      LoggingService.firebase('Fetching all users with their total minutes...');

      // This gets ALL users from the user_audio_stats collection
      final firestore = FirebaseFirestore.instance;
      final querySnapshot = await firestore
          .collection('user_audio_stats')
          .get();

      List<Map<String, dynamic>> allUsersStats = [];

      for (final doc in querySnapshot.docs) {
        final stats = UserAudioStats.fromFirestore(doc.data());
        allUsersStats.add({
          'userId': stats.userId,
          'totalMinutes': stats.totalMinutesUploaded,
          'totalRecordings': stats.totalRecordingsCount,
          'averageMinutes': stats.averageRecordingMinutes,
          'firstRecording': stats.firstRecordingAt,
          'lastRecording': stats.lastRecordingAt,
          'isActive': stats.isActiveUser,
        });
      }

      // Sort by total minutes (highest first)
      allUsersStats.sort(
        (a, b) => b['totalMinutes'].compareTo(a['totalMinutes']),
      );

      LoggingService.firebase(
        '📋 All ${allUsersStats.length} Users by Total Minutes:',
      );
      for (int i = 0; i < allUsersStats.length; i++) {
        final user = allUsersStats[i];
        LoggingService.firebase(
          '  ${i + 1}. User ${user['userId'].toString().substring(0, 8)}...: ${user['totalMinutes']} minutes',
        );
      }

      return allUsersStats;
    } catch (e) {
      LoggingService.error(
        'Error fetching all users stats: $e',
        'QueryTotalMinutesExample',
      );
      return [];
    }
  }

  /// Generate a comprehensive report of all users and their recording statistics
  static Future<String> generateTotalMinutesReport() async {
    try {
      final platformStats = await UserAudioStatsService.getPlatformStats();
      final topUsers = await UserAudioStatsService.getTopUsersByMinutes(
        limit: 10,
      );

      final report = StringBuffer();
      report.writeln('🎵 TOTAL MINUTES RECORDED REPORT');
      report.writeln('=' * 50);
      report.writeln();

      // Platform overview
      report.writeln('📊 PLATFORM OVERVIEW');
      report.writeln('  Total Users: ${platformStats['totalUsers']}');
      report.writeln(
        '  Total Minutes Uploaded: ${platformStats['totalMinutesUploaded']}',
      );
      report.writeln('  Total Recordings: ${platformStats['totalRecordings']}');
      report.writeln(
        '  Active Users (30 days): ${platformStats['activeUsers']}',
      );
      report.writeln(
        '  Average Minutes/User: ${platformStats['averageMinutesPerUser']?.toStringAsFixed(1)}',
      );
      report.writeln();

      // Top users
      report.writeln('🏆 TOP 10 USERS BY TOTAL MINUTES');
      for (int i = 0; i < topUsers.length; i++) {
        final user = topUsers[i];
        report.writeln(
          '  ${i + 1}. User ${user.userId.substring(0, 8)}... - ${user.totalMinutesUploaded} min (${user.totalRecordingsCount} recordings)',
        );
      }
      report.writeln();

      report.writeln('📅 Generated: ${DateTime.now()}');

      return report.toString();
    } catch (e) {
      return '❌ Error generating report: $e';
    }
  }
}

/// Example usage in a Flutter widget
class TotalMinutesQueryScreen extends StatefulWidget {
  const TotalMinutesQueryScreen({super.key});

  @override
  State<TotalMinutesQueryScreen> createState() =>
      _TotalMinutesQueryScreenState();
}

class _TotalMinutesQueryScreenState extends State<TotalMinutesQueryScreen> {
  String _results = 'Click a button to query total minutes data...';
  bool _loading = false;

  void _setLoading(bool loading) {
    setState(() {
      _loading = loading;
    });
  }

  void _setResults(String results) {
    setState(() {
      _results = results;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Query Total Minutes'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Query Firebase for Total Minutes Recorded Per User',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),

            // Action buttons
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: _loading
                      ? null
                      : () async {
                          _setLoading(true);
                          await QueryTotalMinutesExample.getPlatformWideTotalMinutes();
                          _setResults('Platform stats logged to console');
                          _setLoading(false);
                        },
                  icon: const Icon(Icons.analytics),
                  label: const Text('Platform Stats'),
                ),

                ElevatedButton.icon(
                  onPressed: _loading
                      ? null
                      : () async {
                          _setLoading(true);
                          await QueryTotalMinutesExample.getTopUsersByMinutes(
                            limit: 10,
                          );
                          _setResults('Top 10 users logged to console');
                          _setLoading(false);
                        },
                  icon: const Icon(Icons.leaderboard),
                  label: const Text('Top Users'),
                ),

                ElevatedButton.icon(
                  onPressed: _loading
                      ? null
                      : () async {
                          _setLoading(true);
                          final allUsers =
                              await QueryTotalMinutesExample.getAllUsersWithTotalMinutes();
                          _setResults(
                            'Found ${allUsers.length} users. Check console for details.',
                          );
                          _setLoading(false);
                        },
                  icon: const Icon(Icons.people),
                  label: const Text('All Users'),
                ),

                ElevatedButton.icon(
                  onPressed: _loading
                      ? null
                      : () async {
                          _setLoading(true);
                          final report =
                              await QueryTotalMinutesExample.generateTotalMinutesReport();
                          _setResults(report);
                          _setLoading(false);
                        },
                  icon: const Icon(Icons.report),
                  label: const Text('Generate Report'),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Results display
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: SingleChildScrollView(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : Text(
                          _results,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
