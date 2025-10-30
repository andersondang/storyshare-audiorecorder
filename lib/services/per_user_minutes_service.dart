import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_audio_stats.dart';
import 'logging_service.dart';

/// Simple service to get per-user total minutes recorded
class PerUserMinutesService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get total minutes for each user in a simple format
  static Future<Map<String, int>> getUserTotalMinutesMap() async {
    try {
      LoggingService.firebase('Fetching total minutes map for all users');

      final querySnapshot = await _firestore
          .collection('user_audio_stats')
          .orderBy('totalMinutesUploaded', descending: true)
          .get();

      final Map<String, int> userMinutesMap = {};

      for (final doc in querySnapshot.docs) {
        final stats = UserAudioStats.fromFirestore(doc.data());
        userMinutesMap[stats.userId] = stats.totalMinutesUploaded;
      }

      LoggingService.firebase(
        'Retrieved total minutes for ${userMinutesMap.length} users',
      );

      return userMinutesMap;
    } catch (e) {
      LoggingService.error(
        'Failed to get user total minutes map: $e',
        'PerUserMinutesService',
      );
      return {};
    }
  }

  /// Get total minutes for each user with detailed info
  static Future<List<UserMinutesInfo>> getUserTotalMinutesList({
    int? limit,
    int? minimumMinutes,
  }) async {
    try {
      LoggingService.firebase('Fetching detailed user minutes list');

      Query query = _firestore
          .collection('user_audio_stats')
          .orderBy('totalMinutesUploaded', descending: true);

      if (minimumMinutes != null && minimumMinutes > 0) {
        query = query.where(
          'totalMinutesUploaded',
          isGreaterThanOrEqualTo: minimumMinutes,
        );
      }

      if (limit != null && limit > 0) {
        query = query.limit(limit);
      }

      final querySnapshot = await query.get();

      final List<UserMinutesInfo> userMinutesList = [];

      for (final doc in querySnapshot.docs) {
        final stats = UserAudioStats.fromFirestore(doc.data());
        userMinutesList.add(
          UserMinutesInfo(
            userId: stats.userId,
            totalMinutes: stats.totalMinutesUploaded,
            totalRecordings: stats.totalRecordingsCount,
            averageMinutesPerRecording: stats.averageRecordingMinutes,
            firstRecordingDate: stats.firstRecordingAt,
            lastRecordingDate: stats.lastRecordingAt,
            isActiveUser: stats.isActiveUser,
          ),
        );
      }

      LoggingService.firebase(
        'Retrieved detailed info for ${userMinutesList.length} users',
      );

      return userMinutesList;
    } catch (e) {
      LoggingService.error(
        'Failed to get user total minutes list: $e',
        'PerUserMinutesService',
      );
      return [];
    }
  }

  /// Print per-user total minutes to console (useful for debugging)
  static Future<void> printUserTotalMinutes({int? topN}) async {
    try {
      final userMinutesList = await getUserTotalMinutesList(limit: topN);

      LoggingService.firebase(
        '\n🎵 PER-USER TOTAL MINUTES ${topN != null ? '(TOP $topN)' : ''}',
      );
      LoggingService.firebase('=' * 60);

      if (userMinutesList.isEmpty) {
        LoggingService.firebase('No users found.');
        return;
      }

      for (int i = 0; i < userMinutesList.length; i++) {
        final user = userMinutesList[i];
        final userIdShort = user.userId.length > 12
            ? '${user.userId.substring(0, 12)}...'
            : user.userId;

        LoggingService.firebase(
          '${(i + 1).toString().padLeft(3)}. $userIdShort - ${user.totalMinutes} minutes (${user.totalRecordings} recordings)',
        );
      }

      final totalMinutes = userMinutesList.fold(
        0,
        (total, user) => total + user.totalMinutes,
      );
      final totalRecordings = userMinutesList.fold(
        0,
        (total, user) => total + user.totalRecordings,
      );

      LoggingService.firebase('');
      LoggingService.firebase('📊 SUMMARY:');
      LoggingService.firebase('   Total Users: ${userMinutesList.length}');
      LoggingService.firebase('   Total Minutes: $totalMinutes');
      LoggingService.firebase('   Total Recordings: $totalRecordings');
      LoggingService.firebase(
        '   Average Minutes/User: ${userMinutesList.isNotEmpty ? (totalMinutes / userMinutesList.length).toStringAsFixed(1) : '0'}',
      );
      LoggingService.firebase('');
    } catch (e) {
      LoggingService.error(
        'Error printing user total minutes: $e',
        'PerUserMinutesService',
      );
    }
  }

  /// Get total minutes for a specific user
  static Future<int> getUserTotalMinutes(String userId) async {
    try {
      final doc = await _firestore
          .collection('user_audio_stats')
          .doc(userId)
          .get();

      if (doc.exists) {
        final stats = UserAudioStats.fromFirestore(doc.data());
        return stats.totalMinutesUploaded;
      } else {
        LoggingService.firebase('No stats found for user: $userId');
        return 0;
      }
    } catch (e) {
      LoggingService.error(
        'Failed to get total minutes for user $userId: $e',
        'PerUserMinutesService',
      );
      return 0;
    }
  }

  /// Get users who have recorded more than the specified minutes
  static Future<List<String>> getUsersWithMinimumMinutes(
    int minimumMinutes,
  ) async {
    try {
      LoggingService.firebase(
        'Finding users with at least $minimumMinutes minutes',
      );

      final querySnapshot = await _firestore
          .collection('user_audio_stats')
          .where('totalMinutesUploaded', isGreaterThanOrEqualTo: minimumMinutes)
          .get();

      final List<String> userIds = querySnapshot.docs
          .map((doc) => doc.id)
          .toList();

      LoggingService.firebase(
        'Found ${userIds.length} users with at least $minimumMinutes minutes',
      );

      return userIds;
    } catch (e) {
      LoggingService.error(
        'Failed to get users with minimum minutes: $e',
        'PerUserMinutesService',
      );
      return [];
    }
  }
}

/// Data class for user minutes information
class UserMinutesInfo {
  final String userId;
  final int totalMinutes;
  final int totalRecordings;
  final double averageMinutesPerRecording;
  final DateTime firstRecordingDate;
  final DateTime? lastRecordingDate;
  final bool isActiveUser;

  UserMinutesInfo({
    required this.userId,
    required this.totalMinutes,
    required this.totalRecordings,
    required this.averageMinutesPerRecording,
    required this.firstRecordingDate,
    this.lastRecordingDate,
    required this.isActiveUser,
  });

  @override
  String toString() {
    return 'User $userId: $totalMinutes minutes ($totalRecordings recordings)';
  }
}
