import 'package:intl/intl.dart';

/// Enhanced recording model with cloud storage support
class CloudRecording {
  final String id;
  final String customName;
  final String localFilePath;
  final String? cloudDownloadUrl;
  final DateTime dateTime;
  final Duration duration;
  final String userId;
  final bool isUploaded;
  final bool isAvailableLocally;
  final int? fileSizeBytes;
  final bool isUploading;

  CloudRecording({
    required this.id,
    required this.customName,
    required this.localFilePath,
    this.cloudDownloadUrl,
    required this.dateTime,
    required this.duration,
    required this.userId,
    this.isUploaded = false,
    this.isAvailableLocally = true,
    this.fileSizeBytes,
    this.isUploading = false,
  });

  /// Create a copy with updated fields
  CloudRecording copyWith({
    String? id,
    String? customName,
    String? localFilePath,
    String? cloudDownloadUrl,
    DateTime? dateTime,
    Duration? duration,
    String? userId,
    bool? isUploaded,
    bool? isAvailableLocally,
    int? fileSizeBytes,
    bool? isUploading,
  }) {
    return CloudRecording(
      id: id ?? this.id,
      customName: customName ?? this.customName,
      localFilePath: localFilePath ?? this.localFilePath,
      cloudDownloadUrl: cloudDownloadUrl ?? this.cloudDownloadUrl,
      dateTime: dateTime ?? this.dateTime,
      duration: duration ?? this.duration,
      userId: userId ?? this.userId,
      isUploaded: isUploaded ?? this.isUploaded,
      isAvailableLocally: isAvailableLocally ?? this.isAvailableLocally,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      isUploading: isUploading ?? this.isUploading,
    );
  }

  /// Convert to Firestore document
  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'customName': customName,
      'downloadUrl': cloudDownloadUrl,
      'dateTime': dateTime.toIso8601String(),
      'duration': duration.inMilliseconds,
      'userId': userId,
      'fileSizeBytes': fileSizeBytes,
      'createdAt': DateTime.now().toIso8601String(),
    };
  }

  /// Convert to local JSON for SharedPreferences
  Map<String, dynamic> toLocalJson() {
    return {
      'id': id,
      'customName': customName,
      'localFilePath': localFilePath,
      'cloudDownloadUrl': cloudDownloadUrl,
      'dateTime': dateTime.toIso8601String(),
      'duration': duration.inMilliseconds,
      'userId': userId,
      'isUploaded': isUploaded,
      'isAvailableLocally': isAvailableLocally,
      'fileSizeBytes': fileSizeBytes,
      'isUploading': isUploading,
    };
  }

  /// Create from Firestore document
  factory CloudRecording.fromFirestore(
    Map<String, dynamic> data,
    String documentId,
  ) {
    return CloudRecording(
      id: documentId,
      customName: data['customName'] ?? '',
      localFilePath: '', // Will be set when downloaded locally
      cloudDownloadUrl: data['downloadUrl'],
      dateTime: DateTime.parse(data['dateTime']),
      duration: Duration(milliseconds: data['duration'] ?? 0),
      userId: data['userId'] ?? '',
      isUploaded: true, // If it's in Firestore, it's uploaded
      isAvailableLocally: false, // Will be updated based on local cache
      fileSizeBytes: data['fileSizeBytes'],
    );
  }

  /// Create from local JSON
  factory CloudRecording.fromLocalJson(Map<String, dynamic> json) {
    return CloudRecording(
      id: json['id'],
      customName: json['customName'],
      localFilePath: json['localFilePath'] ?? '',
      cloudDownloadUrl: json['cloudDownloadUrl'],
      dateTime: DateTime.parse(json['dateTime']),
      duration: Duration(milliseconds: json['duration']),
      userId: json['userId'] ?? '',
      isUploaded: json['isUploaded'] ?? false,
      isAvailableLocally: json['isAvailableLocally'] ?? false,
      fileSizeBytes: json['fileSizeBytes'],
      isUploading: json['isUploading'] ?? false,
    );
  }

  /// Formatted date and time for display
  String get formattedDateTime {
    return DateFormat('MMM dd, yyyy - h:mm a').format(dateTime);
  }

  /// Formatted duration for display
  String get formattedDuration {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  /// Formatted file size for display
  String get formattedFileSize {
    if (fileSizeBytes == null) return '';

    final kb = fileSizeBytes! / 1024;
    if (kb < 1024) {
      return '${kb.toStringAsFixed(1)} KB';
    }

    final mb = kb / 1024;
    return '${mb.toStringAsFixed(1)} MB';
  }

  /// Check if recording exceeds 5-minute limit
  bool get exceedsDurationLimit {
    return duration.inMinutes >= 5;
  }

  /// Get cloud storage path
  String get cloudStoragePath {
    return 'audio_clips/$userId/$id.m4a';
  }

  /// Get sync status description
  String get syncStatusDescription {
    if (isUploading) return 'Uploading...';
    if (isUploaded && isAvailableLocally) return 'Synced';
    if (isUploaded) return 'In Cloud';
    if (isAvailableLocally) return 'Local Only';
    return 'Unknown';
  }

  /// Check if recording can be uploaded to cloud
  bool get canUploadToCloud {
    return !isUploaded && !isUploading && isAvailableLocally;
  }

  /// Check if recording is pending cloud upload
  bool get isPendingUpload {
    return !isUploaded && !isUploading && isAvailableLocally;
  }

  /// Get upload status icon
  String get uploadStatusIcon {
    if (isUploading) return '⏳';
    if (isUploaded) return '☁️';
    if (isPendingUpload) return '📱';
    return '❓';
  }

  /// Get detailed upload status description
  String get detailedUploadStatus {
    if (isUploading) return 'Uploading to cloud...';
    if (isUploaded) return 'Backed up to cloud';
    if (isPendingUpload) return 'Tap cloud icon to backup';
    return 'Status unknown';
  }
}
