import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:package_info_plus/package_info_plus.dart';
import 'dart:async';
import 'dart:io';

// Conditional imports for non-web platforms
import 'package:permission_handler/permission_handler.dart'
    if (dart.library.html) 'package:storyshare/stubs/permission_handler_stub.dart';

// Firebase imports
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'services/auth_service.dart';
import 'services/logging_service.dart';
import 'services/audio_storage_service.dart';
import 'services/recording_metadata_service.dart';
import 'services/secure_file_service.dart';
import 'services/manual_upload_service.dart';

import 'models/cloud_recording.dart';
import 'screens/auth/auth_options_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    LoggingService.firebase('Firebase initialized successfully');

    // Clear any cached authentication state from previous anonymous sessions
    final auth = FirebaseAuth.instance;
    final currentUser = auth.currentUser;
    if (currentUser != null && currentUser.isAnonymous) {
      await auth.signOut();
      LoggingService.auth('Cleared cached anonymous authentication');
    }
  } catch (e) {
    LoggingService.error('Error initializing Firebase: $e', 'Firebase');
    // Continue without Firebase for development
  }

  runApp(const StoryshareApp());
}

class StoryshareApp extends StatelessWidget {
  const StoryshareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Storyshare',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6B73FF),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(centerTitle: true, elevation: 2),
      ),
      home: const AuthWrapper(),
    );
  }
}

/// Wrapper widget that determines which screen to show based on auth state
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService.authStateChanges,
      builder: (context, snapshot) {
        // Show loading indicator while waiting for auth state
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // If there's an error, show the landing page
        if (snapshot.hasError) {
          return const LandingPage();
        }

        // If user is authenticated, show main app
        if (snapshot.hasData && snapshot.data != null) {
          return const VoiceRecorderPage();
        }

        // If user is not authenticated, show landing page
        return const LandingPage();
      },
    );
  }
}

class LandingPage extends StatefulWidget {
  const LandingPage({super.key});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  String _appVersion = '';

  @override
  void initState() {
    super.initState();
    _loadAppVersion();
  }

