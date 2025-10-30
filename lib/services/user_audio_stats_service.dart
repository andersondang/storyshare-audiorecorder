import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_audio_stats.dart';
import '../models/cloud_recording.dart';
import '../services/logging_service.dart';

/// Service for managing user audio statistics in Firestore
class UserAudioStatsService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get the user audio stats collection reference
  static CollectionReference get _statsCollection =>
      _firestore.collection('user_audio_stats');

  /// Get user audio statistics
  static Future<UserAudioStats?> getUserAudioStats(String userId) async {
    try {
      LoggingService.firebase('Fetching audio stats for user: $userId');

      final doc = await _statsCollection.doc(userId).get();

      if (!doc.exists) {
        LoggingService.firebase('No audio stats found for user: $userId');
        return null;
      }

      final stats = UserAudioStats.fromFirestore(
        doc.data() as Map<String, dynamic>,
      );

      LoggingService.firebase(
        'Retrieved audio stats for user $userId: ${stats.totalMinutesUploaded} minutes, ${stats.totalRecordingsCount} recordings',
      );

      return stats;
    } catch (e) {
      LoggingService.error(
        'Failed to get user audio stats: $e',
        'UserAudioStatsService',
      );
      return null;
    }
  }

  /// Initialize audio stats for a new user
  static Future<UserAudioStats> initializeUserAudioStats(String userId) async {
    try {
      LoggingService.firebase('Initializing audio stats for user: $userId');

      final initialStats = UserAudioStats.initial(userId);

      await _statsCollection.doc(userId).set(initialStats.toFirestore());

      LoggingService.firebase('Audio stats initialized for user: $userId');
      return initialStats;
    } catch (e) {
      LoggingService.error(
        'Failed to initialize user audio stats: $e',
        'UserAudioStatsService',
      );
      rethrow;
    }
  }

  /// Update audio stats when a recording is added
  static Future<void> onRecordingAdded(CloudRecording recording) async {
    try {
      LoggingService.firebase(
        'Updating audio stats for recording added: ${recording.id}',
      );

      final userId = recording.userId;
      final recordingMinutes = (recording.duration.inMilliseconds / 60000)
          .ceil();

      // Get existing stats or create new ones
      UserAudioStats? existingStats = await getUserAudioStats(userId);

      if (existingStats == null) {
        LoggingService.firebase(
          'No existing stats found, creating initial stats for user: $userId',
        );
        existingStats = UserAudioStats.initial(userId);
      }

      // Update stats
      final updatedStats = existingStats.copyWith(
        totalMinutesUploaded:
            existingStats.totalMinutesUploaded + recordingMinutes,
        totalRecordingsCount: existingStats.totalRecordingsCount + 1,
        lastUpdated: DateTime.now(),
        lastRecordingAt: recording.dateTime,
        // Only update firstRecordingAt if this is the first recording or if it's earlier
        firstRecordingAt: existingStats.totalRecordingsCount == 0
            ? recording.dateTime
            : (recording.dateTime.isBefore(existingStats.firstRecordingAt)
                  ? recording.dateTime
                  : existingStats.firstRecordingAt),
      );

      await _statsCollection.doc(userId).set(updatedStats.toFirestore());

      LoggingService.firebase(
        'Updated audio stats for user $userId: +$recordingMinutes minutes (total: ${updatedStats.totalMinutesUploaded}), +1 recording (total: ${updatedStats.totalRecordingsCount}),',
      );
    } catch (e) {
      LoggingService.error(
        'Failed to update audio stats on recording added: $e',
        'UserAudioStatsService',
      );
      // Don't rethrow - we don't want stats update failures to break recording upload
    }
  }

  /// Update audio stats when a recording is deleted
  static Future<void> onRecordingDeleted(CloudRecording recording) async {
    try {
      LoggingService.firebase(
        'Updating audio stats for recording deleted: ${recording.id}',
      );

      final userId = recording.userId;
      final recordingMinutes = (recording.duration.inMilliseconds / 60000)
          .ceil();

      // Get existing stats
      UserAudioStats? existingStats = await getUserAudioStats(userId);

      if (existingStats == null) {
        LoggingService.firebase(
          'No existing stats found for recording deletion, skipping stats update',
        );
        return;
      }

      // Calculate new totals (ensure they don't go below 0)
      final newMinutesTotal =
          (existingStats.totalMinutesUploaded - recordingMinutes)
              .clamp(0, double.infinity)
              .toInt();
      final newRecordingsCount = (existingStats.totalRecordingsCount - 1)
          .clamp(0, double.infinity)
          .toInt();

      // Update stats
      final updatedStats = existingStats.copyWith(
        totalMinutesUploaded: newMinutesTotal,
        totalRecordingsCount: newRecordingsCount,
        lastUpdated: DateTime.now(),
        // If this was the last recording, clear lastRecordingAt
        lastRecordingAt: newRecordingsCount == 0
            ? null
            : existingStats.lastRecordingAt,
      );

      await _statsCollection.doc(userId).set(updatedStats.toFirestore());

      LoggingService.firebase(
        'Updated audio stats for user $userId: -$recordingMinutes minutes (total: ${updatedStats.totalMinutesUploaded}), -1 recording (total: ${updatedStats.totalRecordingsCount}),',
      );
    } catch (e) {
      LoggingService.error(
        'Failed to update audio stats on recording deleted: $e',
        'UserAudioStatsService',
      );
      // Don't rethrow - we don't want stats update failures to break recording deletion
    }
  }

  /// Recalculate and sync user audio stats from actual recordings
  /// This is useful for fixing any inconsistencies in the stats
  static Future<UserAudioStats> recalculateUserAudioStats(String userId) async {
    try {
      LoggingService.firebase('Recalculating audio stats for user: $userId');

      // Get all user recordings
      final recordingsCollection = _firestore
          .collection('user_recordings')
          .doc(userId)
          .collection('recordings');

      final querySnapshot = await recordingsCollection.get();

      if (querySnapshot.docs.isEmpty) {
        LoggingService.firebase('No recordings found, resetting stats to zero');

        final emptyStats = UserAudioStats.initial(userId);
        await _statsCollection.doc(userId).set(emptyStats.toFirestore());
        return emptyStats;
      }

      // Calculate totals from actual UPLOADED recordings only
      int totalMinutes = 0;
      int uploadedCount = 0;
      DateTime? firstRecording;
      DateTime? lastRecording;

      for (final doc in querySnapshot.docs) {
        final data = doc.data();

        // Only count recordings that have been uploaded to cloud
        // Check both isUploaded field and downloadUrl/cloudDownloadUrl presence for compatibility
        final isUploaded = data['isUploaded'] as bool? ?? false;
        final hasDownloadUrl =
            (data['downloadUrl'] != null &&
                (data['downloadUrl'] as String).isNotEmpty) ||
            (data['cloudDownloadUrl'] != null &&
                (data['cloudDownloadUrl'] as String).isNotEmpty);

        // Consider a recording "uploaded" if it has isUploaded=true OR has a valid downloadUrl
        if (!isUploaded && !hasDownloadUrl) {
          continue; // Skip local-only recordings
        }

        final durationMs = data['duration'] as int? ?? 0;
        final recordingDate = DateTime.parse(data['dateTime']);

        // Add to total minutes (round up partial minutes)
        totalMinutes += (durationMs / 60000).ceil();
        uploadedCount++;

        // Track first and last recording dates
        if (firstRecording == null || recordingDate.isBefore(firstRecording)) {
          firstRecording = recordingDate;
        }
        if (lastRecording == null || recordingDate.isAfter(lastRecording)) {
          lastRecording = recordingDate;
        }
      }

      // Create updated stats (only counting uploaded recordings)
      final recalculatedStats = UserAudioStats(
        userId: userId,
        totalMinutesUploaded: totalMinutes,
        totalRecordingsCount: uploadedCount,
        lastUpdated: DateTime.now(),
        firstRecordingAt: firstRecording ?? DateTime.now(),
        lastRecordingAt: lastRecording,
      );

      // Save to Firestore
      await _statsCollection.doc(userId).set(recalculatedStats.toFirestore());

      LoggingService.firebase(
        'Recalculated audio stats for user $userId: $totalMinutes minutes, $uploadedCount uploaded recordings (${querySnapshot.docs.length} total in Firestore)',
      );

      return recalculatedStats;
    } catch (e) {
      LoggingService.error(
        'Failed to recalculate user audio stats: $e',
        'UserAudioStatsService',
      );
      rethrow;
    }
  }

  /// Get audio stats for the current user
  static Future<UserAudioStats?> getCurrentUserAudioStats() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    return await getUserAudioStats(user.uid);
  }

  /// Calculate total duration directly from Firestore
  /// Returns actual total time in milliseconds and seconds, not rounded minutes
  static Future<Map<String, int>> calculateDirectTotalsFromFirestore(
    String userId,
  ) async {
    try {
      LoggingService.firebase(
        'Calculating total duration from all cloud recordings for user: $userId',
      );

      final recordingsCollection = _firestore
          .collection('user_recordings')
          .doc(userId)
          .collection('recordings');

      final querySnapshot = await recordingsCollection.get();

      int totalDurationMs = 0;
      int totalRecordings = querySnapshot.docs.length;

      for (final doc in querySnapshot.docs) {
        final data = doc.data();

        // Get recording duration and add to total
        final durationMs = data['duration'] as int? ?? 0;
        totalDurationMs += durationMs;
      }

      // Convert to seconds and minutes for display
      final totalSeconds = (totalDurationMs / 1000).round();
      final totalMinutes = (totalSeconds / 60).floor();
      final remainingSeconds = totalSeconds % 60;

      LoggingService.firebase(
        'Total cloud recordings: $totalRecordings recordings, ${totalMinutes}m ${remainingSeconds}s ($totalSeconds total seconds)',
      );

      return {
        'totalDurationMs': totalDurationMs,
        'totalSeconds': totalSeconds,
        'totalMinutes': totalMinutes,
        'remainingSeconds': remainingSeconds,
        'totalRecordings': totalRecordings,
      };
    } catch (e) {
      LoggingService.error(
        'Direct calculation failed: $e',
        'UserAudioStatsService',
      );
      return {'totalMinutes': 0, 'totalRecordings': 0};
    }
  }

  /// Delete user audio stats (used during account deletion)
  static Future<void> deleteUserAudioStats(String userId) async {
    try {
      LoggingService.firebase('Deleting audio stats for user: $userId');

      await _statsCollection.doc(userId).delete();

      LoggingService.firebase('Audio stats deleted for user: $userId');
    } catch (e) {
      LoggingService.error(
        'Failed to delete user audio stats: $e',
        'UserAudioStatsService',
      );
      // Don't rethrow - we don't want stats deletion failure to break account deletion
    }
  }

  /// Get top users by total audio minutes (for admin purposes)
  static Future<List<UserAudioStats>> getTopUsersByMinutes({
    int limit = 10,
  }) async {
    try {
      LoggingService.firebase('Fetching top $limit users by audio minutes');

      final querySnapshot = await _statsCollection
          .orderBy('totalMinutesUploaded', descending: true)
          .limit(limit)
          .get();

      final topUsers = querySnapshot.docs
          .map(
            (doc) => UserAudioStats.fromFirestore(
              doc.data() as Map<String, dynamic>,
            ),
          )
          .toList();

      LoggingService.firebase(
        'Retrieved top ${topUsers.length} users by audio minutes',
      );

      return topUsers;
    } catch (e) {
      LoggingService.error(
        'Failed to get top users by minutes: $e',
        'UserAudioStatsService',
      );
      return [];
    }
  }

  /// Get users with most recordings (for admin purposes)
  static Future<List<UserAudioStats>> getTopUsersByRecordings({
    int limit = 10,
  }) async {
    try {
      LoggingService.firebase('Fetching top $limit users by recording count');

      final querySnapshot = await _statsCollection
          .orderBy('totalRecordingsCount', descending: true)
          .limit(limit)
          .get();

      final topUsers = querySnapshot.docs
          .map(
            (doc) => UserAudioStats.fromFirestore(
              doc.data() as Map<String, dynamic>,
            ),
          )
          .toList();

      LoggingService.firebase(
        'Retrieved top ${topUsers.length} users by recording count',
      );

      return topUsers;
    } catch (e) {
      LoggingService.error(
        'Failed to get top users by recordings: $e',
        'UserAudioStatsService',
      );
      return [];
    }
  }

  /// Get total platform statistics (for admin purposes)
  static Future<Map<String, dynamic>> getPlatformStats() async {
    try {
      LoggingService.firebase('Calculating platform-wide audio statistics');

      final querySnapshot = await _statsCollection.get();

      int totalUsers = querySnapshot.docs.length;
      int totalMinutes = 0;
      int totalRecordings = 0;
      int activeUsers = 0;

      final now = DateTime.now();

      for (final doc in querySnapshot.docs) {
        final stats = UserAudioStats.fromFirestore(
          doc.data() as Map<String, dynamic>,
        );

        totalMinutes += stats.totalMinutesUploaded;
        totalRecordings += stats.totalRecordingsCount;

        // Count as active if recorded in last 30 days
        if (stats.lastRecordingAt != null &&
            now.difference(stats.lastRecordingAt!).inDays <= 30) {
          activeUsers++;
        }
      }

      final platformStats = {
        'totalUsers': totalUsers,
        'totalMinutesUploaded': totalMinutes,
        'totalRecordings': totalRecordings,
        'activeUsers': activeUsers,
        'averageMinutesPerUser': totalUsers > 0 ? totalMinutes / totalUsers : 0,
        'averageRecordingsPerUser': totalUsers > 0
            ? totalRecordings / totalUsers
            : 0,
        'calculatedAt': DateTime.now().toIso8601String(),
      };

      LoggingService.firebase(
        'Platform stats: $totalUsers users, $totalMinutes minutes, $totalRecordings recordings, $activeUsers active',
      );

      return platformStats;
    } catch (e) {
      LoggingService.error(
        'Failed to get platform stats: $e',
        'UserAudioStatsService',
      );
      return {};
    }
  }

  /// Listen to real-time updates for user audio stats
  static Stream<UserAudioStats?> getUserAudioStatsStream(String userId) {
    return _statsCollection.doc(userId).snapshots().map((doc) {
      if (!doc.exists) return null;

      return UserAudioStats.fromFirestore(doc.data());
    });
  }
}
