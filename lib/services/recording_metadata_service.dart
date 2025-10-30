import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/cloud_recording.dart';
import '../services/logging_service.dart';
import '../services/user_audio_stats_service.dart';

/// Service for managing recording metadata in Firestore
class RecordingMetadataService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get user recordings collection reference
  static CollectionReference _getUserRecordingsCollection(String userId) {
    return _firestore
        .collection('user_recordings')
        .doc(userId)
        .collection('recordings');
  }

  /// Save recording metadata to Firestore
  /// This method should only be called when recording is actually uploaded to cloud
  static Future<void> saveRecordingMetadata(CloudRecording recording) async {
    try {
      LoggingService.firebase('Saving recording metadata: ${recording.id}');

      final collection = _getUserRecordingsCollection(recording.userId);
      await collection.doc(recording.id).set(recording.toFirestore());

      // Only update user audio statistics for uploaded recordings
      if (recording.isUploaded) {
        await UserAudioStatsService.onRecordingAdded(recording);
        LoggingService.firebase(
          'Updated audio statistics for uploaded recording: ${recording.id}',
        );
      } else {
        LoggingService.firebase(
          'Skipped audio statistics update for local-only recording: ${recording.id}',
        );
      }

      LoggingService.firebase(
        'Successfully saved recording metadata: ${recording.id}',
      );
    } catch (e) {
      LoggingService.error(
        'Failed to save recording metadata: $e',
        'RecordingMetadata',
      );
      rethrow;
    }
  }

  /// Save local recording metadata (does not trigger audio stats update)
  /// Used when recording is saved locally but not yet uploaded to cloud
  static Future<void> saveLocalRecordingMetadata(
    CloudRecording recording,
  ) async {
    try {
      LoggingService.firebase(
        'Saving local recording metadata: ${recording.id}',
      );

      // This is for local-only recordings that haven't been uploaded yet
      // We don't save to Firestore or update audio stats until manual upload

      LoggingService.firebase(
        'Local recording saved (not counted in audio stats): ${recording.id}',
      );
    } catch (e) {
      LoggingService.error(
        'Failed to save local recording metadata: $e',
        'RecordingMetadata',
      );
      rethrow;
    }
  }

  /// Get user's recordings from Firestore
  static Future<List<CloudRecording>> getUserRecordings(String userId) async {
    try {
      LoggingService.firebase('Fetching recordings for user: $userId');

      final collection = _getUserRecordingsCollection(userId);
      final querySnapshot = await collection
          .orderBy('dateTime', descending: true)
          .limit(100) // Limit to recent 100 recordings
          .get();

      final recordings = querySnapshot.docs
          .map(
            (doc) => CloudRecording.fromFirestore(
              doc.data() as Map<String, dynamic>,
              doc.id,
            ),
          )
          .toList();

      LoggingService.firebase(
        'Retrieved ${recordings.length} recordings for user: $userId',
      );
      return recordings;
    } catch (e) {
      LoggingService.error(
        'Failed to get user recordings: $e',
        'RecordingMetadata',
      );
      rethrow;
    }
  }

  /// Get a specific recording by ID
  static Future<CloudRecording?> getRecording(
    String userId,
    String recordingId,
  ) async {
    try {
      LoggingService.firebase(
        'Fetching recording: $recordingId for user: $userId',
      );

      final collection = _getUserRecordingsCollection(userId);
      final doc = await collection.doc(recordingId).get();

      if (!doc.exists) {
        LoggingService.firebase('Recording not found: $recordingId');
        return null;
      }

      final recording = CloudRecording.fromFirestore(
        doc.data() as Map<String, dynamic>,
        doc.id,
      );

      LoggingService.firebase('Retrieved recording: $recordingId');
      return recording;
    } catch (e) {
      LoggingService.error('Failed to get recording: $e', 'RecordingMetadata');
      rethrow;
    }
  }

  /// Delete recording metadata from Firestore
  static Future<void> deleteRecordingMetadata(
    String userId,
    String recordingId,
  ) async {
    try {
      LoggingService.firebase('Deleting recording metadata: $recordingId');

      // Get recording data first for stats update
      final recordingToDelete = await getRecording(userId, recordingId);
      if (recordingToDelete == null) {
        LoggingService.firebase(
          'Recording not found for deletion: $recordingId',
        );
        return; // Recording doesn't exist, nothing to delete
      }

      // CRITICAL DEBUG: Check Firebase Auth state before Firestore delete
      final auth = FirebaseAuth.instance;
      final currentUser = auth.currentUser;

      LoggingService.firebase('=== FIRESTORE DELETE AUTH DEBUG START ===');
      LoggingService.firebase('Delete operation for user: $userId');
      LoggingService.firebase('Firebase Auth user: ${currentUser?.uid}');
      LoggingService.firebase(
        'Auth state match: ${currentUser?.uid == userId}',
      );
      LoggingService.firebase('User authenticated: ${currentUser != null}');

      if (currentUser == null) {
        LoggingService.error(
          'CRITICAL: Firebase Auth user is NULL during Firestore delete',
          'RecordingMetadata',
        );
        throw Exception(
          'Firebase Auth user is NULL - cannot delete from Firestore',
        );
      }

      if (currentUser.uid != userId) {
        LoggingService.error(
          'CRITICAL: User ID mismatch during Firestore delete',
          'RecordingMetadata',
        );
        LoggingService.error(
          'Firebase Auth UID: ${currentUser.uid}',
          'RecordingMetadata',
        );
        LoggingService.error('Expected UID: $userId', 'RecordingMetadata');
        throw Exception('User ID mismatch - cannot delete from Firestore');
      }

      // Force refresh auth token for Firestore
      String? authToken;
      try {
        authToken = await currentUser.getIdToken(true);
        if (authToken != null) {
          LoggingService.firebase(
            'Firestore auth token refreshed: ${authToken.length} chars',
          );
        } else {
          LoggingService.error(
            'CRITICAL: Auth token is NULL after refresh',
            'RecordingMetadata',
          );
          throw Exception('Auth token refresh returned NULL');
        }
      } catch (tokenError) {
        LoggingService.error(
          'CRITICAL: Failed to refresh token for Firestore delete',
          'RecordingMetadata',
        );
        LoggingService.error('Token error: $tokenError', 'RecordingMetadata');
        throw Exception(
          'Auth token refresh failed for Firestore delete: $tokenError',
        );
      }

      LoggingService.firebase('=== FIRESTORE DELETE AUTH DEBUG END ===');

      final collection = _getUserRecordingsCollection(userId);
      final docPath = 'user_recordings/$userId/recordings/$recordingId';
      LoggingService.firebase('Firestore delete path: $docPath');

      await collection.doc(recordingId).delete();

      // Update user audio statistics after successful deletion
      await UserAudioStatsService.onRecordingDeleted(recordingToDelete);

      LoggingService.firebase(
        'Successfully deleted recording metadata: $recordingId',
      );
    } catch (e, stackTrace) {
      LoggingService.error(
        'Failed to delete recording metadata: $e',
        'RecordingMetadata',
      );
      LoggingService.error('Stack trace: $stackTrace', 'RecordingMetadata');

      // Detailed Firestore error analysis
      if (e.toString().contains('permission-denied')) {
        LoggingService.error(
          '=== FIRESTORE PERMISSION ERROR ANALYSIS ===',
          'RecordingMetadata',
        );
        LoggingService.error(
          'Error: Firestore permission denied',
          'RecordingMetadata',
        );
        LoggingService.error('Possible causes:', 'RecordingMetadata');
        LoggingService.error(
          '1. Firebase Auth user is NULL (not signed in)',
          'RecordingMetadata',
        );
        LoggingService.error(
          '2. Firebase Auth token expired',
          'RecordingMetadata',
        );
        LoggingService.error(
          '3. Firestore rules block delete operation',
          'RecordingMetadata',
        );
        LoggingService.error(
          '4. User ID mismatch between auth and document path',
          'RecordingMetadata',
        );
        LoggingService.error('=== END ANALYSIS ===', 'RecordingMetadata');
      }

      rethrow;
    }
  }

  /// Update recording metadata
  static Future<void> updateRecordingMetadata(CloudRecording recording) async {
    try {
      LoggingService.firebase('Updating recording metadata: ${recording.id}');

      final collection = _getUserRecordingsCollection(recording.userId);
      await collection.doc(recording.id).update(recording.toFirestore());

      LoggingService.firebase(
        'Successfully updated recording metadata: ${recording.id}',
      );
    } catch (e) {
      LoggingService.error(
        'Failed to update recording metadata: $e',
        'RecordingMetadata',
      );
      rethrow;
    }
  }

  /// Get recordings count for user
  static Future<int> getUserRecordingsCount(String userId) async {
    try {
      final collection = _getUserRecordingsCollection(userId);
      final querySnapshot = await collection.count().get();

      final count = querySnapshot.count ?? 0;
      LoggingService.firebase('User $userId has $count recordings');
      return count;
    } catch (e) {
      LoggingService.error(
        'Failed to get recordings count: $e',
        'RecordingMetadata',
      );
      return 0;
    }
  }

  /// Get total duration of all user recordings
  static Future<Duration> getTotalRecordingDuration(String userId) async {
    try {
      final collection = _getUserRecordingsCollection(userId);
      final querySnapshot = await collection.get();

      int totalMilliseconds = 0;
      for (final doc in querySnapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final duration = data['duration'] as int? ?? 0;
        totalMilliseconds += duration;
      }

      final totalDuration = Duration(milliseconds: totalMilliseconds);
      LoggingService.firebase(
        'User $userId total recording duration: ${totalDuration.inMinutes} minutes',
      );
      return totalDuration;
    } catch (e) {
      LoggingService.error(
        'Failed to get total duration: $e',
        'RecordingMetadata',
      );
      return Duration.zero;
    }
  }

  /// Search recordings by name
  static Future<List<CloudRecording>> searchRecordings(
    String userId,
    String searchTerm,
  ) async {
    try {
      LoggingService.firebase('Searching recordings for: "$searchTerm"');

      final collection = _getUserRecordingsCollection(userId);

      // Firestore doesn't support case-insensitive search, so we get all and filter
      final querySnapshot = await collection
          .orderBy('dateTime', descending: true)
          .get();

      final recordings = querySnapshot.docs
          .map(
            (doc) => CloudRecording.fromFirestore(
              doc.data() as Map<String, dynamic>,
              doc.id,
            ),
          )
          .where(
            (recording) => recording.customName.toLowerCase().contains(
              searchTerm.toLowerCase(),
            ),
          )
          .toList();

      LoggingService.firebase(
        'Found ${recordings.length} recordings matching "$searchTerm"',
      );
      return recordings;
    } catch (e) {
      LoggingService.error(
        'Failed to search recordings: $e',
        'RecordingMetadata',
      );
      rethrow;
    }
  }

  /// Get recordings by date range
  static Future<List<CloudRecording>> getRecordingsByDateRange(
    String userId,
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      LoggingService.firebase(
        'Fetching recordings from ${startDate.toIso8601String()} to ${endDate.toIso8601String()}',
      );

      final collection = _getUserRecordingsCollection(userId);
      final querySnapshot = await collection
          .where(
            'dateTime',
            isGreaterThanOrEqualTo: startDate.toIso8601String(),
          )
          .where('dateTime', isLessThanOrEqualTo: endDate.toIso8601String())
          .orderBy('dateTime', descending: true)
          .get();

      final recordings = querySnapshot.docs
          .map(
            (doc) => CloudRecording.fromFirestore(
              doc.data() as Map<String, dynamic>,
              doc.id,
            ),
          )
          .toList();

      LoggingService.firebase(
        'Retrieved ${recordings.length} recordings in date range',
      );
      return recordings;
    } catch (e) {
      LoggingService.error(
        'Failed to get recordings by date range: $e',
        'RecordingMetadata',
      );
      rethrow;
    }
  }

  /// Cleanup old recordings (older than specified days)
  static Future<void> cleanupOldRecordings(
    String userId,
    int daysToKeep,
  ) async {
    try {
      final cutoffDate = DateTime.now().subtract(Duration(days: daysToKeep));

      LoggingService.firebase(
        'Cleaning up recordings older than ${cutoffDate.toIso8601String()}',
      );

      final collection = _getUserRecordingsCollection(userId);
      final querySnapshot = await collection
          .where('dateTime', isLessThan: cutoffDate.toIso8601String())
          .get();

      final batch = _firestore.batch();
      int deleteCount = 0;

      for (final doc in querySnapshot.docs) {
        batch.delete(doc.reference);
        deleteCount++;
      }

      if (deleteCount > 0) {
        await batch.commit();
        LoggingService.firebase('Cleaned up $deleteCount old recordings');
      }
    } catch (e) {
      LoggingService.error(
        'Failed to cleanup old recordings: $e',
        'RecordingMetadata',
      );
      rethrow;
    }
  }

  /// Listen to real-time updates for user recordings
  static Stream<List<CloudRecording>> getUserRecordingsStream(String userId) {
    try {
      final collection = _getUserRecordingsCollection(userId);

      return collection
          .orderBy('dateTime', descending: true)
          .limit(100)
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map(
                  (doc) => CloudRecording.fromFirestore(
                    doc.data() as Map<String, dynamic>,
                    doc.id,
                  ),
                )
                .toList(),
          );
    } catch (e) {
      LoggingService.error(
        'Failed to create recordings stream: $e',
        'RecordingMetadata',
      );
      rethrow;
    }
  }
}
