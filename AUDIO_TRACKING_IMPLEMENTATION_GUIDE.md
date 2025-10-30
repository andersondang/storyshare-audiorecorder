# Audio Tracking System Implementation Guide

This guide explains how to use the comprehensive audio tracking system that tracks total minutes of audio each user has uploaded to Firestore.

## 🚀 Quick Start

The audio tracking system is automatically integrated into your existing recording workflow. No additional setup is required beyond the initial implementation.

### Automatic Integration

The system automatically tracks audio statistics when:
- ✅ A recording is uploaded (via `RecordingMetadataService.saveRecordingMetadata()`)
- ✅ A recording is deleted (via `RecordingMetadataService.deleteRecordingMetadata()`)
- ✅ A new user is created (via `UserService.createUserProfile()`)
- ✅ User account is deleted (via `UserService.deleteAllUserData()`)

## 📊 Core Components

### 1. UserAudioStats Model
Tracks comprehensive audio statistics for each user:

```dart
class UserAudioStats {
  final String userId;
  final int totalMinutesUploaded;      // Total audio time in minutes
  final int totalRecordingsCount;      // Total number of recordings
  final DateTime lastUpdated;          // When stats were last updated
  final DateTime firstRecordingAt;     // Date of first recording
  final DateTime? lastRecordingAt;     // Date of most recent recording
}
```

### 2. UserAudioStatsService
Main service for managing audio statistics:

```dart
// Get user's audio statistics
final stats = await UserAudioStatsService.getUserAudioStats(userId);

// Get current user's statistics
final currentUserStats = await UserAudioStatsService.getCurrentUserAudioStats();

// Recalculate stats from actual recordings (useful for data integrity)
final recalculatedStats = await UserAudioStatsService.recalculateUserAudioStats(userId);
```

### 3. UserAudioStatsWidget
Ready-to-use UI components for displaying statistics:

```dart
// Compact view
UserAudioStatsWidget(
  userId: userId,
  compact: true,
)

// Full detailed view
UserAudioStatsWidget(
  userId: userId,
  compact: false,
  backgroundColor: Colors.blue[50],
  textColor: Colors.blue[700],
)

// Real-time updates with StreamBuilder
UserAudioStatsStreamWidget(
  userId: userId,
  compact: true,
)
```

## 💡 Usage Examples

### Display User Stats in Profile Screen

```dart
class UserProfileScreen extends StatelessWidget {
  final String userId;

  const UserProfileScreen({Key? key, required this.userId}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: Column(
        children: [
          // Other profile widgets...
          
          // Audio statistics section
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: UserAudioStatsWidget(
              userId: userId,
              compact: false, // Show full details
            ),
          ),
          
          // More profile content...
        ],
      ),
    );
  }
}
```

### Show Compact Stats in Recording List

```dart
class RecordingListTile extends StatelessWidget {
  final String userId;

  const RecordingListTile({Key? key, required this.userId}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: const Text('My Recordings'),
      subtitle: UserAudioStatsWidget(
        userId: userId,
        compact: true, // Compact view for list items
      ),
      onTap: () => Navigator.push(/* navigate to recordings */),
    );
  }
}
```

### Manual Statistics Operations

```dart
// Get detailed statistics
final stats = await UserAudioStatsService.getUserAudioStats(userId);
if (stats != null) {
  print('Total time: ${stats.formattedTotalTime}');
  print('Average length: ${stats.formattedAverageLength}');
  print('Is active user: ${stats.isActiveUser}');
  print('Days since last recording: ${stats.daysSinceLastRecording}');
}

// Force recalculation (useful for data integrity checks)
await UserAudioStatsService.recalculateUserAudioStats(userId);

// Admin functions (require appropriate permissions)
final topUsers = await UserAudioStatsService.getTopUsersByMinutes(limit: 10);
final platformStats = await UserAudioStatsService.getPlatformStats();
```

## 🏗️ Data Structure

### Firestore Collections

```
/user_audio_stats/{userId}
├── userId: "user_123"
├── totalMinutesUploaded: 45
├── totalRecordingsCount: 12
├── lastUpdated: "2024-01-15T10:30:00Z"
├── firstRecordingAt: "2023-12-01T14:20:00Z"
└── lastRecordingAt: "2024-01-15T09:15:00Z"
```

### Security Rules
The system includes comprehensive Firestore security rules:

```javascript
// Users can only read/write their own audio statistics
match /user_audio_stats/{userId} {
  allow read, write, delete: if request.auth != null 
    && request.auth.uid == userId
    && validateAudioStats(request.resource.data);
}
```

## 🔧 Advanced Features

### Real-time Updates

Use `StreamBuilder` for real-time statistics updates:

```dart
StreamBuilder<UserAudioStats?>(
  stream: UserAudioStatsService.getUserAudioStatsStream(userId),
  builder: (context, snapshot) {
    final stats = snapshot.data;
    if (stats == null) return const Text('Loading...');
    
    return Text('Total: ${stats.formattedTotalTime}');
  },
)
```