  Future<void> _loadAppVersion() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(() {
          _appVersion = 'v${packageInfo.version} (${packageInfo.buildNumber})';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _appVersion = 'v1.0.0+8'; // fallback version
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final isSmallScreen = screenHeight < 700;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Theme.of(context).colorScheme.primaryContainer,
              Theme.of(context).colorScheme.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      children: [
                        // Add top spacing
                        SizedBox(height: isSmallScreen ? 20 : 60),

                        // App Icon
                        Container(
                          width: isSmallScreen ? 120 : 150,
                          height: isSmallScreen ? 120 : 150,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(30),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.2),
                                blurRadius: 20,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(30),
                            child: Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFF667eea),
                                    Color(0xFF764ba2),
                                  ],
                                ),
                              ),
                              child: Image.asset(
                                'assets/icons/singer.png',
                                width: isSmallScreen ? 70 : 80,
                                height: isSmallScreen ? 70 : 80,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        ),

                        SizedBox(height: isSmallScreen ? 40 : 60),

                        // App Title
                        Text(
                          'StoryShare',
                          style: Theme.of(context).textTheme.headlineLarge
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).colorScheme.primary,
                                letterSpacing: -0.5,
                              ),
                          textAlign: TextAlign.center,
                        ),

                        SizedBox(height: isSmallScreen ? 16 : 24),

                        // Subtitle
                        Text(
                          'Record, Share, and Preserve\nYour Voice Stories',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurface.withValues(alpha: 0.8),
                                height: 1.3,
                              ),
                          textAlign: TextAlign.center,
                        ),

                        SizedBox(height: isSmallScreen ? 48 : 80),

                        // Get Started Button
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) =>
                                      const AuthOptionsScreen(),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Theme.of(
                                context,
                              ).colorScheme.primary,
                              foregroundColor: Colors.white,
                              elevation: 8,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.mic, size: 24),
                                const SizedBox(width: 12),
                                Text(
                                  'Get Started',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        SizedBox(height: isSmallScreen ? 32 : 48),

                        // Features List
                        Column(
                          children: [
                            _FeatureRow(
                              icon: Icons.high_quality,
                              text: 'High-quality audio recording',
                            ),
                            _FeatureRow(
                              icon: Icons.cloud_upload,
                              text: 'Cloud backup and sync',
                            ),
                            _FeatureRow(
                              icon: Icons.devices,
                              text: 'Access from any device',
                            ),
                          ],
                        ),

                        SizedBox(height: isSmallScreen ? 40 : 60),
                      ],
                    ),
                  ),
                ),
              ),

              // Version at the bottom
              if (_appVersion.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text(
                    _appVersion,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _FeatureRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 18,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Recording model moved to models/cloud_recording.dart

class VoiceRecorderPage extends StatefulWidget {
  const VoiceRecorderPage({super.key});

  @override
  State<VoiceRecorderPage> createState() => _VoiceRecorderPageState();
}

class _VoiceRecorderPageState extends State<VoiceRecorderPage> {
  late final AudioRecorder _audioRecorder;
  AudioPlayer? _audioPlayer;

  bool _isRecording = false;
  bool _isPlaying = false;
  String? _currentRecordingPath;
  String? _currentPlayingId;
  List<CloudRecording> _recordings = [];
  Duration _recordingDuration = Duration.zero;
  String _appVersion = '';
  final Map<String, bool> _uploadingRecordings = {};
  final Map<String, bool> _failedUploadRecordings = {};

  // Current user info
  String _currentUsername = 'Loading...';
  String? _currentUserEmail;

  @override
  void initState() {
    super.initState();
    _audioRecorder = AudioRecorder();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    await _requestPermissions();
    await _loadCurrentUser(); // Load current user info
    await _loadRecordings();
    await _loadAppVersion();

    // Clean up old cache files for current user
    final currentUser = AuthService.currentUser;
    if (currentUser != null) {
      await AudioStorageService.cleanupOldCacheFiles(currentUser.uid);
    }
  }

  Future<void> _loadCurrentUser() async {
    try {
      final currentUser = AuthService.currentUser;
      final username = await AuthService.getCurrentUserUsername();

      if (mounted) {
        setState(() {
          _currentUsername = username ?? 'Unknown User';
          _currentUserEmail = currentUser?.email;
        });
      }

      LoggingService.auth(
        'Loaded current user: $_currentUsername ($_currentUserEmail)',
      );
    } catch (e) {
      LoggingService.error('Failed to load current user info: $e', 'Auth');
      if (mounted) {
        setState(() {
          _currentUsername = 'Error loading user';
        });
      }
    }
  }

  Future<void> _requestPermissions() async {
    if (!kIsWeb) {
      try {
        // Check microphone permission status
        final micStatus = await Permission.microphone.status;

        if (!micStatus.isGranted) {
          final micResult = await Permission.microphone.request();

          if (micResult.isDenied) {
            _showErrorSnackBar(
              'Microphone permission is required for recording',
            );
          } else if (micResult.isPermanentlyDenied) {
            _showErrorSnackBar(
              'Microphone permission is permanently denied. Please enable it in Settings.',
            );
          }
        }

        // Check storage permission status
        final storageStatus = await Permission.storage.status;

        if (!storageStatus.isGranted) {
          await Permission.storage.request();
        }
      } catch (e) {
        _showErrorSnackBar('Failed to request permissions: $e');
      }
    }
  }

  Future<void> _loadRecordings() async {
    try {
      // Get current user ID for filtering
      final currentUserId = AuthService.currentUserId;

      // Load local recordings first (instant UI)
      final prefs = await SharedPreferences.getInstance();
      final recordingsJson = prefs.getStringList('recordings') ?? [];
      final allLocalRecordings = recordingsJson
          .map((json) => CloudRecording.fromLocalJson(jsonDecode(json)))
          .toList();

      // Filter recordings to only include those belonging to current user
      List<CloudRecording> userRecordings = [];
      if (currentUserId != null) {
        userRecordings = allLocalRecordings
            .where((recording) => recording.userId == currentUserId)
            .toList();

        LoggingService.firebase(
          'Loaded ${userRecordings.length} recordings for user: $currentUserId '
          '(filtered from ${allLocalRecordings.length} total)',
        );
      } else {
        LoggingService.firebase(
          'No authenticated user - showing no recordings',
        );
      }

      if (mounted) {
        setState(() {
          _recordings = userRecordings;
        });
      }

      // Sync with cloud if authenticated
      if (AuthService.isAuthenticated && currentUserId != null) {
        await _syncWithCloud();
      }
    } catch (e) {
      LoggingService.error('Failed to load recordings: $e', 'AudioStorage');
    }
  }

  Future<void> _loadAppVersion() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(() {
          _appVersion = 'v${packageInfo.version} (${packageInfo.buildNumber})';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _appVersion = 'v1.0.0+7'; // fallback version
        });
      }
    }
  }

  Future<void> _saveRecordings() async {
    final prefs = await SharedPreferences.getInstance();
    final recordingsJson = _recordings
        .map((recording) => jsonEncode(recording.toLocalJson()))
        .toList();
    await prefs.setStringList('recordings', recordingsJson);
  }

  Future<void> _startRecording() async {
    try {
      if (kIsWeb) {
        _showErrorSnackBar('Recording is not supported on web platform');
        return;
      }

      // Get current authenticated user
      final currentUser = AuthService.currentUser;
      if (currentUser == null) {
        _showErrorSnackBar('Must be signed in to record audio');
        return;
      }

      // Get secure user-specific file path
      final filePath = await SecureFileService.getSecureRecordingPath(
        currentUser.uid,
      );
      LoggingService.firebase(
        'Creating recording for user ${currentUser.uid} at: $filePath',
      );

      final permissionStatus = await Permission.microphone.status;

      if (!permissionStatus.isGranted) {
        final requestResult = await Permission.microphone.request();

        if (!requestResult.isGranted) {
          String errorMessage = 'Microphone permission denied';
          if (requestResult.isPermanentlyDenied) {
            errorMessage =
                'Microphone permission permanently denied. Please enable in Settings > Privacy & Security > Microphone > StoryShare';
          } else if (requestResult.isDenied) {
            errorMessage =
                'Microphone permission denied. Please allow access to record audio.';
          }
          _showErrorSnackBar(errorMessage);
          return;
        }
      }

      await _audioRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 128000,
          sampleRate: 44100,
          numChannels: 1,
        ),
        path: filePath,
      );

      if (mounted) {
        setState(() {
          _isRecording = true;
          _currentRecordingPath = filePath;
          _recordingDuration = Duration.zero;
        });
      }

      // Start timer to update recording duration with 5-minute limit
      _startRecordingTimer();
    } catch (e) {
      _showErrorSnackBar('Failed to start recording: $e');
    }
  }

  void _startRecordingTimer() {
    Future.delayed(const Duration(seconds: 1), () {
      if (_isRecording && mounted) {
        setState(() {
          _recordingDuration += const Duration(seconds: 1);
        });

        // Check if we've reached the 5-minute limit
        if (_recordingDuration.inMinutes >= 5) {
          _showErrorSnackBar('Maximum recording time reached (5 minutes)');
          _stopRecording();
          return;
        }

        _startRecordingTimer();
      }
    });
  }

  Future<void> _stopRecording() async {
    try {
      final path = await _audioRecorder.stop();
      if (mounted) {
        setState(() {
          _isRecording = false;
        });
      }

      if (path != null) {
        _showRecordingDialog();
      }
    } catch (e) {
      _showErrorSnackBar('Failed to stop recording: $e');
    }
  }

  Future<void> _showRecordingDialog() async {
    final TextEditingController nameController = TextEditingController();

    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Save Recording'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Duration: ${_formatDuration(_recordingDuration)}'),
              if (_recordingDuration.inMinutes >= 5)
                Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: Text(
                    'Maximum recording length reached (5 minutes)',
                    style: TextStyle(color: Colors.orange[700], fontSize: 12),
                  ),
                ),
              const SizedBox(height: 16),
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Recording Name',
                  hintText: 'Enter a name for your recording',
                  border: OutlineInputBorder(),
                ),
                autofocus: true,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                _discardRecording();
                Navigator.of(context).pop();
              },
              child: const Text('Discard'),
            ),
            ElevatedButton(
              onPressed: () {
                final name = nameController.text.trim();
                if (name.isNotEmpty) {
                  _saveRecording(name);
                  Navigator.of(context).pop();
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _saveRecording(String customName) async {
    if (_currentRecordingPath == null) return;
    if (!AuthService.isAuthenticated) {
      _showErrorSnackBar('Please sign in to save recordings');
      return;
    }

    final userId = AuthService.currentUserId!;
    final recordingId = DateTime.now().millisecondsSinceEpoch.toString();

    final recording = CloudRecording(
      id: recordingId,
      customName: customName,
      localFilePath: _currentRecordingPath!,
      cloudDownloadUrl: null,
      dateTime: DateTime.now(),
      duration: _recordingDuration,
      userId: userId,
      isUploaded: false,
      isAvailableLocally: true,
      fileSizeBytes: await _getFileSize(_currentRecordingPath!),
    );

    // Update UI immediately
    if (mounted) {
      setState(() {
        _recordings.insert(0, recording);
        _currentRecordingPath = null;
        _recordingDuration = Duration.zero;
      });
    }

    // Save locally only - no automatic cloud upload
    await _saveRecordings();

    // Save local recording metadata (doesn't trigger audio stats update)
    await RecordingMetadataService.saveLocalRecordingMetadata(recording);

    _showSuccessSnackBar('Recording saved locally. Tap cloud icon to backup.');

    LoggingService.firebase(
      'Recording saved locally (not uploaded): ${recording.id}',
    );
  }

  void _discardRecording() async {
    if (_currentRecordingPath != null && !kIsWeb) {
      final success = await SecureFileService.secureDeleteFile(
        _currentRecordingPath!,
      );
      if (success) {
        LoggingService.firebase('Recording discarded: $_currentRecordingPath');
      } else {
        LoggingService.error(
          'Failed to discard recording: $_currentRecordingPath',
          'Recording',
        );
      }
    }
    if (mounted) {
      setState(() {
        _currentRecordingPath = null;
        _recordingDuration = Duration.zero;
      });
    }
  }

  /// Get file size in bytes
  Future<int> _getFileSize(String filePath) async {
    try {
      if (kIsWeb) return 0;
      final file = File(filePath);
      if (await file.exists()) {
        return await file.length();
      }
      return 0;
    } catch (e) {
      LoggingService.error('Failed to get file size: $e', 'AudioStorage');
      return 0;
    }
  }

  /// Manually upload recording to cloud storage (triggered by user button)
  Future<void> _manualUploadRecording(CloudRecording recording) async {
    try {
      // Mark as uploading
      if (mounted) {
        setState(() {
          _uploadingRecordings[recording.id] = true;
        });
      }

      LoggingService.firebase(
        'Starting manual cloud upload for: ${recording.id}',
      );

      // Use the manual upload service
      final uploadedRecording =
          await ManualUploadService.uploadRecordingToCloud(recording);

      // Update local recording and UI
      if (mounted) {
        setState(() {
          final index = _recordings.indexWhere((r) => r.id == recording.id);
          if (index != -1) {
            _recordings[index] = uploadedRecording;
          }
          _uploadingRecordings.remove(recording.id);
          _failedUploadRecordings.remove(recording.id);
        });
      }

      await _saveRecordings();
      _showSuccessSnackBar(
        '☁️ Recording backed up to cloud! Now counted in your audio stats.',
      );

      LoggingService.firebase(
        'Successfully manually uploaded: ${recording.id}',
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _uploadingRecordings.remove(recording.id);
          _failedUploadRecordings[recording.id] = true;
        });
      }
      _showErrorSnackBar('Failed to backup recording: ${e.toString()}');
      LoggingService.error('Manual cloud upload failed: $e', 'AudioStorage');
    }
  }

  /// Upload all pending recordings to cloud
  Future<void> _uploadAllPendingRecordings() async {
    final pendingRecordings = ManualUploadService.getUploadableRecordings(
      _recordings,
    );

    if (pendingRecordings.isEmpty) {
      _showInfoSnackBar('No recordings pending upload');
      return;
    }

    final confirmUpload = await _showConfirmDialog(
      'Upload ${pendingRecordings.length} recordings?',
      'This will backup all local recordings to the cloud and add them to your audio statistics.',
    );

    if (!confirmUpload) return;

    try {
      // Mark all as uploading
      if (mounted) {
        setState(() {
          for (final recording in pendingRecordings) {
            _uploadingRecordings[recording.id] = true;
          }
        });
      }

      _showInfoSnackBar('Uploading ${pendingRecordings.length} recordings...');

      final uploadedRecordings =
          await ManualUploadService.uploadMultipleRecordings(
            pendingRecordings,
            onProgress: (completed, total) {
              if (mounted) {
                _showInfoSnackBar(
                  'Uploaded $completed of $total recordings...',
                );
              }
            },
          );

      // Update UI with uploaded recordings
      if (mounted) {
        setState(() {
          for (int i = 0; i < uploadedRecordings.length; i++) {
            final uploadedRecording = uploadedRecordings[i];
            final index = _recordings.indexWhere(
              (r) => r.id == uploadedRecording.id,
            );
            if (index != -1) {
              _recordings[index] = uploadedRecording;
            }
            _uploadingRecordings.remove(uploadedRecording.id);
            _failedUploadRecordings.remove(uploadedRecording.id);
          }
        });
      }

      await _saveRecordings();

      final successCount = uploadedRecordings.where((r) => r.isUploaded).length;
      _showSuccessSnackBar('☁️ $successCount recordings backed up to cloud!');
    } catch (e) {
      // Clear uploading states
      if (mounted) {
        setState(() {
          for (final recording in pendingRecordings) {
            _uploadingRecordings.remove(recording.id);
            _failedUploadRecordings[recording.id] = true;
          }
        });
      }
      _showErrorSnackBar('Failed to upload recordings: ${e.toString()}');
    }
  }

  /// Sync with cloud recordings
  Future<void> _syncWithCloud() async {
    try {
      final userId = AuthService.currentUserId;
      if (userId == null) return;

      LoggingService.firebase('Starting cloud sync for user: $userId');

      // Get cloud recordings
      final cloudRecordings = await RecordingMetadataService.getUserRecordings(
        userId,
      );

      // Merge with local recordings
      final mergedRecordings = _mergeLocalAndCloudRecordings(
        _recordings,
        cloudRecordings,
      );

      if (mounted) {
        setState(() {
          _recordings = mergedRecordings;
        });
      }

      await _saveRecordings();
      LoggingService.firebase('Cloud sync completed');
    } catch (e) {
      LoggingService.error('Cloud sync failed: $e', 'AudioStorage');
    }
  }

  /// Merge local and cloud recordings, avoiding duplicates
  /// Only includes recordings that belong to the current authenticated user
  List<CloudRecording> _mergeLocalAndCloudRecordings(
    List<CloudRecording> localRecordings,
    List<CloudRecording> cloudRecordings,
  ) {
    final currentUserId = AuthService.currentUserId;
    if (currentUserId == null) {
      LoggingService.firebase(
        'No authenticated user - returning empty recordings list',
      );
      return [];
    }

    final mergedMap = <String, CloudRecording>{};

    // Add local recordings first (with additional user verification)
    for (final recording in localRecordings) {
      if (recording.userId == currentUserId) {
        mergedMap[recording.id] = recording;
      } else {
        LoggingService.error(
          'Security: Local recording ${recording.id} belongs to different user: ${recording.userId}',
          'Recording',
        );
      }
    }

    // Add cloud recordings, updating if local exists (with user verification)
    for (final cloudRecording in cloudRecordings) {
      if (cloudRecording.userId == currentUserId) {
        final existingLocal = mergedMap[cloudRecording.id];
        if (existingLocal != null) {
          // Update local with cloud data
          mergedMap[cloudRecording.id] = existingLocal.copyWith(
            cloudDownloadUrl: cloudRecording.cloudDownloadUrl,
            isUploaded: true,
          );
        } else {
          // Add cloud recording as new
          mergedMap[cloudRecording.id] = cloudRecording.copyWith(
            isAvailableLocally: false,
          );
        }
      } else {
        LoggingService.error(
          'Security: Cloud recording ${cloudRecording.id} belongs to different user: ${cloudRecording.userId}',
          'Recording',
        );
      }
    }

    // Convert back to list and sort by date
    final mergedList = mergedMap.values.toList();
    mergedList.sort((a, b) => b.dateTime.compareTo(a.dateTime));

    LoggingService.firebase(
      'Merged ${mergedList.length} recordings for user: $currentUserId',
    );

    return mergedList;
  }

  Future<void> _playRecording(CloudRecording recording) async {
    try {
      if (_currentPlayingId == recording.id && _isPlaying) {
        await _audioPlayer?.pause();
        if (mounted) {
          setState(() {
            _isPlaying = false;
          });
        }
      } else {
        // Stop any currently playing audio
        if (_audioPlayer != null) {
          await _audioPlayer!.stop();
          await _audioPlayer!.dispose();
        }

        // Create new audio player for this recording
        _audioPlayer = AudioPlayer();

        // Listen to player state
        _audioPlayer!.onPlayerStateChanged.listen((state) {
          if (mounted) {
            setState(() {
              _isPlaying = state == PlayerState.playing;
              if (state == PlayerState.paused ||
                  state == PlayerState.stopped ||
                  state == PlayerState.completed) {
                if (state == PlayerState.completed) {
                  _currentPlayingId = null;
                }
              }
            });
          }
        });

        String playbackPath;

        if (recording.isAvailableLocally) {
          // Verify secure access to local file
          final secureFile = await SecureFileService.getSecureFile(
            recording.localFilePath,
          );
          if (secureFile == null) {
            _showErrorSnackBar(
              'Cannot access recording file - permission denied',
            );
            return;
          }
          playbackPath = secureFile.path;
        } else if (recording.cloudDownloadUrl != null) {
          // Download from cloud and cache locally
          _showSuccessSnackBar('Downloading recording...');
          try {
            // Get current user for secure cache path
            final currentUser = AuthService.currentUser;
            if (currentUser == null) {
              _showErrorSnackBar('Must be signed in to download recordings');
              return;
            }

            final localFile = await AudioStorageService.downloadAudioFile(
              recording.cloudDownloadUrl!,
              recording.id,
              currentUser.uid, // Pass userId for secure caching
            );
            playbackPath = localFile.path;

            // Update recording as locally available
            final updatedRecording = recording.copyWith(
              localFilePath: localFile.path,
              isAvailableLocally: true,
            );

            if (mounted) {
              setState(() {
                final index = _recordings.indexWhere(
                  (r) => r.id == recording.id,
                );
                if (index != -1) {
                  _recordings[index] = updatedRecording;
                }
              });
            }

            await _saveRecordings();
          } catch (e) {
            _showErrorSnackBar('Failed to download recording: ${e.toString()}');
            return;
          }
        } else {
          _showErrorSnackBar('Recording not available');
          return;
        }

        await _audioPlayer!.play(DeviceFileSource(playbackPath));
        if (mounted) {
          setState(() {
            _currentPlayingId = recording.id;
            _isPlaying = true;
          });
        }
      }
    } catch (e) {
      _showErrorSnackBar('Failed to play recording: $e');
    }
  }

  /// Download recording for offline use
  Future<void> _downloadForOffline(CloudRecording recording) async {
    if (recording.isAvailableLocally) {
      _showSuccessSnackBar('Recording is already available offline');
      return;
    }

    if (recording.cloudDownloadUrl == null) {
      _showErrorSnackBar('Recording not available for download');
      return;
    }

    try {
      _showSuccessSnackBar('Downloading recording...');

      // Get current user for secure cache path
      final currentUser = AuthService.currentUser;
      if (currentUser == null) {
        _showErrorSnackBar('Must be signed in to download recordings');
        return;
      }

      final localFile = await AudioStorageService.downloadAudioFile(
        recording.cloudDownloadUrl!,
        recording.id,
        currentUser.uid, // Pass userId for secure caching
      );

      // Update recording as locally available
      final updatedRecording = recording.copyWith(
        localFilePath: localFile.path,
        isAvailableLocally: true,
      );

      if (mounted) {
        setState(() {
          final index = _recordings.indexWhere((r) => r.id == recording.id);
          if (index != -1) {
            _recordings[index] = updatedRecording;
          }
        });
      }

      await _saveRecordings();
      _showSuccessSnackBar('Recording downloaded successfully');
    } catch (e) {
      _showErrorSnackBar('Failed to download recording: ${e.toString()}');
      LoggingService.error('Download failed: $e', 'AudioStorage');
    }
  }

  Future<void> _deleteRecording(CloudRecording recording) async {
    // Show confirmation dialog
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Delete "${recording.customName}"'),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('This will permanently delete the recording from:'),
              SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.phone_android, size: 16, color: Colors.blue),
                  SizedBox(width: 8),
                  Text('Local device storage'),
                ],
              ),
              SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.cloud, size: 16, color: Colors.green),
                  SizedBox(width: 8),
                  Text('Cloud backup'),
                ],
              ),
              SizedBox(height: 16),
              Text(
                'This action cannot be undone.',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.red,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text(
                'Delete',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await _deleteBoth(recording);
    }
  }

  /// Delete both local and cloud copies of the recording
  Future<void> _deleteBoth(CloudRecording recording) async {
    try {
      // Delete from Firebase Storage if uploaded
      if (recording.isUploaded && recording.userId.isNotEmpty) {
        await AudioStorageService.deleteAudioFile(
          recording.userId,
          recording.id,
        );
        LoggingService.firebase('Deleted cloud file: ${recording.id}');
      }

      // Delete from Firestore
      if (recording.isUploaded) {
        await RecordingMetadataService.deleteRecordingMetadata(
          recording.userId,
          recording.id,
        );
        LoggingService.firebase('Deleted cloud metadata: ${recording.id}');
      }

      // Delete local file using secure deletion
      if (recording.isAvailableLocally && !kIsWeb) {
        final success = await SecureFileService.secureDeleteFile(
          recording.localFilePath,
        );
        if (success) {
          LoggingService.firebase(
            'Securely deleted local file: ${recording.id}',
          );
        } else {
          LoggingService.error(
            'Failed to securely delete local file: ${recording.id}',
            'AudioStorage',
          );
        }
      }

      // Remove recording from UI completely
      if (mounted) {
        setState(() {
          _recordings.removeWhere((r) => r.id == recording.id);
          if (_currentPlayingId == recording.id) {
            _audioPlayer?.stop();
            _currentPlayingId = null;
            _isPlaying = false;
          }
          _uploadingRecordings.remove(recording.id);
          _failedUploadRecordings.remove(recording.id);
        });
      }

      await _saveRecordings();
      _showSuccessSnackBar('Recording deleted from device and cloud');

      LoggingService.firebase(
        'Successfully deleted recording from both local and cloud: ${recording.id}',
      );
    } catch (e) {
      _showErrorSnackBar('Failed to delete recording: ${e.toString()}');
      LoggingService.error('Delete recording failed: $e', 'AudioStorage');
    }
  }

  /// Retry uploading a failed recording to cloud storage
  Future<void> _retryUploadToCloud(CloudRecording recording) async {
    try {
      // Clear the failed upload flag and start retry
      if (mounted) {
        setState(() {
          _failedUploadRecordings.remove(recording.id);
          _uploadingRecordings[recording.id] = true;
        });
      }

      LoggingService.firebase('Retrying cloud upload for: ${recording.id}');

      // Upload audio file to Firebase Storage
      final downloadUrl = await AudioStorageService.uploadAudioFile(
        File(recording.localFilePath),
        recording.userId,
        recording.id,
      );

      // Create updated recording with cloud URL
      final cloudRecording = recording.copyWith(
        cloudDownloadUrl: downloadUrl,
        isUploaded: true,
      );

      // Save metadata to Firestore
      await RecordingMetadataService.saveRecordingMetadata(cloudRecording);

      // Update local recording and UI
      if (mounted) {
        setState(() {
          final index = _recordings.indexWhere((r) => r.id == recording.id);
          if (index != -1) {
            _recordings[index] = cloudRecording;
          }
          _uploadingRecordings.remove(recording.id);
        });
      }

      await _saveRecordings();
      _showSuccessSnackBar('Recording synced to cloud successfully');

      LoggingService.firebase('Successfully retried upload: ${recording.id}');
    } catch (e) {
      if (mounted) {
        setState(() {
          _uploadingRecordings.remove(recording.id);
          _failedUploadRecordings[recording.id] = true;
        });
      }
      _showErrorSnackBar('Retry failed: ${e.toString()}');
      LoggingService.error('Cloud upload retry failed: $e', 'AudioStorage');
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.green),
    );
  }

  void _showInfoSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.blue),
    );
  }

  /// Show confirmation dialog
  Future<bool> _showConfirmDialog(String title, String message) async {
    return await showDialog<bool>(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: Text(title),
              content: Text(message),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Upload'),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  /// Show logout confirmation dialog
  Future<bool?> _showLogoutConfirmation() async {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Sign Out'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Are you sure you want to sign out?'),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primaryContainer.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Currently signed in as:',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '👤 $_currentUsername',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    if (_currentUserEmail != null)
                      Text(
                        '📧 $_currentUserEmail',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text(
                'Sign Out',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Show delete account confirmation dialog
  Future<bool?> _showDeleteAccountConfirmation() async {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.warning, color: Colors.red),
              SizedBox(width: 8),
              Text('Delete Account'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This will permanently delete your account and ALL data:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              const Row(
                children: [
                  Icon(Icons.person, size: 16, color: Colors.red),
                  SizedBox(width: 8),
                  Text('User profile and settings'),
                ],
              ),
              const SizedBox(height: 4),
              const Row(
                children: [
                  Icon(Icons.mic, size: 16, color: Colors.red),
                  SizedBox(width: 8),
                  Text('All recordings (local & cloud)'),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Account to be deleted:',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '👤 $_currentUsername',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    if (_currentUserEmail != null)
                      Text(
                        '📧 $_currentUserEmail',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'This action cannot be undone.',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.red,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text(
                'Delete Account',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Handle logout with loading state and explicit navigation to landing page
  Future<void> _handleLogout() async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return const AlertDialog(
            content: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 20),
                Text('Signing out...'),
              ],
            ),
          );
        },
      );

      // Clear recordings before logout for privacy
      if (mounted) {
        setState(() {
          _recordings.clear();
          _currentUsername = 'Loading...';
          _currentUserEmail = null;
        });
      }

      // Perform logout
      await AuthService.signOut();

      // Dismiss loading dialog
      if (mounted) {
        Navigator.of(context).pop();
      }

      // Show success message briefly
      _showSuccessSnackBar('Successfully signed out');

      // Wait a moment for the success message to show
      await Future.delayed(const Duration(milliseconds: 500));

      // Force navigation to landing page
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const LandingPage()),
          (route) => false,
        );
      }

      LoggingService.auth(
        'User manually signed out and navigated to landing page',
      );
    } catch (e) {
      // Dismiss loading dialog
      if (mounted) {
        Navigator.of(context).pop();
      }

      // Show error message
      _showErrorSnackBar('Failed to sign out: ${e.toString()}');
      LoggingService.error('Error during manual logout: $e', 'Auth');
    }
  }

  /// Handle account deletion with complete data cleanup
  Future<void> _handleDeleteAccount() async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return const AlertDialog(
            content: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 20),
                Text('Deleting account...'),
              ],
            ),
          );
        },
      );

      final currentUser = AuthService.currentUser;
      if (currentUser == null) {
        throw Exception('No user is currently signed in');
      }

      final userId = currentUser.uid;
      LoggingService.auth(
        'Starting complete account deletion for user: $userId',
      );

      // Delete all cloud storage files
      await AudioStorageService.deleteAllUserFiles(userId);

      // Delete all local cached files
      await AudioStorageService.deleteAllUserCacheFiles(userId);

      // Clear UI state
      if (mounted) {
        setState(() {
          _recordings.clear();
          _currentUsername = 'Loading...';
          _currentUserEmail = null;
        });
      }

      // Delete user account (this deletes user profile and recordings metadata)
      await AuthService.deleteCurrentUserAccount();

      // Dismiss loading dialog
      if (mounted) {
        Navigator.of(context).pop();
      }

      // Show success message briefly
      _showSuccessSnackBar('Account and all data deleted successfully');

      // Wait a moment for the success message to show
      await Future.delayed(const Duration(milliseconds: 500));

      // Force navigation to landing page
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const LandingPage()),
          (route) => false,
        );
      }

      LoggingService.auth(
        'Complete account deletion successful and navigated to landing page',
      );
    } catch (e) {
      // Dismiss loading dialog
      if (mounted) {
        Navigator.of(context).pop();
      }

      // Show error message
      _showErrorSnackBar('Failed to delete account: ${e.toString()}');
      LoggingService.error('Error during account deletion: $e', 'Auth');
    }
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _audioRecorder.dispose();
    _audioPlayer?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'StoryShare',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            Text(
              '👤 $_currentUsername',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(
                  context,
                ).colorScheme.onPrimaryContainer.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        actions: [
          // Show upload all button if there are recordings pending upload
          if (ManualUploadService.hasRecordingsPendingUpload(_recordings))
            IconButton(
              onPressed: _uploadAllPendingRecordings,
              icon: Stack(
                children: [
                  const Icon(Icons.backup, color: Colors.white),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: Colors.orange,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      child: Text(
                        '${ManualUploadService.getPendingUploadCount(_recordings)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
              tooltip: 'Backup all local recordings to cloud',
            ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'logout') {
                final shouldLogout = await _showLogoutConfirmation();
                if (shouldLogout == true) {
                  await _handleLogout();
                }
              } else if (value == 'delete_account') {
                final shouldDelete = await _showDeleteAccountConfirmation();
                if (shouldDelete == true) {
                  await _handleDeleteAccount();
                }
              }
            },
            icon: const Icon(Icons.more_vert, color: Colors.white),
            itemBuilder: (BuildContext context) => [
              const PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, size: 20),
                    SizedBox(width: 8),
                    Text('Sign Out'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'delete_account',
                child: Row(
                  children: [
                    Icon(Icons.delete_forever, size: 20, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Delete Account', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Theme.of(context).colorScheme.primaryContainer,
              Theme.of(context).colorScheme.surface,
            ],
          ),
        ),
        width: double.infinity,
        height: double.infinity,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              mainAxisSize: MainAxisSize.max,
              children: [
                // Recording Section
                Container(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    children: [
                      // Recording Duration
                      if (_isRecording)
                        Column(
                          children: [
                            Text(
                              _formatDuration(_recordingDuration),
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red,
                                  ),
                            ),
                            Text(
                              '${5 - _recordingDuration.inMinutes} min remaining',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: Colors.red[700]),
                            ),
                            const SizedBox(height: 20),
                          ],
                        ),

                      // Record Button
                      GestureDetector(
                        onTap: _isRecording ? _stopRecording : _startRecording,
                        child: Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _isRecording
                                ? Colors.red
                                : Theme.of(context).colorScheme.primary,
                            boxShadow: [
                              BoxShadow(
                                color:
                                    (_isRecording
                                            ? Colors.red
                                            : Theme.of(
                                                context,
                                              ).colorScheme.primary)
                                        .withValues(alpha: 0.3),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Icon(
                            kIsWeb
                                ? Icons.web_asset_off
                                : (_isRecording ? Icons.stop : Icons.mic),
                            size: 48,
                            color: Colors.white,
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      Text(
                        kIsWeb
                            ? 'Recording not available on web'
                            : (_isRecording
                                  ? 'Tap to stop recording'
                                  : 'Tap to start recording'),
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),

                      if (!kIsWeb && !_isRecording && _recordings.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Text(
                            'Maximum recording time: 5 minutes',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: Colors.grey[600]),
                          ),
                        ),
                    ],
                  ),
                ),

                // Recordings List Section
                Expanded(
                  child: _recordings.isEmpty
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.mic_none,
                              size: 64,
                              color: Colors.grey[400],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No recordings yet',
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(color: Colors.grey[600]),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Tap the microphone button to start recording',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: Colors.grey[500]),
                              textAlign: TextAlign.center,
                            ),

                            // Version display within empty state
                            const Spacer(),
                            if (_appVersion.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.all(8),
                                child: Text(
                                  _appVersion,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurface
                                            .withValues(alpha: 0.6),
                                      ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                'Your Recordings (${_recordings.length})',
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                            ),
                            Expanded(
                              child: Column(
                                children: [
                                  Expanded(
                                    child: ListView.builder(
                                      padding: const EdgeInsets.only(
                                        bottom: 16,
                                      ),
                                      itemCount: _recordings.length,
                                      itemBuilder: (context, index) {
                                        final recording = _recordings[index];
                                        final isCurrentlyPlaying =
                                            _currentPlayingId == recording.id &&
                                            _isPlaying;

                                        return Card(
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 4,
                                          ),
                                          child: ListTile(
                                            leading: CircleAvatar(
                                              backgroundColor:
                                                  isCurrentlyPlaying
                                                  ? Colors.green
                                                  : Theme.of(
                                                      context,
                                                    ).colorScheme.primary,
                                              child: Icon(
                                                isCurrentlyPlaying
                                                    ? Icons.pause
                                                    : Icons.play_arrow,
                                                color: Colors.white,
                                              ),
                                            ),
                                            title: Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    recording.customName,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                                // Cloud sync status indicators
                                                if (_uploadingRecordings[recording
                                                        .id] ==
                                                    true)
                                                  const SizedBox(
                                                    width: 16,
                                                    height: 16,
                                                    child:
                                                        CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                        ),
                                                  )
                                                else if (_failedUploadRecordings[recording
                                                        .id] ==
                                                    true)
                                                  Icon(
                                                    Icons.cloud_off,
                                                    color: Colors.red[600],
                                                    size: 18,
                                                  )
                                                else if (recording.isUploaded)
                                                  Icon(
                                                    Icons.cloud_done,
                                                    color: Colors.green[600],
                                                    size: 18,
                                                  )
                                                else if (recording
                                                    .isAvailableLocally)
                                                  Icon(
                                                    Icons.cloud_upload,
                                                    color: Colors.orange[600],
                                                    size: 18,
                                                  ),
                                                const SizedBox(width: 4),
                                                if (recording
                                                    .isAvailableLocally)
                                                  Icon(
                                                    Icons.phone_android,
                                                    color: Colors.blue[600],
                                                    size: 16,
                                                  ),
                                              ],
                                            ),
                                            subtitle: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  recording.formattedDateTime,
                                                ),
                                                Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    Text(
                                                      'Duration: ${recording.formattedDuration}',
                                                    ),
                                                    if (recording
                                                            .fileSizeBytes !=
                                                        null)
                                                      Text(
                                                        recording
                                                            .formattedFileSize,
                                                        style: Theme.of(context)
                                                            .textTheme
                                                            .bodySmall
                                                            ?.copyWith(
                                                              color: Colors
                                                                  .grey[600],
                                                            ),
                                                      ),
                                                  ],
                                                ),
                                                if (_uploadingRecordings[recording
                                                        .id] ==
                                                    true)
                                                  Text(
                                                    'Uploading...',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          color: Colors
                                                              .orange[600],
                                                        ),
                                                  )
                                                else if (_failedUploadRecordings[recording
                                                        .id] ==
                                                    true)
                                                  Text(
                                                    'Upload failed - tap menu to retry',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          color:
                                                              Colors.red[600],
                                                        ),
                                                  )
                                                else
                                                  Text(
                                                    recording.isPendingUpload
                                                        ? '📱 Tap menu to backup to cloud'
                                                        : recording
                                                              .syncStatusDescription,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          color:
                                                              recording
                                                                  .isPendingUpload
                                                              ? Colors
                                                                    .orange[600]
                                                              : recording
                                                                    .isUploaded
                                                              ? Colors
                                                                    .green[600]
                                                              : Colors
                                                                    .grey[600],
                                                        ),
                                                  ),
                                              ],
                                            ),
                                            trailing: PopupMenuButton<String>(
                                              onSelected: (value) {
                                                if (value == 'delete') {
                                                  _deleteRecording(recording);
                                                } else if (value ==
                                                    'download') {
                                                  _downloadForOffline(
                                                    recording,
                                                  );
                                                } else if (value ==
                                                    'retry_upload') {
                                                  _retryUploadToCloud(
                                                    recording,
                                                  );
                                                } else if (value ==
                                                    'manual_upload') {
                                                  _manualUploadRecording(
                                                    recording,
                                                  );
                                                }
                                              },
                                              itemBuilder: (BuildContext context) => [
                                                // Manual upload option for recordings that can be uploaded
                                                if (recording.canUploadToCloud)
                                                  const PopupMenuItem<String>(
                                                    value: 'manual_upload',
                                                    child: Row(
                                                      children: [
                                                        Icon(
                                                          Icons.backup,
                                                          color: Colors.blue,
                                                          size: 20,
                                                        ),
                                                        SizedBox(width: 8),
                                                        Text('Backup to cloud'),
                                                      ],
                                                    ),
                                                  ),
                                                // Retry upload option for failed uploads
                                                if (_failedUploadRecordings[recording
                                                        .id] ==
                                                    true)
                                                  const PopupMenuItem<String>(
                                                    value: 'retry_upload',
                                                    child: Row(
                                                      children: [
                                                        Icon(
                                                          Icons.cloud_upload,
                                                          color: Colors.orange,
                                                          size: 20,
                                                        ),
                                                        SizedBox(width: 8),
                                                        Text('Retry upload'),
                                                      ],
                                                    ),
                                                  ),
                                                if (!recording
                                                        .isAvailableLocally &&
                                                    recording
                                                            .cloudDownloadUrl !=
                                                        null)
                                                  const PopupMenuItem<String>(
                                                    value: 'download',
                                                    child: Row(
                                                      children: [
                                                        Icon(
                                                          Icons.download,
                                                          size: 20,
                                                        ),
                                                        SizedBox(width: 8),
                                                        Text(
                                                          'Download for offline',
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                if (recording
                                                        .isAvailableLocally ||
                                                    recording.isUploaded)
                                                  const PopupMenuItem<String>(
                                                    value: 'delete',
                                                    child: Row(
                                                      children: [
                                                        Icon(
                                                          Icons.delete_outline,
                                                          color: Colors.red,
                                                          size: 20,
                                                        ),
                                                        SizedBox(width: 8),
                                                        Text('Delete'),
                                                      ],
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            onTap: () =>
                                                _playRecording(recording),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                  // Version display at bottom of recordings list
                                  if (_appVersion.isNotEmpty)
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(8),
                                      color: Theme.of(context)
                                          .colorScheme
                                          .surface
                                          .withValues(alpha: 0.7),
                                      child: Text(
                                        _appVersion,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurface
                                                  .withValues(alpha: 0.6),
                                            ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
