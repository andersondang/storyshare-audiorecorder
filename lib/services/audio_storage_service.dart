import 'dart:io';
import 'dart:async';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../services/logging_service.dart';
import '../services/secure_file_service.dart';

/// Service for handling audio file uploads and downloads with Firebase Storage
class AudioStorageService {
  static final FirebaseStorage _storage = FirebaseStorage.instance;

  /// Upload audio file to Firebase Storage
  /// Returns the download URL
  static Future<String> uploadAudioFile(
    File audioFile,
    String userId,
    String recordingId,
  ) async {
    try {
      LoggingService.firebase('Starting upload for recording: $recordingId');

      // CRITICAL: Verify Firebase is initialized
      try {
        await Firebase.initializeApp(); // Ensure Firebase is initialized
        LoggingService.firebase('Firebase initialization confirmed');
      } catch (initError) {
        LoggingService.firebase('Firebase already initialized (expected)');
      }

      // CRITICAL: Check Firebase Auth state
      final auth = FirebaseAuth.instance;
      final currentUser = auth.currentUser;

      LoggingService.firebase('=== FIREBASE AUTH DEBUG START ===');
      LoggingService.firebase('Current User: ${currentUser?.uid}');
      LoggingService.firebase('Expected User: $userId');
      LoggingService.firebase('User Email: ${currentUser?.email}');
      LoggingService.firebase('User Anonymous: ${currentUser?.isAnonymous}');
      LoggingService.firebase(
        'Auth State: ${auth.authStateChanges().toString()}',
      );

      if (currentUser == null) {
        LoggingService.error(
          'CRITICAL ERROR: Firebase Auth user is NULL at upload time',
          'AudioStorage',
        );
        LoggingService.error(
          'This means the user is not signed in to Firebase Auth',
          'AudioStorage',
        );
        LoggingService.error(
          'Solution: Ensure user signs in with username/password before upload',
          'AudioStorage',
        );
        throw Exception('Firebase Auth user is NULL - user must be signed in');
      }

      if (currentUser.uid != userId) {
        LoggingService.error(
          'CRITICAL ERROR: User ID mismatch',
          'AudioStorage',
        );
        LoggingService.error(
          'Firebase Auth UID: ${currentUser.uid}',
          'AudioStorage',
        );
        LoggingService.error('Expected UID: $userId', 'AudioStorage');
        throw Exception('User ID mismatch - auth session corrupted');
      }

      // Force refresh auth token
      String? authToken;
      try {
        authToken = await currentUser.getIdToken(true);
        if (authToken != null) {
          LoggingService.firebase('Auth token refreshed successfully');
          LoggingService.firebase('Token length: ${authToken.length}');
          LoggingService.firebase(
            'Token preview: ${authToken.substring(0, 20)}...',
          );
        } else {
          LoggingService.error(
            'CRITICAL ERROR: Auth token is NULL after refresh',
            'AudioStorage',
          );
          throw Exception('Auth token refresh returned NULL');
        }
      } catch (tokenError) {
        LoggingService.error(
          'CRITICAL ERROR: Failed to refresh auth token',
          'AudioStorage',
        );
        LoggingService.error('Token error: $tokenError', 'AudioStorage');
        throw Exception('Auth token refresh failed: $tokenError');
      }

      LoggingService.firebase('=== FIREBASE AUTH DEBUG END ===');

      // Check if file exists
      if (!await audioFile.exists()) {
        throw Exception('Audio file does not exist: ${audioFile.path}');
      }

      // Get file size for validation
      final fileSize = await audioFile.length();
      LoggingService.firebase(
        'Upload file size: ${fileSize / (1024 * 1024)} MB',
      );

      // Check file size limit (50MB max for Firebase Storage uploads)
      const maxFileSizeBytes = 50 * 1024 * 1024; // 50MB
      if (fileSize > maxFileSizeBytes) {
        throw Exception(
          'Audio file too large: ${fileSize / (1024 * 1024)} MB. Maximum allowed: 50MB',
        );
      }

      final storagePath = 'audio_clips/$userId/$recordingId.m4a';
      LoggingService.firebase('=== STORAGE UPLOAD DEBUG START ===');
      LoggingService.firebase('Storage path: $storagePath');
      LoggingService.firebase('File size: ${await audioFile.length()} bytes');
      LoggingService.firebase('File exists: ${await audioFile.exists()}');

      final storageRef = _storage.ref().child(storagePath);
      LoggingService.firebase('Storage reference created');

      // Set metadata for the file
      final metadata = SettableMetadata(
        contentType: 'audio/m4a',
        customMetadata: {
          'userId': userId,
          'recordingId': recordingId,
          'uploadedAt': DateTime.now().toIso8601String(),
        },
      );
      LoggingService.firebase(
        'Metadata: contentType=audio/m4a, userId=$userId',
      );

      // Upload the file with progress tracking
      LoggingService.firebase('Starting putFile operation...');
      final uploadTask = storageRef.putFile(audioFile, metadata);
      LoggingService.firebase('Upload task created');
      LoggingService.firebase('=== STORAGE UPLOAD DEBUG END ===');

      // Monitor upload progress
      uploadTask.snapshotEvents.listen((taskSnapshot) {
        final progress =
            taskSnapshot.bytesTransferred / taskSnapshot.totalBytes;
        LoggingService.firebase(
          'Upload progress for $recordingId: ${(progress * 100).toStringAsFixed(1)}%',
        );
      });

      // Wait for upload to complete
      final snapshot = await uploadTask;

      // Get download URL
      final downloadUrl = await snapshot.ref.getDownloadURL();

      LoggingService.firebase('Successfully uploaded audio file: $recordingId');
      LoggingService.firebase('Download URL: $downloadUrl');

      return downloadUrl;
    } catch (e, stackTrace) {
      LoggingService.error('Failed to upload audio file: $e', 'AudioStorage');
      LoggingService.error('Stack trace: $stackTrace', 'AudioStorage');

      // Detailed error analysis for authorization issues
      if (e.toString().contains('firebase_storage/unauthorized')) {
        LoggingService.error(
          '=== AUTHORIZATION ERROR ANALYSIS ===',
          'AudioStorage',
        );
        LoggingService.error(
          'Error: Firebase Storage authorization failed',
          'AudioStorage',
        );
        LoggingService.error('Possible causes:', 'AudioStorage');
        LoggingService.error(
          '1. Firebase Auth user is NULL (not signed in)',
          'AudioStorage',
        );
        LoggingService.error(
          '2. Firebase Auth token expired or invalid',
          'AudioStorage',
        );
        LoggingService.error(
          '3. Storage rules require auth.uid but it\'s missing',
          'AudioStorage',
        );
        LoggingService.error(
          '4. User ID mismatch between auth and storage path',
          'AudioStorage',
        );
        LoggingService.error('=== END ANALYSIS ===', 'AudioStorage');
      }

      rethrow;
    }
  }

