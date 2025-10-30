import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/user_audio_stats.dart';
import '../../services/logging_service.dart';

/// Widget that displays total minutes recorded for each user
class PerUserTotalMinutesWidget extends StatefulWidget {
  final bool showUserIds;
  final int maxUsers;
  final bool sortByMinutes;

  const PerUserTotalMinutesWidget({
    super.key,
    this.showUserIds = false,
    this.maxUsers = 50,
    this.sortByMinutes = true,
  });

  @override
  State<PerUserTotalMinutesWidget> createState() =>
      _PerUserTotalMinutesWidgetState();
}

class _PerUserTotalMinutesWidgetState extends State<PerUserTotalMinutesWidget> {
  List<UserTotalMinutes> _userMinutes = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadUserTotalMinutes();
  }

  Future<void> _loadUserTotalMinutes() async {
    try {
      setState(() {
        _loading = true;
        _error = null;
      });

      final userMinutes =
          await PerUserTotalMinutesService.getAllUserTotalMinutes(
            maxUsers: widget.maxUsers,
            sortByMinutes: widget.sortByMinutes,
          );

      setState(() {
        _userMinutes = userMinutes;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
      LoggingService.error(
        'Failed to load user total minutes: $e',
        'PerUserTotalMinutesWidget',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Loading user statistics...'),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error, color: Colors.red, size: 48),
            const SizedBox(height: 16),
            Text('Error: $_error'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadUserTotalMinutes,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_userMinutes.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.people_outline, size: 48, color: Colors.grey),
            SizedBox(height: 16),
            Text('No users found'),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Header
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.deepPurple.shade50,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              const Icon(Icons.people, color: Colors.deepPurple),
              const SizedBox(width: 8),
              Text(
                'Total Minutes per User (${_userMinutes.length} users)',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.deepPurple,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: _loadUserTotalMinutes,
                icon: const Icon(Icons.refresh),
                tooltip: 'Refresh',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // User list
        Expanded(
          child: ListView.builder(
            itemCount: _userMinutes.length,
            itemBuilder: (context, index) {
              final user = _userMinutes[index];
              return Card(
                margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: _getColorForRank(index),
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: widget.showUserIds
                      ? Text('User ${user.userId}')
                      : Text('User ${user.userId.substring(0, 8)}...'),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${user.totalRecordings} recordings'),
                      if (user.averageMinutes > 0)
                        Text(
                          'Avg: ${user.averageMinutes.toStringAsFixed(1)} min/recording',
                        ),
                      if (user.lastRecordingDate != null)
                        Text('Last: ${_formatDate(user.lastRecordingDate!)}'),
                    ],
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${user.totalMinutes}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.deepPurple,
                        ),
                      ),
                      const Text(
                        'minutes',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                  isThreeLine: true,
                ),
              );
            },
          ),
        ),

        // Summary footer
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildSummaryItem(
                'Total Users',
                _userMinutes.length.toString(),
                Icons.people,
              ),
              _buildSummaryItem(
                'Total Minutes',
                _userMinutes
                    .fold(0, (total, user) => total + user.totalMinutes)
                    .toString(),
                Icons.access_time,
              ),
              _buildSummaryItem(
                'Total Recordings',
                _userMinutes
                    .fold(0, (total, user) => total + user.totalRecordings)
                    .toString(),
                Icons.mic,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.deepPurple),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }

  Color _getColorForRank(int rank) {
    if (rank == 0) return Colors.amber; // Gold
    if (rank == 1) return Colors.grey; // Silver
    if (rank == 2) return Colors.brown; // Bronze
    return Colors.deepPurple;
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return 'Today';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }
}

/// Data class for user total minutes
class UserTotalMinutes {
  final String userId;
  final int totalMinutes;
  final int totalRecordings;
  final double averageMinutes;
  final DateTime? lastRecordingDate;
  final bool isActive;

  UserTotalMinutes({
    required this.userId,
    required this.totalMinutes,
    required this.totalRecordings,
    required this.averageMinutes,
    this.lastRecordingDate,
    this.isActive = false,
  });

  factory UserTotalMinutes.fromUserAudioStats(UserAudioStats stats) {
    return UserTotalMinutes(
      userId: stats.userId,
      totalMinutes: stats.totalMinutesUploaded,
      totalRecordings: stats.totalRecordingsCount,
      averageMinutes: stats.averageRecordingMinutes,
      lastRecordingDate: stats.lastRecordingAt,
      isActive: stats.isActiveUser,
    );
  }
}

/// Service for getting per-user total minutes
class PerUserTotalMinutesService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get total minutes for all users
  static Future<List<UserTotalMinutes>> getAllUserTotalMinutes({
    int maxUsers = 100,
    bool sortByMinutes = true,
  }) async {
    try {
      LoggingService.firebase(
        'Fetching total minutes for all users (limit: $maxUsers)',
      );

      Query query = _firestore.collection('user_audio_stats');

      if (sortByMinutes) {
        query = query.orderBy('totalMinutesUploaded', descending: true);
      } else {
        query = query.orderBy('totalRecordingsCount', descending: true);
      }

      if (maxUsers > 0) {
        query = query.limit(maxUsers);
      }

      final querySnapshot = await query.get();

      final userMinutes = querySnapshot.docs.map((doc) {
        final stats = UserAudioStats.fromFirestore(doc.data());
        return UserTotalMinutes.fromUserAudioStats(stats);
      }).toList();

      LoggingService.firebase(
        'Retrieved total minutes for ${userMinutes.length} users',
      );

      return userMinutes;
    } catch (e) {
      LoggingService.error(
        'Failed to get all user total minutes: $e',
        'PerUserTotalMinutesService',
      );
      rethrow;
    }
  }

  /// Get total minutes for specific users
  static Future<List<UserTotalMinutes>> getUserTotalMinutes(
    List<String> userIds,
  ) async {
    try {
      LoggingService.firebase(
        'Fetching total minutes for ${userIds.length} specific users',
      );

      final userMinutes = <UserTotalMinutes>[];

      // Firestore 'in' queries are limited to 10 items, so batch the requests
      for (int i = 0; i < userIds.length; i += 10) {
        final batch = userIds.skip(i).take(10).toList();
        final querySnapshot = await _firestore
            .collection('user_audio_stats')
            .where(FieldPath.documentId, whereIn: batch)
            .get();

        final batchResults = querySnapshot.docs.map((doc) {
          final stats = UserAudioStats.fromFirestore(doc.data());
          return UserTotalMinutes.fromUserAudioStats(stats);
        }).toList();

        userMinutes.addAll(batchResults);
      }

      // Sort by total minutes (highest first)
      userMinutes.sort((a, b) => b.totalMinutes.compareTo(a.totalMinutes));

      LoggingService.firebase(
        'Retrieved total minutes for ${userMinutes.length} specific users',
      );

      return userMinutes;
    } catch (e) {
      LoggingService.error(
        'Failed to get specific user total minutes: $e',
        'PerUserTotalMinutesService',
      );
      rethrow;
    }
  }

  /// Get users with minimum total minutes
  static Future<List<UserTotalMinutes>> getUsersWithMinimumMinutes(
    int minimumMinutes,
  ) async {
    try {
      LoggingService.firebase(
        'Fetching users with minimum $minimumMinutes minutes',
      );

      final querySnapshot = await _firestore
          .collection('user_audio_stats')
          .where('totalMinutesUploaded', isGreaterThanOrEqualTo: minimumMinutes)
          .orderBy('totalMinutesUploaded', descending: true)
          .get();

      final userMinutes = querySnapshot.docs.map((doc) {
        final stats = UserAudioStats.fromFirestore(doc.data());
        return UserTotalMinutes.fromUserAudioStats(stats);
      }).toList();

      LoggingService.firebase(
        'Retrieved ${userMinutes.length} users with minimum $minimumMinutes minutes',
      );

      return userMinutes;
    } catch (e) {
      LoggingService.error(
        'Failed to get users with minimum minutes: $e',
        'PerUserTotalMinutesService',
      );
      rethrow;
    }
  }
}
