import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart';
import '../services/auth_service.dart';
import '../services/logging_service.dart';

/// Service for secure, user-isolated file operations
class SecureFileService {
  /// Get user-specific directory for audio files
  /// Creates directory structure: /app_documents/users/{userId}/
  static Future<Directory> getUserAudioDirectory(String userId) async {
    if (kIsWeb) {
      throw Exception('File operations not supported on web platform');
    }

    // Validate userId to prevent path injection
    if (userId.isEmpty || userId.contains('/') || userId.contains('\\')) {
      throw Exception('Invalid user ID for file operations');
    }

    // Get base app documents directory
    final baseDirectory = await getApplicationDocumentsDirectory();

    // Create user-specific subdirectory
    final userDirectory = Directory('${baseDirectory.path}/users/$userId');

    // Ensure directory exists
    if (!await userDirectory.exists()) {
      await userDirectory.create(recursive: true);
      LoggingService.firebase('Created user directory: ${userDirectory.path}');
    }

    return userDirectory;
  }

  /// Get secure path for new recording file
  /// Returns: /app_documents/users/{userId}/recording_{timestamp}.m4a
  static Future<String> getSecureRecordingPath(String userId) async {
    final userDir = await getUserAudioDirectory(userId);
    final fileName = 'recording_${DateTime.now().millisecondsSinceEpoch}.m4a';
    return '${userDir.path}/$fileName';
  }

  /// Get secure path for cached download file
  /// Returns: /app_documents/users/{userId}/cache_{recordingId}.m4a
  static Future<String> getSecureCachePath(
    String userId,
    String recordingId,
  ) async {
    final userDir = await getUserAudioDirectory(userId);
    return '${userDir.path}/cache_$recordingId.m4a';
  }

  /// Verify that current user owns the specified file
  /// Checks that file path contains current user's directory
  static Future<bool> verifyFileOwnership(String filePath) async {
    try {
      final currentUser = AuthService.currentUser;
      if (currentUser == null) {
        LoggingService.error(
          'Cannot verify file ownership: no authenticated user',
          'SecureFile',
        );
        return false;
      }

      final userId = currentUser.uid;
      final userDir = await getUserAudioDirectory(userId);

      // Check if file path is within user's directory
      final isOwned = filePath.startsWith(userDir.path);

      if (!isOwned) {
        LoggingService.error(
          'File access denied: user $userId does not own file at $filePath',
          'SecureFile',
        );
        LoggingService.error(
          'Expected path to start with: ${userDir.path}',
          'SecureFile',
        );
      }

      return isOwned;
    } catch (e) {
      LoggingService.error(
        'File ownership verification failed: $e',
        'SecureFile',
      );
      return false;
    }
  }

  /// Secure file access wrapper - only allows access to user's own files
  static Future<File?> getSecureFile(String filePath) async {
    try {
      if (kIsWeb) return null;

      // Verify ownership first
      final isOwned = await verifyFileOwnership(filePath);
      if (!isOwned) {
        LoggingService.error(
          'Secure file access denied for: $filePath',
          'SecureFile',
        );
        return null;
      }

      final file = File(filePath);
      if (await file.exists()) {
        LoggingService.firebase('Secure file access granted: $filePath');
        return file;
      } else {
        LoggingService.firebase('Secure file does not exist: $filePath');
        return null;
      }
    } catch (e) {
      LoggingService.error('Secure file access error: $e', 'SecureFile');
      return null;
    }
  }

  /// Clean up user's old cached files (older than specified days)
  /// Only cleans current user's files
  static Future<void> cleanupUserCacheFiles(
    String userId,
    int olderThanDays,
  ) async {
    try {
      if (kIsWeb) return;

      LoggingService.firebase('Starting cache cleanup for user: $userId');

      final userDir = await getUserAudioDirectory(userId);
      if (!await userDir.exists()) return;

      final cacheFiles = userDir.listSync().where(
        (file) => file.path.contains('cache_') && file.path.endsWith('.m4a'),
      );

      final cutoffDate = DateTime.now().subtract(Duration(days: olderThanDays));
      int cleanedCount = 0;

      for (final file in cacheFiles) {
        final stat = await File(file.path).stat();
        if (stat.modified.isBefore(cutoffDate)) {
          await File(file.path).delete();
          cleanedCount++;
          LoggingService.firebase('Cleaned up cache file: ${file.path}');
        }
      }

      LoggingService.firebase(
        'Cache cleanup completed for user $userId: $cleanedCount files removed',
      );
    } catch (e) {
      LoggingService.error(
        'Failed to cleanup cache files for user $userId: $e',
        'SecureFile',
      );
    }
  }

  /// Get all audio files owned by current user
  /// Returns list of files that belong to the authenticated user
  static Future<List<File>> getUserAudioFiles() async {
    try {
      final currentUser = AuthService.currentUser;
      if (currentUser == null) {
        LoggingService.error(
          'Cannot get user files: no authenticated user',
          'SecureFile',
        );
        return [];
      }

      final userDir = await getUserAudioDirectory(currentUser.uid);
      if (!await userDir.exists()) return [];

      final audioFiles = userDir
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.m4a'))
          .toList();

      LoggingService.firebase(
        'Found ${audioFiles.length} audio files for user: ${currentUser.uid}',
      );

      return audioFiles;
    } catch (e) {
      LoggingService.error('Failed to get user audio files: $e', 'SecureFile');
      return [];
    }
  }

  /// Secure file deletion - only allows deleting user's own files
  static Future<bool> secureDeleteFile(String filePath) async {
    try {
      if (kIsWeb) return false;

      // Verify ownership first
      final isOwned = await verifyFileOwnership(filePath);
      if (!isOwned) {
        LoggingService.error(
          'Secure file deletion denied for: $filePath',
          'SecureFile',
        );
        return false;
      }

      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
        LoggingService.firebase('Secure file deletion successful: $filePath');
        return true;
      } else {
        LoggingService.firebase('File does not exist for deletion: $filePath');
        return true; // Consider non-existent file as "successfully deleted"
      }
    } catch (e) {
      LoggingService.error('Secure file deletion error: $e', 'SecureFile');
      return false;
    }
  }

  /// Delete all files for a specific user
  static Future<void> deleteAllUserFiles(String userId) async {
    try {
      if (kIsWeb) return;

      LoggingService.firebase('Deleting all files for user: $userId');

      final userDir = await getUserAudioDirectory(userId);
      if (!await userDir.exists()) {
        LoggingService.firebase('User directory does not exist: $userId');
        return;
      }

      // Delete all files in the user directory
      final files = userDir.listSync();
      int deletedCount = 0;

      for (final file in files) {
        try {
          if (file is File) {
            await file.delete();
            deletedCount++;
            LoggingService.firebase('Deleted file: ${file.path}');
          }
        } catch (e) {
          LoggingService.error('Failed to delete file ${file.path}: $e', 'SecureFile');
        }
      }

      // Try to delete the user directory itself
      try {
        await userDir.delete();
        LoggingService.firebase('Deleted user directory: ${userDir.path}');
      } catch (e) {
        LoggingService.error('Failed to delete user directory: $e', 'SecureFile');
      }

      LoggingService.firebase(
        'Deleted $deletedCount files for user: $userId',
      );
    } catch (e) {
      LoggingService.error('Failed to delete all user files: $e', 'SecureFile');
    }
  }
}
