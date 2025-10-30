import 'package:intl/intl.dart';

/// Model for tracking user audio statistics
class UserAudioStats {
  final String userId;
  final int totalMinutesUploaded;
  final int totalRecordingsCount;
  final DateTime lastUpdated;
  final DateTime firstRecordingAt;
  final DateTime? lastRecordingAt;

  UserAudioStats({
    required this.userId,
    required this.totalMinutesUploaded,
    required this.totalRecordingsCount,
    required this.lastUpdated,
    required this.firstRecordingAt,
    this.lastRecordingAt,
  });

  /// Create a copy with updated fields
  UserAudioStats copyWith({
    String? userId,
    int? totalMinutesUploaded,
    int? totalRecordingsCount,
    DateTime? lastUpdated,
    DateTime? firstRecordingAt,
    DateTime? lastRecordingAt,
  }) {
    return UserAudioStats(
      userId: userId ?? this.userId,
      totalMinutesUploaded: totalMinutesUploaded ?? this.totalMinutesUploaded,
      totalRecordingsCount: totalRecordingsCount ?? this.totalRecordingsCount,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      firstRecordingAt: firstRecordingAt ?? this.firstRecordingAt,
      lastRecordingAt: lastRecordingAt ?? this.lastRecordingAt,
    );
  }

  /// Convert to Firestore document
  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'totalMinutesUploaded': totalMinutesUploaded,
      'totalRecordingsCount': totalRecordingsCount,
      'lastUpdated': lastUpdated.toIso8601String(),
      'firstRecordingAt': firstRecordingAt.toIso8601String(),
      'lastRecordingAt': lastRecordingAt?.toIso8601String(),
    };
  }

  /// Create from Firestore document
  factory UserAudioStats.fromFirestore(Object? data) {
    if (data == null) {
      throw ArgumentError('Cannot create UserAudioStats from null data');
    }

    final map = data as Map<String, dynamic>;

    return UserAudioStats(
      userId: map['userId'] ?? '',
      totalMinutesUploaded: map['totalMinutesUploaded'] ?? 0,
      totalRecordingsCount: map['totalRecordingsCount'] ?? 0,
      lastUpdated: DateTime.parse(map['lastUpdated']),
      firstRecordingAt: DateTime.parse(map['firstRecordingAt']),
      lastRecordingAt: map['lastRecordingAt'] != null
          ? DateTime.parse(map['lastRecordingAt'])
          : null,
    );
  }

  /// Create initial stats for a new user
  factory UserAudioStats.initial(String userId) {
    final now = DateTime.now();
    return UserAudioStats(
      userId: userId,
      totalMinutesUploaded: 0,
      totalRecordingsCount: 0,
      lastUpdated: now,
      firstRecordingAt: now,
    );
  }

  /// Formatted total minutes for display (e.g., "1 hour 23 minutes")
  String get formattedTotalTime {
    if (totalMinutesUploaded == 0) return '0 minutes';

    final hours = totalMinutesUploaded ~/ 60;
    final minutes = totalMinutesUploaded % 60;

    if (hours == 0) {
      return '$minutes minute${minutes == 1 ? '' : 's'}';
    } else if (minutes == 0) {
      return '$hours hour${hours == 1 ? '' : 's'}';
    } else {
      return '$hours hour${hours == 1 ? '' : 's'} $minutes minute${minutes == 1 ? '' : 's'}';
    }
  }

  /// Formatted total time in hours and minutes (e.g., "1h 23m")
  String get formattedTotalTimeShort {
    if (totalMinutesUploaded == 0) return '0m';

    final hours = totalMinutesUploaded ~/ 60;
    final minutes = totalMinutesUploaded % 60;

    if (hours == 0) {
      return '${minutes}m';
    } else if (minutes == 0) {
      return '${hours}h';
    } else {
      return '${hours}h ${minutes}m';
    }
  }

  /// Average recording length in minutes
  double get averageRecordingMinutes {
    if (totalRecordingsCount == 0) return 0.0;
    return totalMinutesUploaded / totalRecordingsCount;
  }

  /// Formatted average recording length
  String get formattedAverageLength {
    final avgMinutes = averageRecordingMinutes;
    if (avgMinutes == 0) return '0 minutes';

    if (avgMinutes < 1) {
      final seconds = (avgMinutes * 60).round();
      return '$seconds second${seconds == 1 ? '' : 's'}';
    } else {
      return '${avgMinutes.toStringAsFixed(1)} minute${avgMinutes < 2 ? '' : 's'}';
    }
  }

  /// Formatted last recording date
  String get formattedLastRecording {
    if (lastRecordingAt == null) return 'Never';
    return DateFormat('MMM dd, yyyy').format(lastRecordingAt!);
  }

  /// Formatted first recording date
  String get formattedFirstRecordingDate {
    return DateFormat('MMM dd, yyyy').format(firstRecordingAt);
  }

  /// Formatted last recording date (alias)
  String get formattedLastRecordingDate {
    if (lastRecordingAt == null) return 'Never';
    return DateFormat('MMM dd, yyyy').format(lastRecordingAt!);
  }

  /// Days since last recording
  int get daysSinceLastRecording {
    if (lastRecordingAt == null) return 0;
    return DateTime.now().difference(lastRecordingAt!).inDays;
  }

  /// Check if user is active (recorded within last 7 days)
  bool get isActiveUser {
    return daysSinceLastRecording <= 7;
  }

  /// Recording frequency per day (approximate)
  double get recordingsPerDay {
    if (firstRecordingAt == lastRecordingAt || lastRecordingAt == null) {
      return 0;
    }

    final daysSinceFirst = lastRecordingAt!.difference(firstRecordingAt).inDays;
    if (daysSinceFirst <= 0) return totalRecordingsCount.toDouble();

    return totalRecordingsCount / daysSinceFirst;
  }
}