### Admin Dashboard Components

```dart
// Top users by audio time
final topUsers = await UserAudioStatsService.getTopUsersByMinutes(limit: 10);

// Platform-wide statistics
final platformStats = await UserAudioStatsService.getPlatformStats();
print('Total users: ${platformStats['totalUsers']}');
print('Total minutes: ${platformStats['totalMinutesUploaded']}');
print('Active users: ${platformStats['activeUsers']}');
```

## 🧪 Testing & Validation

### Built-in Testing Tools

```dart
import '../services/audio_stats_testing_service.dart';

// Run comprehensive system test
final testPassed = await AudioStatsTestingService.runFullSystemTest(userId);
print('System test result: ${testPassed ? 'PASSED' : 'FAILED'}');

// Generate detailed user report
final report = await AudioStatsTestingService.generateUserStatsReport(userId);
print(report);

// Compare two users
final comparison = await AudioStatsTestingService.compareUserStats(user1Id, user2Id);
print(comparison);

// Validate stats against actual recordings
final recordings = await RecordingMetadataService.getUserRecordings(userId);
final isValid = await AudioStatsTestingService.validateUserAudioStats(userId, recordings);
```

### Example Test Output

```
=== AUDIO STATISTICS REPORT ===
User ID: user_123
Generated: 2024-01-15T10:30:00.000Z

📊 SUMMARY STATISTICS
Total Audio Time: 2 hours 15 minutes
Total Recordings: 18
Average Recording Length: 7.5 minutes

📅 TIMELINE
First Recording: 2023-12-01 14:20:00.000
Last Recording: Jan 15, 2024
Days Since Last Recording: 0

🎯 USER STATUS
Active User: Yes
Recording Frequency: 0.60 per day

📈 FORMATTED DISPLAYS
Short Format: 2h 15m
Full Format: 2 hours 15 minutes
===============================
```

## ⚡ Performance Considerations

### Efficient Queries
- Statistics are stored separately from user profiles for optimal performance
- Uses indexes on `totalMinutesUploaded` and `totalRecordingsCount` for admin queries
- Real-time updates use Firestore listeners for minimal bandwidth

### Data Integrity
- Automatic validation on every write operation
- Built-in recalculation function for data consistency checks
- Comprehensive error handling with detailed logging

### Scalability
- Designed to handle thousands of users and recordings
- Efficient aggregation reduces query load
- Optional cleanup functions for test data

## 🚨 Error Handling

The system includes comprehensive error handling:

```dart
try {
  final stats = await UserAudioStatsService.getUserAudioStats(userId);
  // Use stats...
} catch (e) {
  // Handle error gracefully
  print('Failed to load audio stats: $e');
  // Show fallback UI or retry mechanism
}
```

### Common Issues & Solutions

1. **Stats not updating**: Verify Firestore rules allow writes to `user_audio_stats` collection
2. **Inconsistent data**: Use `recalculateUserAudioStats()` to fix discrepancies
3. **Permission errors**: Ensure user is authenticated and owns the statistics document

## 📱 Mobile-Specific Considerations

### iOS/Android Integration
- Automatically handles platform-specific duration calculations
- Optimized for mobile bandwidth usage
- Compatible with offline-first recording workflows

### Web Compatibility  
- Full compatibility with Flutter web
- Responsive design for different screen sizes
- Progressive loading for large statistics datasets

## 🔄 Migration Guide

If upgrading from a system without audio tracking:

1. **Deploy the new code** (services, models, widgets)
2. **Update Firestore rules** with the new `user_audio_stats` collection rules
3. **Initialize existing users**: Run a migration script to create initial stats for existing users
4. **Validate data integrity**: Use testing tools to verify statistics accuracy

```dart
// Example migration for existing users
Future<void> migrateExistingUsers() async {
  // Get all users
  final users = await FirebaseFirestore.instance.collection('users').get();
  
  for (final userDoc in users.docs) {
    final userId = userDoc.id;
    
    // Initialize stats
    await UserAudioStatsService.initializeUserAudioStats(userId);
    
    // Recalculate from existing recordings
    await UserAudioStatsService.recalculateUserAudioStats(userId);
  }
}
```

## 📊 Analytics Integration

The audio statistics can be integrated with analytics platforms:

```dart
// Track user engagement metrics
final stats = await UserAudioStatsService.getUserAudioStats(userId);
if (stats != null) {
  // Send to analytics
  Analytics.track('user_audio_stats', {
    'total_minutes': stats.totalMinutesUploaded,
    'total_recordings': stats.totalRecordingsCount,
    'is_active': stats.isActiveUser,
    'days_since_last': stats.daysSinceLastRecording,
  });
}
```

---

## 🎯 Next Steps

1. **Implement the UI components** in your screens using the provided widgets
2. **Test thoroughly** using the built-in testing tools
3. **Monitor performance** and adjust query limits if needed
4. **Consider analytics integration** for user engagement insights
5. **Plan for future enhancements** like audio quality metrics or usage patterns

The system is now fully integrated and ready for production use! 🚀