  /// Get download URL from Firebase Storage reference
  static Future<String> getDownloadUrl(
    String userId,
    String recordingId,
  ) async {
    try {
      final storageRef = _storage.ref().child(
        'audio_clips/$userId/$recordingId.m4a',
      );
      final downloadUrl = await storageRef.getDownloadURL();

      LoggingService.firebase(
        'Retrieved download URL for recording: $recordingId',
      );
      return downloadUrl;
    } catch (e) {
      LoggingService.error('Failed to get download URL: $e', 'AudioStorage');
      rethrow;
    }
  }

  /// Delete audio file from Firebase Storage
  static Future<void> deleteAudioFile(String userId, String recordingId) async {
    try {
      final storageRef = _storage.ref().child(
        'audio_clips/$userId/$recordingId.m4a',
      );
      await storageRef.delete();

      LoggingService.firebase('Successfully deleted audio file: $recordingId');
    } catch (e) {
      // Log error but don't throw - file might already be deleted
      LoggingService.error('Failed to delete audio file: $e', 'AudioStorage');
    }
  }

  /// Download audio file for offline playback
  /// Returns the local file path
  static Future<File> downloadAudioFile(
    String downloadUrl,
    String recordingId,
    String userId,
  ) async {
    try {
      if (kIsWeb) {
        throw Exception('File download not supported on web platform');
      }

      LoggingService.firebase(
        'Starting secure download for recording: $recordingId (user: $userId)',
      );

      // Get secure cache path for user
      final localFilePath = await SecureFileService.getSecureCachePath(
        userId,
        recordingId,
      );
      final localFile = File(localFilePath);

      // Check if file already exists locally
      if (await localFile.exists()) {
        LoggingService.firebase('File already cached locally: $recordingId');
        return localFile;
      }

      // Create HTTP client for download
      final httpClient = HttpClient();
      final request = await httpClient.getUrl(Uri.parse(downloadUrl));
      final response = await request.close();

      if (response.statusCode != 200) {
        throw Exception('Download failed with status: ${response.statusCode}');
      }

      // Write file to local storage
      final bytes = await consolidateHttpClientResponseBytes(response);
      await localFile.writeAsBytes(bytes);

      httpClient.close();

      LoggingService.firebase(
        'Successfully downloaded audio file: $recordingId',
      );
      LoggingService.firebase('Local path: $localFilePath');

      return localFile;
    } catch (e) {
      LoggingService.error('Failed to download audio file: $e', 'AudioStorage');
      rethrow;
    }
  }

