import 'package:flutter/material.dart';
import '../../models/user_audio_stats.dart';
import '../../services/user_audio_stats_service.dart';
import '../../services/logging_service.dart';

/// Widget that displays user audio statistics
class UserAudioStatsWidget extends StatelessWidget {
  final String userId;
  final bool compact;
  final Color? backgroundColor;
  final Color? textColor;

  const UserAudioStatsWidget({
    super.key,
    required this.userId,
    this.compact = false,
    this.backgroundColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<UserAudioStats?>(
      future: UserAudioStatsService.getUserAudioStats(userId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoadingWidget();
        }

        if (snapshot.hasError) {
          LoggingService.error(
            'Error loading user audio stats: ${snapshot.error}',
            'UserAudioStatsWidget',
          );
          return _buildErrorWidget();
        }

        final stats = snapshot.data;
        if (stats == null) {
          return _buildNoDataWidget();
        }

        return compact ? _buildCompactView(stats) : _buildFullView(stats);
      },
    );
  }

  Widget _buildLoadingWidget() {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: backgroundColor ?? Colors.grey[100],
        borderRadius: BorderRadius.circular(8.0),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: 8),
          Text('Loading stats...'),
        ],
      ),
    );
  }

  Widget _buildErrorWidget() {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: backgroundColor ?? Colors.red[50],
        borderRadius: BorderRadius.circular(8.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline,
            color: textColor ?? Colors.red[700],
            size: 16,
          ),
          const SizedBox(width: 8),
          Text(
            'Error loading stats',
            style: TextStyle(color: textColor ?? Colors.red[700]),
          ),
        ],
      ),
    );
  }

  Widget _buildNoDataWidget() {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: backgroundColor ?? Colors.grey[100],
        borderRadius: BorderRadius.circular(8.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.mic_none, color: textColor ?? Colors.grey[600], size: 16),
          const SizedBox(width: 8),
          Text(
            'No recordings yet',
            style: TextStyle(color: textColor ?? Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactView(UserAudioStats stats) {
    return Container(
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: backgroundColor ?? Colors.blue[50],
        borderRadius: BorderRadius.circular(8.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.audiotrack,
            color: textColor ?? Colors.blue[700],
            size: 16,
          ),
          const SizedBox(width: 8),
          Text(
            stats.formattedTotalTimeShort,
            style: TextStyle(
              color: textColor ?? Colors.blue[700],
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '• ${stats.totalRecordingsCount} recordings',
            style: TextStyle(
              color: textColor ?? Colors.blue[600],
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFullView(UserAudioStats stats) {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: backgroundColor ?? Colors.blue[50],
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: Colors.blue[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.bar_chart,
                color: textColor ?? Colors.blue[700],
                size: 24,
              ),
              const SizedBox(width: 8),
              Text(
                'Audio Statistics',
                style: TextStyle(
                  color: textColor ?? Colors.blue[700],
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildStatRow(
            icon: Icons.access_time,
            label: 'Total Audio Time',
            value: stats.formattedTotalTime,
            color: textColor,
          ),
          const SizedBox(height: 8),
          _buildStatRow(
            icon: Icons.audiotrack,
            label: 'Total Recordings',
            value: '${stats.totalRecordingsCount}',
            color: textColor,
          ),
          const SizedBox(height: 8),
          _buildStatRow(
            icon: Icons.timelapse,
            label: 'Average Length',
            value: stats.formattedAverageLength,
            color: textColor,
          ),
          if (stats.lastRecordingAt != null) ...[
            const SizedBox(height: 8),
            _buildStatRow(
              icon: Icons.calendar_today,
              label: 'Last Recording',
              value: stats.formattedLastRecording,
              color: textColor,
            ),
          ],
          if (stats.isActiveUser) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green[100],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle, color: Colors.green[700], size: 14),
                  const SizedBox(width: 4),
                  Text(
                    'Active User',
                    style: TextStyle(
                      color: Colors.green[700],
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatRow({
    required IconData icon,
    required String label,
    required String value,
    Color? color,
  }) {
    return Row(
      children: [
        Icon(icon, color: color ?? Colors.blue[600], size: 16),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: TextStyle(color: color ?? Colors.blue[600], fontSize: 14),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: color ?? Colors.blue[700],
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

/// Streamlined version using StreamBuilder for real-time updates
class UserAudioStatsStreamWidget extends StatelessWidget {
  final String userId;
  final bool compact;
  final Color? backgroundColor;
  final Color? textColor;

  const UserAudioStatsStreamWidget({
    super.key,
    required this.userId,
    this.compact = false,
    this.backgroundColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserAudioStats?>(
      stream: UserAudioStatsService.getUserAudioStatsStream(userId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoadingWidget();
        }

        if (snapshot.hasError) {
          LoggingService.error(
            'Error loading user audio stats stream: ${snapshot.error}',
            'UserAudioStatsStreamWidget',
          );
          return _buildErrorWidget();
        }

        final stats = snapshot.data;
        if (stats == null) {
          return _buildNoDataWidget();
        }

        return UserAudioStatsWidget(
          userId: userId,
          compact: compact,
          backgroundColor: backgroundColor,
          textColor: textColor,
        );
      },
    );
  }

  Widget _buildLoadingWidget() {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: backgroundColor ?? Colors.grey[100],
        borderRadius: BorderRadius.circular(8.0),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: 8),
          Text('Loading stats...'),
        ],
      ),
    );
  }

  Widget _buildErrorWidget() {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: backgroundColor ?? Colors.red[50],
        borderRadius: BorderRadius.circular(8.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline,
            color: textColor ?? Colors.red[700],
            size: 16,
          ),
          const SizedBox(width: 8),
          Text(
            'Error loading stats',
            style: TextStyle(color: textColor ?? Colors.red[700]),
          ),
        ],
      ),
    );
  }

  Widget _buildNoDataWidget() {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: backgroundColor ?? Colors.grey[100],
        borderRadius: BorderRadius.circular(8.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.mic_none, color: textColor ?? Colors.grey[600], size: 16),
          const SizedBox(width: 8),
          Text(
            'No recordings yet',
            style: TextStyle(color: textColor ?? Colors.grey[600]),
          ),
        ],
      ),
    );
  }
}
