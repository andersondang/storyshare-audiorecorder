import 'dart:math';
import '../models/cloud_recording.dart';
import '../services/user_audio_stats_service.dart';
import '../services/logging_service.dart';

/// Testing and validation utilities for the audio statistics system
class AudioStatsTestingService {
  /// Generate test recording data for validation
  static List<CloudRecording> generateTestRecordings(
    String userId, {
    int count = 10,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    final recordings = <CloudRecording>[];
    final random = Random();

    final start =
        startDate ?? DateTime.now().subtract(const Duration(days: 30));
    final end = endDate ?? DateTime.now();
    final dateRange = end.difference(start).inDays;

    for (int i = 0; i < count; i++) {
      // Random date within range
      final randomDays = random.nextInt(dateRange);
      final recordingDate = start.add(Duration(days: randomDays));

      // Random duration between 30 seconds and 5 minutes
      final randomSeconds = 30 + random.nextInt(270); // 30-300 seconds
      final duration = Duration(seconds: randomSeconds);

      final recording = CloudRecording(
        id: 'test_recording_${i + 1}',
        customName: 'Test Recording ${i + 1}',
        localFilePath: '/test/path/recording_${i + 1}.m4a',
        dateTime: recordingDate,
        duration: duration,
        userId: userId,
        isUploaded: true,
        fileSizeBytes: 1024 * 1024 + random.nextInt(5 * 1024 * 1024), // 1-6MB
      );

      recordings.add(recording);
    }

    // Sort by date
    recordings.sort((a, b) => a.dateTime.compareTo(b.dateTime));

    LoggingService.firebase(
      'Generated ${recordings.length} test recordings for user $userId',
    );

    return recordings;
  }

  /// Validate audio statistics against actual recordings
  static Future<bool> validateUserAudioStats(
    String userId,
    List<CloudRecording> actualRecordings,
  ) async {
    try {
      LoggingService.firebase('Validating audio stats for user: $userId');

      // Get current stats from Firestore
      final currentStats = await UserAudioStatsService.getUserAudioStats(
        userId,
      );

      if (currentStats == null) {
        LoggingService.error(
          'No audio stats found for validation',
          'AudioStatsTestingService',
        );
        return false;
      }

      // Calculate expected stats from actual recordings
      int expectedMinutes = 0;
      DateTime? expectedFirstRecording;
      DateTime? expectedLastRecording;

      for (final recording in actualRecordings) {
        expectedMinutes += (recording.duration.inMilliseconds / 60000).ceil();

        if (expectedFirstRecording == null ||
            recording.dateTime.isBefore(expectedFirstRecording)) {
          expectedFirstRecording = recording.dateTime;
        }

        if (expectedLastRecording == null ||
            recording.dateTime.isAfter(expectedLastRecording)) {
          expectedLastRecording = recording.dateTime;
        }
      }

      // Compare stats
      final minutesMatch = currentStats.totalMinutesUploaded == expectedMinutes;
      final countMatch =
          currentStats.totalRecordingsCount == actualRecordings.length;

      final firstRecordingMatch =
          expectedFirstRecording == null ||
          _datesEqual(currentStats.firstRecordingAt, expectedFirstRecording);

      final lastRecordingMatch =
          expectedLastRecording == null ||
          (currentStats.lastRecordingAt != null &&
              _datesEqual(
                currentStats.lastRecordingAt!,
                expectedLastRecording,
              ));

      final allMatch =
          minutesMatch &&
          countMatch &&
          firstRecordingMatch &&
          lastRecordingMatch;

      // Log validation results
      LoggingService.firebase('=== AUDIO STATS VALIDATION RESULTS ===');
      LoggingService.firebase('User ID: $userId');
      LoggingService.firebase(
        'Expected Minutes: $expectedMinutes, Actual: ${currentStats.totalMinutesUploaded}, Match: $minutesMatch',
      );
      LoggingService.firebase(
        'Expected Count: ${actualRecordings.length}, Actual: ${currentStats.totalRecordingsCount}, Match: $countMatch',
      );
      LoggingService.firebase('First Recording Match: $firstRecordingMatch');
      LoggingService.firebase('Last Recording Match: $lastRecordingMatch');
      LoggingService.firebase(
        'Overall Validation: ${allMatch ? 'PASSED' : 'FAILED'}',
      );
      LoggingService.firebase('=== END VALIDATION ===');

      return allMatch;
    } catch (e) {
      LoggingService.error(
        'Error validating audio stats: $e',
        'AudioStatsTestingService',
      );
      return false;
    }
  }

  /// Test the audio statistics system end-to-end
  static Future<bool> runFullSystemTest(String userId) async {
    try {
      LoggingService.firebase(
        'Starting full audio stats system test for user: $userId',
      );

      // Step 1: Initialize clean stats
      await UserAudioStatsService.initializeUserAudioStats(userId);
      LoggingService.firebase('✓ Step 1: Initialized clean stats');

      // Step 2: Generate test recordings
      final testRecordings = generateTestRecordings(userId, count: 5);
      LoggingService.firebase('✓ Step 2: Generated test recordings');

      // Step 3: Simulate adding recordings
      for (final recording in testRecordings) {
        await UserAudioStatsService.onRecordingAdded(recording);
      }
      LoggingService.firebase('✓ Step 3: Simulated adding recordings');

      // Step 4: Validate stats after additions
      final addValidation = await validateUserAudioStats(
        userId,
        testRecordings,
      );
      if (!addValidation) {
        LoggingService.error(
          'Step 4 failed: Stats validation after additions',
          'AudioStatsTestingService',
        );
        return false;
      }
      LoggingService.firebase('✓ Step 4: Validated stats after additions');

      // Step 5: Remove some recordings
      final recordingsToRemove = testRecordings.take(2).toList();
      for (final recording in recordingsToRemove) {
        await UserAudioStatsService.onRecordingDeleted(recording);
      }
      LoggingService.firebase('✓ Step 5: Simulated removing recordings');

      // Step 6: Validate stats after deletions
      final remainingRecordings = testRecordings.skip(2).toList();
      final deleteValidation = await validateUserAudioStats(
        userId,
        remainingRecordings,
      );
      if (!deleteValidation) {
        LoggingService.error(
          'Step 6 failed: Stats validation after deletions',
          'AudioStatsTestingService',
        );
        return false;
      }
      LoggingService.firebase('✓ Step 6: Validated stats after deletions');

      // Step 7: Test recalculation
      await UserAudioStatsService.recalculateUserAudioStats(userId);
      LoggingService.firebase('✓ Step 7: Tested stats recalculation');

      // Step 8: Final validation
      final finalValidation = await validateUserAudioStats(
        userId,
        remainingRecordings,
      );
      if (!finalValidation) {
        LoggingService.error(
          'Step 8 failed: Final stats validation',
          'AudioStatsTestingService',
        );
        return false;
      }
      LoggingService.firebase('✓ Step 8: Final validation passed');

      LoggingService.firebase('🎉 Full system test PASSED for user: $userId');
      return true;
    } catch (e) {
      LoggingService.error(
        'Full system test FAILED: $e',
        'AudioStatsTestingService',
      );
      return false;
    }
  }

  /// Generate detailed stats report for a user
  static Future<String> generateUserStatsReport(String userId) async {
    try {
      final stats = await UserAudioStatsService.getUserAudioStats(userId);

      if (stats == null) {
        return 'No audio statistics found for user: $userId';
      }

      final report = StringBuffer();
      report.writeln('=== AUDIO STATISTICS REPORT ===');
      report.writeln('User ID: $userId');
      report.writeln('Generated: ${DateTime.now().toIso8601String()}');
      report.writeln('');
      report.writeln('📊 SUMMARY STATISTICS');
      report.writeln('Total Audio Time: ${stats.formattedTotalTime}');
      report.writeln('Total Recordings: ${stats.totalRecordingsCount}');
      report.writeln(
        'Average Recording Length: ${stats.formattedAverageLength}',
      );
      report.writeln('');
      report.writeln('📅 TIMELINE');
      report.writeln(
        'First Recording: ${DateTime.parse(stats.firstRecordingAt.toIso8601String()).toLocal()}',
      );
      if (stats.lastRecordingAt != null) {
        report.writeln('Last Recording: ${stats.formattedLastRecording}');
        report.writeln(
          'Days Since Last Recording: ${stats.daysSinceLastRecording}',
        );
      }
      report.writeln('');
      report.writeln('🎯 USER STATUS');
      report.writeln('Active User: ${stats.isActiveUser ? 'Yes' : 'No'}');
      report.writeln(
        'Recording Frequency: ${stats.recordingsPerDay.toStringAsFixed(2)} per day',
      );
      report.writeln('');
      report.writeln('📈 FORMATTED DISPLAYS');
      report.writeln('Short Format: ${stats.formattedTotalTimeShort}');
      report.writeln('Full Format: ${stats.formattedTotalTime}');
      report.writeln('===============================');

      return report.toString();
    } catch (e) {
      return 'Error generating report: $e';
    }
  }

  /// Compare two users' audio statistics
  static Future<String> compareUserStats(String userId1, String userId2) async {
    try {
      final stats1 = await UserAudioStatsService.getUserAudioStats(userId1);
      final stats2 = await UserAudioStatsService.getUserAudioStats(userId2);

      final report = StringBuffer();
      report.writeln('=== USER COMPARISON REPORT ===');
      report.writeln('User 1: $userId1');
      report.writeln('User 2: $userId2');
      report.writeln('Generated: ${DateTime.now().toIso8601String()}');
      report.writeln('');

      if (stats1 == null && stats2 == null) {
        report.writeln('No statistics found for either user.');
        return report.toString();
      }

      final minutes1 = stats1?.totalMinutesUploaded ?? 0;
      final minutes2 = stats2?.totalMinutesUploaded ?? 0;
      final recordings1 = stats1?.totalRecordingsCount ?? 0;
      final recordings2 = stats2?.totalRecordingsCount ?? 0;

      report.writeln('📊 TOTAL AUDIO TIME');
      report.writeln('User 1: ${stats1?.formattedTotalTime ?? '0 minutes'}');
      report.writeln('User 2: ${stats2?.formattedTotalTime ?? '0 minutes'}');
      report.writeln(
        'Winner: ${minutes1 > minutes2
            ? 'User 1'
            : minutes1 < minutes2
            ? 'User 2'
            : 'Tie'}',
      );
      report.writeln('');

      report.writeln('📈 RECORDING COUNT');
      report.writeln('User 1: $recordings1 recordings');
      report.writeln('User 2: $recordings2 recordings');
      report.writeln(
        'Winner: ${recordings1 > recordings2
            ? 'User 1'
            : recordings1 < recordings2
            ? 'User 2'
            : 'Tie'}',
      );
      report.writeln('');

      report.writeln('⚖️ ACTIVITY STATUS');
      report.writeln(
        'User 1: ${stats1?.isActiveUser == true ? 'Active' : 'Inactive'}',
      );
      report.writeln(
        'User 2: ${stats2?.isActiveUser == true ? 'Active' : 'Inactive'}',
      );
      report.writeln('=============================');

      return report.toString();
    } catch (e) {
      return 'Error generating comparison: $e';
    }
  }

  /// Helper method to compare dates (ignoring milliseconds)
  static bool _datesEqual(DateTime date1, DateTime date2) {
    return date1.year == date2.year &&
        date1.month == date2.month &&
        date1.day == date2.day &&
        date1.hour == date2.hour &&
        date1.minute == date2.minute &&
        date1.second == date2.second;
  }

  /// Clean up test data
  static Future<void> cleanupTestData(String userId) async {
    try {
      LoggingService.firebase('Cleaning up test data for user: $userId');
      await UserAudioStatsService.deleteUserAudioStats(userId);
      LoggingService.firebase('Test data cleaned up for user: $userId');
    } catch (e) {
      LoggingService.error(
        'Error cleaning up test data: $e',
        'AudioStatsTestingService',
      );
    }
  }
}