  /// Get file size from Firebase Storage
  static Future<int> getFileSize(String userId, String recordingId) async {
    try {
      final storageRef = _storage.ref().child(
        'audio_clips/$userId/$recordingId.m4a',
      );
      final metadata = await storageRef.getMetadata();
      return metadata.size ?? 0;
    } catch (e) {
      LoggingService.error('Failed to get file size: $e', 'AudioStorage');
      return 0;
    }
  }

  /// Check if file exists in Firebase Storage
  static Future<bool> fileExists(String userId, String recordingId) async {
    try {
      final storageRef = _storage.ref().child(
        'audio_clips/$userId/$recordingId.m4a',
      );
      await storageRef.getMetadata();
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Clean up old cached files for current user (older than 7 days)
  /// Now uses secure file service to only clean user's own files
  static Future<void> cleanupOldCacheFiles(String userId) async {
    try {
      if (kIsWeb) return; // Not applicable for web

      LoggingService.firebase(
        'Starting secure cache cleanup for user: $userId',
      );
      await SecureFileService.cleanupUserCacheFiles(userId, 7);
      LoggingService.firebase('Cache cleanup completed for user: $userId');
    } catch (e) {
      LoggingService.error(
        'Failed to cleanup cache files for user $userId: $e',
        'AudioStorage',
      );
    }
  }

  /// Delete all local cached files for a user
  static Future<void> deleteAllUserCacheFiles(String userId) async {
    try {
      if (kIsWeb) return; // Not applicable for web

      LoggingService.firebase(
        'Deleting all cached files for user: $userId',
      );
      await SecureFileService.deleteAllUserFiles(userId);
      LoggingService.firebase('All cached files deleted for user: $userId');
    } catch (e) {
      LoggingService.error(
        'Failed to delete all cached files for user $userId: $e',
        'AudioStorage',
      );
    }
  }

  /// Get total storage usage for user
  static Future<int> getUserStorageUsage(String userId) async {
    try {
      final storageRef = _storage.ref().child('audio_clips/$userId');
      final result = await storageRef.listAll();

      int totalSize = 0;
      for (final item in result.items) {
        final metadata = await item.getMetadata();
        totalSize += metadata.size ?? 0;
      }

      LoggingService.firebase(
        'User $userId storage usage: ${totalSize / (1024 * 1024)} MB',
      );
      return totalSize;
    } catch (e) {
      LoggingService.error('Failed to get storage usage: $e', 'AudioStorage');
      return 0;
    }
  }

  /// Delete all audio files for a user from Firebase Storage
  static Future<void> deleteAllUserFiles(String userId) async {
    try {
      final storageRef = _storage.ref().child('audio_clips/$userId');
      final result = await storageRef.listAll();

      // Delete all files in the user's folder
      for (final item in result.items) {
        try {
          await item.delete();
          LoggingService.firebase('Deleted storage file: ${item.name}');
        } catch (e) {
          LoggingService.error('Failed to delete file ${item.name}: $e', 'AudioStorage');
        }
      }

      LoggingService.firebase(
        'Deleted ${result.items.length} storage files for user: $userId',
      );
    } catch (e) {
      LoggingService.error('Failed to delete all user files: $e', 'AudioStorage');
      // Don't rethrow - continue with account deletion even if storage cleanup fails
    }
  }
}

/// Helper function to consolidate HTTP response bytes
Future<List<int>> consolidateHttpClientResponseBytes(
  HttpClientResponse response,
) {
  final completer = Completer<List<int>>();
  final contents = <int>[];

  response.listen(
    (List<int> data) {
      contents.addAll(data);
    },
    onDone: () => completer.complete(contents),
    onError: completer.completeError,
  );

  return completer.future;
}
