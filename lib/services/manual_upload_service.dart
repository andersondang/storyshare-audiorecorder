import 'dart:io';
import '../models/cloud_recording.dart';
import '../services/audio_storage_service.dart';
import '../services/recording_metadata_service.dart';
import '../services/logging_service.dart';
import '../services/auth_service.dart';

/// Service for handling manual cloud uploads triggered by user action
class ManualUploadService {
  /// Upload a local recording to cloud storage
  /// This is triggered manually by user clicking the cloud upload button
  static Future<CloudRecording> uploadRecordingToCloud(
    CloudRecording localRecording,
  ) async {
    try {
      // Validate that recording can be uploaded
      if (!localRecording.canUploadToCloud) {
        throw Exception(
          'Recording cannot be uploaded: ${localRecording.syncStatusDescription}',
        );
      }

      // Validate user authentication
      if (!AuthService.isAuthenticated) {
        throw Exception('User must be authenticated to upload recordings');
      }

      final userId = AuthService.currentUserId!;
      if (localRecording.userId != userId) {
        throw Exception('Recording does not belong to authenticated user');
      }

      LoggingService.firebase(
        'Starting manual upload for recording: ${localRecording.id}',
      );

      // Check if local file exists
      if (!await File(localRecording.localFilePath).exists()) {
        throw Exception(
          'Local recording file not found: ${localRecording.localFilePath}',
        );
      }

      // Mark as uploading (state is handled by calling code)

      LoggingService.firebase(
        'Uploading file to Firebase Storage: ${localRecording.id}',
      );

      // Upload file to Firebase Storage
      final downloadUrl = await AudioStorageService.uploadAudioFile(
        File(localRecording.localFilePath),
        localRecording.userId,
        localRecording.id,
      );

      LoggingService.firebase(
        'File uploaded successfully, download URL obtained: ${localRecording.id}',
      );

      // Create final uploaded recording
      final uploadedRecording = localRecording.copyWith(
        cloudDownloadUrl: downloadUrl,
        isUploaded: true,
        isUploading: false,
      );

      // Save metadata to Firestore (this will trigger audio stats update)
      await RecordingMetadataService.saveRecordingMetadata(uploadedRecording);

      LoggingService.firebase(
        'Recording successfully uploaded to cloud: ${localRecording.id}',
      );
      LoggingService.firebase(
        'Duration: ${uploadedRecording.formattedDuration}, Size: ${uploadedRecording.formattedFileSize}',
      );

      return uploadedRecording;
    } catch (e) {
      LoggingService.error(
        'Failed to upload recording ${localRecording.id}: $e',
        'ManualUploadService',
      );

      // Upload failed (state is handled by calling code)

      rethrow;
    }
  }

  /// Upload multiple recordings to cloud storage
  static Future<List<CloudRecording>> uploadMultipleRecordings(
    List<CloudRecording> localRecordings, {
    Function(int completed, int total)? onProgress,
  }) async {
    final uploadedRecordings = <CloudRecording>[];
    final failedUploads = <String, String>{};

    LoggingService.firebase(
      'Starting bulk upload of ${localRecordings.length} recordings',
    );

    for (int i = 0; i < localRecordings.length; i++) {
      final recording = localRecordings[i];

      try {
        if (recording.canUploadToCloud) {
          final uploadedRecording = await uploadRecordingToCloud(recording);
          uploadedRecordings.add(uploadedRecording);
          LoggingService.firebase(
            'Bulk upload progress: ${i + 1}/${localRecordings.length} - Success: ${recording.id}',
          );
        } else {
          LoggingService.firebase(
            'Skipping recording that cannot be uploaded: ${recording.id} - ${recording.syncStatusDescription}',
          );
          uploadedRecordings.add(recording); // Keep original state
        }
      } catch (e) {
        failedUploads[recording.id] = e.toString();
        uploadedRecordings.add(recording); // Keep original state
        LoggingService.error(
          'Bulk upload progress: ${i + 1}/${localRecordings.length} - Failed: ${recording.id} - $e',
          'ManualUploadService',
        );
      }

      // Report progress
      onProgress?.call(i + 1, localRecordings.length);
    }

    LoggingService.firebase(
      'Bulk upload completed: ${uploadedRecordings.length - failedUploads.length}/${localRecordings.length} successful',
    );

    if (failedUploads.isNotEmpty) {
      LoggingService.firebase(
        'Failed uploads: ${failedUploads.keys.join(', ')}',
      );
    }

    return uploadedRecordings;
  }

  /// Check if any recordings are pending upload
  static bool hasRecordingsPendingUpload(List<CloudRecording> recordings) {
    return recordings.any((recording) => recording.isPendingUpload);
  }

  /// Get count of recordings pending upload
  static int getPendingUploadCount(List<CloudRecording> recordings) {
    return recordings.where((recording) => recording.isPendingUpload).length;
  }

  /// Get list of recordings that can be uploaded
  static List<CloudRecording> getUploadableRecordings(
    List<CloudRecording> recordings,
  ) {
    return recordings.where((recording) => recording.canUploadToCloud).toList();
  }

  /// Get estimated upload time for recordings (rough estimate)
  static Duration getEstimatedUploadTime(List<CloudRecording> recordings) {
    final uploadableRecordings = getUploadableRecordings(recordings);

    if (uploadableRecordings.isEmpty) return Duration.zero;

    // Rough estimate: 30 seconds per recording on average
    // This could be refined based on file size and connection speed
    const averageUploadTimePerRecording = Duration(seconds: 30);

    return Duration(
      seconds:
          averageUploadTimePerRecording.inSeconds * uploadableRecordings.length,
    );
  }

  /// Validate that all recordings belong to the current user
  static bool validateRecordingOwnership(List<CloudRecording> recordings) {
    if (!AuthService.isAuthenticated) return false;

    final userId = AuthService.currentUserId!;
    return recordings.every((recording) => recording.userId == userId);
  }

  /// Get upload summary for a list of recordings
  static Map<String, dynamic> getUploadSummary(
    List<CloudRecording> recordings,
  ) {
    final total = recordings.length;
    final uploaded = recordings.where((r) => r.isUploaded).length;
    final uploading = recordings.where((r) => r.isUploading).length;
    final pending = recordings.where((r) => r.isPendingUpload).length;
    final local = recordings
        .where((r) => r.isAvailableLocally && !r.isUploaded)
        .length;

    return {
      'total': total,
      'uploaded': uploaded,
      'uploading': uploading,
      'pending': pending,
      'localOnly': local,
      'uploadProgress': total > 0 ? (uploaded / total * 100).round() : 0,
    };
  }

  /// Create a user-friendly upload summary message
  static String getUploadSummaryMessage(List<CloudRecording> recordings) {
    final summary = getUploadSummary(recordings);

    if (summary['total'] == 0) {
      return 'No recordings found';
    }

    if (summary['pending'] == 0 && summary['uploading'] == 0) {
      return 'All recordings are backed up to cloud';
    }

    final messages = <String>[];

    if (summary['uploading'] > 0) {
      messages.add('${summary['uploading']} uploading');
    }

    if (summary['pending'] > 0) {
      messages.add('${summary['pending']} pending upload');
    }

    if (summary['uploaded'] > 0) {
      messages.add('${summary['uploaded']} backed up');
    }

    return messages.join(', ');
  }
}
