import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/storage_settings.dart';
import 'logging_service.dart';

/// Service for managing storage settings persistence
class StorageSettingsService {
  static const String _storageSettingsKey = 'storage_settings';
  static StorageSettings? _cachedSettings;

  /// Get current storage settings
  static Future<StorageSettings> getStorageSettings() async {
    if (_cachedSettings != null) {
      return _cachedSettings!;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final settingsJson = prefs.getString(_storageSettingsKey);

      if (settingsJson != null) {
        final settingsMap = jsonDecode(settingsJson) as Map<String, dynamic>;
        _cachedSettings = StorageSettings.fromMap(settingsMap);
        LoggingService.firebase('Loaded storage settings: $_cachedSettings');
      } else {
        _cachedSettings = StorageSettings.defaultSettings();
        LoggingService.firebase(
          'Using default storage settings: $_cachedSettings',
        );
      }
    } catch (e) {
      LoggingService.error(
        'Failed to load storage settings: $e',
        'StorageSettingsService',
      );
      _cachedSettings = StorageSettings.defaultSettings();
    }

    return _cachedSettings!;
  }

  /// Save storage settings
  static Future<void> saveStorageSettings(StorageSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final settingsJson = jsonEncode(settings.toMap());
      await prefs.setString(_storageSettingsKey, settingsJson);

      _cachedSettings = settings;
      LoggingService.firebase('Saved storage settings: $settings');
    } catch (e) {
      LoggingService.error(
        'Failed to save storage settings: $e',
        'StorageSettingsService',
      );
      rethrow;
    }
  }

  /// Update specific setting
  static Future<void> updateSetting({
    bool? uploadToFirebase,
    bool? uploadToICloud,
    String? iCloudContainerId,
  }) async {
    final currentSettings = await getStorageSettings();
    final updatedSettings = currentSettings.copyWith(
      uploadToFirebase: uploadToFirebase,
      uploadToICloud: uploadToICloud,
      iCloudContainerId: iCloudContainerId,
    );
    await saveStorageSettings(updatedSettings);
  }

  /// Reset to default settings
  static Future<void> resetToDefault() async {
    await saveStorageSettings(StorageSettings.defaultSettings());
  }

  /// Clear cached settings (force reload from storage)
  static void clearCache() {
    _cachedSettings = null;
  }

  /// Check if iCloud is available (iOS only)
  static Future<bool> isICloudAvailable() async {
    try {
      // On iOS, iCloud is available if user is signed in
      // This would need platform-specific implementation
      return true; // For now, assume available on iOS
    } catch (e) {
      LoggingService.error(
        'Failed to check iCloud availability: $e',
        'StorageSettingsService',
      );
      return false;
    }
  }

  /// Get storage status summary
  static Future<Map<String, dynamic>> getStorageStatus() async {
    final settings = await getStorageSettings();
    final iCloudAvailable = await isICloudAvailable();

    return {
      'settings': settings,
      'iCloudAvailable': iCloudAvailable,
      'activeDestinations': settings.activeUploadDestinations,
      'summary': settings.storageSummary,
    };
  }
}
