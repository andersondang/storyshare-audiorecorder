import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/user_audio_stats_service.dart';
import '../../services/audio_stats_testing_service.dart';
import '../../services/logging_service.dart';
import '../widgets/user_audio_stats_widget.dart';

/// Example screen demonstrating audio statistics functionality
/// This can be integrated into your main app or used for testing
class AudioStatsExampleScreen extends StatefulWidget {
  const AudioStatsExampleScreen({super.key});

  @override
  State<AudioStatsExampleScreen> createState() =>
      _AudioStatsExampleScreenState();
}

class _AudioStatsExampleScreenState extends State<AudioStatsExampleScreen> {
  String? _userId;
  bool _isLoading = false;
  String _statusMessage = '';

  @override
  void initState() {
    super.initState();
    _initializeUser();
  }

  Future<void> _initializeUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      setState(() {
        _userId = user.uid;
      });
      await _loadStats();
    } else {
      setState(() {
        _statusMessage = 'Please sign in to view audio statistics';
      });
    }
  }

  Future<void> _loadStats() async {
    if (_userId == null) return;

    setState(() {
      _isLoading = true;
      _statusMessage = 'Loading statistics...';
    });

    try {
      final stats = await UserAudioStatsService.getUserAudioStats(_userId!);
      setState(() {
        _isLoading = false;
        _statusMessage = stats != null
            ? 'Statistics loaded successfully'
            : 'No statistics found - upload your first recording!';
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _statusMessage = 'Error loading statistics: $e';
      });
      LoggingService.error(
        'Failed to load stats: $e',
        'AudioStatsExampleScreen',
      );
    }
  }

  Future<void> _runSystemTest() async {
    if (_userId == null) return;

    setState(() {
      _isLoading = true;
      _statusMessage = 'Running comprehensive system test...';
    });

    try {
      final testResult = await AudioStatsTestingService.runFullSystemTest(
        _userId!,
      );
      setState(() {
        _isLoading = false;
        _statusMessage = testResult
            ? '✅ System test PASSED - All functionality working correctly!'
            : '❌ System test FAILED - Check logs for details';
      });

      // Clean up test data
      await AudioStatsTestingService.cleanupTestData(_userId!);

      // Reload actual stats
      await _loadStats();
    } catch (e) {
      setState(() {
        _isLoading = false;
        _statusMessage = 'Test failed with error: $e';
      });
    }
  }

  Future<void> _generateReport() async {
    if (_userId == null) return;

    setState(() {
      _isLoading = true;
      _statusMessage = 'Generating detailed report...';
    });

    try {
      final report = await AudioStatsTestingService.generateUserStatsReport(
        _userId!,
      );
      setState(() {
        _isLoading = false;
        _statusMessage = 'Report generated successfully!';
      });

      // Show report in a dialog
      _showReportDialog(report);
    } catch (e) {
      setState(() {
        _isLoading = false;
        _statusMessage = 'Failed to generate report: $e';
      });
    }
  }

  Future<void> _recalculateStats() async {
    if (_userId == null) return;

    setState(() {
      _isLoading = true;
      _statusMessage = 'Recalculating statistics from recordings...';
    });

    try {
      await UserAudioStatsService.recalculateUserAudioStats(_userId!);
      setState(() {
        _isLoading = false;
        _statusMessage = '✅ Statistics recalculated successfully!';
      });

      // Reload updated stats
      await _loadStats();
    } catch (e) {
      setState(() {
        _isLoading = false;
        _statusMessage = 'Failed to recalculate: $e';
      });
    }
  }

  void _showReportDialog(String report) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Audio Statistics Report'),
          content: SingleChildScrollView(
            child: SelectableText(
              report,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Audio Statistics Demo'),
        backgroundColor: Colors.blue[600],
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Text(
              'Audio Tracking System Demo',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: Colors.blue[800],
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'This screen demonstrates the audio statistics tracking system.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: Colors.grey[600]),
            ),
            const SizedBox(height: 24),

            // Status Message
            if (_statusMessage.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _statusMessage.startsWith('✅')
                      ? Colors.green[50]
                      : _statusMessage.startsWith('❌')
                      ? Colors.red[50]
                      : Colors.blue[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _statusMessage.startsWith('✅')
                        ? Colors.green[200]!
                        : _statusMessage.startsWith('❌')
                        ? Colors.red[200]!
                        : Colors.blue[200]!,
                  ),
                ),
                child: Row(
                  children: [
                    if (_isLoading) ...[
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        _statusMessage,
                        style: TextStyle(
                          color: _statusMessage.startsWith('✅')
                              ? Colors.green[800]
                              : _statusMessage.startsWith('❌')
                              ? Colors.red[800]
                              : Colors.blue[800],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Statistics Widgets Demo
            Text(
              'Statistics Display Components',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),

            if (_userId != null) ...[
              // Compact Widget Demo
              Text(
                'Compact View:',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              UserAudioStatsWidget(userId: _userId!, compact: true),
              const SizedBox(height: 16),

              // Full Widget Demo
              Text(
                'Full View:',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              UserAudioStatsWidget(userId: _userId!, compact: false),
              const SizedBox(height: 16),

              // Stream Widget Demo
              Text(
                'Real-time Stream View:',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              UserAudioStatsStreamWidget(
                userId: _userId!,
                compact: true,
                backgroundColor: Colors.purple[50],
                textColor: Colors.purple[700],
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.orange[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange[200]!),
                ),
                child: const Text(
                  '⚠️ Please sign in to view your audio statistics',
                  style: TextStyle(color: Colors.orange),
                ),
              ),
            ],

            const SizedBox(height: 32),

            // Control Buttons
            Text(
              'Testing & Management Tools',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),

            if (_userId != null) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: _isLoading ? null : _loadStats,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reload Stats'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue[600],
                      foregroundColor: Colors.white,
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _isLoading ? null : _runSystemTest,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Run System Test'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[600],
                      foregroundColor: Colors.white,
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _isLoading ? null : _generateReport,
                    icon: const Icon(Icons.description),
                    label: const Text('Generate Report'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.purple[600],
                      foregroundColor: Colors.white,
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _isLoading ? null : _recalculateStats,
                    icon: const Icon(Icons.calculate),
                    label: const Text('Recalculate'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange[600],
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 32),

            // Information Section
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey[200]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ℹ️ How it Works',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '• Statistics are automatically updated when recordings are uploaded or deleted\n'
                    '• Data is stored securely in Firestore with proper access controls\n'
                    '• Real-time updates are available through stream subscriptions\n'
                    '• Built-in validation ensures data consistency\n'
                    '• Testing tools help verify system functionality',
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '🚀 Integration',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Add the UserAudioStatsWidget to your screens to display user statistics. '
                    'The system works automatically with your existing recording workflow.',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
