import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'logging_service.dart';
import 'user_audio_stats_service.dart';

/// User profile model
class UserProfile {
  final String uid;
  final String username;
  final String phoneNumber;
  final DateTime createdAt;
  final DateTime? lastLoginAt;

  UserProfile({
    required this.uid,
    required this.username,
    required this.phoneNumber,
    required this.createdAt,
    this.lastLoginAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'username': username,
      'phoneNumber': phoneNumber,
      'createdAt': createdAt.toIso8601String(),
      'lastLoginAt': lastLoginAt?.toIso8601String(),
    };
  }

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      uid: map['uid'] ?? '',
      username: map['username'] ?? '',
      phoneNumber: map['phoneNumber'] ?? '',
      createdAt: DateTime.parse(map['createdAt']),
      lastLoginAt: map['lastLoginAt'] != null
          ? DateTime.parse(map['lastLoginAt'])
          : null,
    );
  }
}

/// Service for managing user profiles in Firestore
class UserService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // Collection reference
  static final CollectionReference _usersCollection = _firestore.collection(
    'users',
  );

  /// Create user profile after successful authentication
  static Future<UserProfile> createUserProfile({
    required String username,
    required String phoneNumber,
    bool skipUsernameCheck = false,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('No authenticated user');

    try {
      // Check if current user already has a profile (shouldn't happen in normal flow)
      final existingProfile = await getUserProfile(user.uid);
      if (existingProfile != null) {
        LoggingService.auth(
          'User ${user.uid} already has a profile with username: ${existingProfile.username}',
        );
        throw Exception(
          'User profile already exists. Please sign out and try again.',
        );
      }

      // Check if username is available (skip during registration if already validated)
      if (!skipUsernameCheck) {
        LoggingService.auth(
          'Checking username availability during profile creation',
        );
        final isAvailable = await isUsernameAvailable(username);
        if (!isAvailable) {
          throw Exception(
            'Username is already taken. Please choose a different one.',
          );
        }
      } else {
        LoggingService.auth(
          'Skipping username availability check during registration',
        );
      }

      final userProfile = UserProfile(
        uid: user.uid,
        username: username
            .toLowerCase(), // Store username in lowercase for consistency
        phoneNumber: phoneNumber,
        createdAt: DateTime.now(),
      );

      // Create user profile document
      final userDoc = _usersCollection.doc(user.uid);
      await userDoc.set(userProfile.toMap());

      // Initialize audio statistics for new user
      await UserAudioStatsService.initializeUserAudioStats(user.uid);

      // Update Firebase Auth display name
      await user.updateDisplayName(username);

      LoggingService.auth('User profile created successfully for $username');
      return userProfile;
    } catch (e) {
      LoggingService.error('Error creating user profile: $e', 'UserService');
      rethrow;
    }
  }

  /// Get user profile by UID
  static Future<UserProfile?> getUserProfile(String uid) async {
    try {
      final doc = await _usersCollection.doc(uid).get();
      if (doc.exists) {
        return UserProfile.fromMap(doc.data() as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      LoggingService.error('Error getting user profile: $e', 'UserService');
      return null;
    }
  }

  /// Get current user profile
  static Future<UserProfile?> getCurrentUserProfile() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    return await getUserProfile(user.uid);
  }

  /// Check if username is available
  static Future<bool> isUsernameAvailable(String username) async {
    try {
      LoggingService.auth(
        'Checking availability for username: ${username.toLowerCase()}',
      );

      final querySnapshot = await _usersCollection
          .where('username', isEqualTo: username.toLowerCase())
          .limit(1)
          .get();

      final isAvailable = querySnapshot.docs.isEmpty;
      LoggingService.auth(
        'Username ${username.toLowerCase()} availability: $isAvailable (${querySnapshot.docs.length} existing)',
      );

      return isAvailable;
    } catch (e) {
      LoggingService.error(
        'Error checking username availability for ${username.toLowerCase()}: $e',
        'UserService',
      );
      // On error, assume username is available and let the creation attempt handle duplicates
      // This prevents false "already taken" errors due to permission/network issues
      return true;
    }
  }

  /// Get user ID by username
  static Future<String?> getUserIdByUsername(String username) async {
    try {
      final querySnapshot = await _usersCollection
          .where('username', isEqualTo: username.toLowerCase())
          .limit(1)
          .get();
      if (querySnapshot.docs.isNotEmpty) {
        return querySnapshot.docs.first.id; // Document ID is the UID
      }
      return null;
    } catch (e) {
      LoggingService.error(
        'Error getting user ID by username: $e',
        'UserService',
      );
      return null;
    }
  }

  /// Get phone number by username
  static Future<String?> getPhoneByUsername(String username) async {
    try {
      final querySnapshot = await _usersCollection
          .where('username', isEqualTo: username.toLowerCase())
          .limit(1)
          .get();
      if (querySnapshot.docs.isNotEmpty) {
        final data = querySnapshot.docs.first.data() as Map<String, dynamic>?;
        return data?['phoneNumber'];
      }
      return null;
    } catch (e) {
      LoggingService.error(
        'Error getting phone by username: $e',
        'UserService',
      );
      return null;
    }
  }

  /// Check if current authenticated user already has a profile (indicating existing registration)
  static Future<bool> doesCurrentUserHaveProfile() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        LoggingService.auth('No authenticated user - no profile exists');
        return false;
      }

      LoggingService.auth(
        'Checking if current user has existing profile: ${user.uid}',
      );

      final doc = await _usersCollection.doc(user.uid).get();
      final hasProfile = doc.exists;

      LoggingService.auth('Current user profile exists: $hasProfile');
      return hasProfile;
    } catch (e) {
      LoggingService.error(
        'Error checking user profile existence: $e',
        'UserService',
      );
      // If we can't determine, assume no profile to allow registration to proceed
      return false;
    }
  }

  /// Update last login time
  static Future<void> updateLastLogin() async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      await _usersCollection.doc(user.uid).update({
        'lastLoginAt': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      LoggingService.error('Error updating last login: $e', 'UserService');
    }
  }

  /// Mark user as SMS verified
  static Future<void> markSmsVerified(String uid) async {
    try {
      await _usersCollection.doc(uid).update({'smsVerified': true});
      LoggingService.auth('Marked user as SMS verified: $uid');
    } catch (e) {
      LoggingService.error('Error marking SMS verified: $e', 'UserService');
    }
  }

  /// Check if user has completed profile setup
  static Future<bool> hasUserCompletedSetup() async {
    final user = _auth.currentUser;
    if (user == null) return false;

    try {
      final doc = await _usersCollection.doc(user.uid).get();
      return doc.exists;
    } catch (e) {
      LoggingService.error('Error checking user setup: $e', 'UserService');
      return false;
    }
  }

  /// Delete user profile and cleanup
  static Future<void> deleteUserProfile() async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      // Delete user profile document
      final userDoc = _usersCollection.doc(user.uid);
      await userDoc.delete();

      LoggingService.auth('User profile deleted successfully');
    } catch (e) {
      LoggingService.error('Error deleting user profile: $e', 'UserService');
      rethrow;
    }
  }

  /// Delete all user data including recordings metadata
  static Future<void> deleteAllUserData(String userId) async {
    try {
      // Delete user profile
      await _usersCollection.doc(userId).delete();
      LoggingService.auth('User profile deleted for: $userId');

      // Delete all user recordings metadata from correct collection structure
      final recordingsCollection = _firestore
          .collection('user_recordings')
          .doc(userId)
          .collection('recordings');

      final recordingsQuery = await recordingsCollection.get();

      final batch = _firestore.batch();
      for (final doc in recordingsQuery.docs) {
        batch.delete(doc.reference);
      }

      // Also delete the user_recordings document itself
      batch.delete(_firestore.collection('user_recordings').doc(userId));

      await batch.commit();

      // Delete user audio statistics
      await UserAudioStatsService.deleteUserAudioStats(userId);

      LoggingService.auth(
        'Deleted ${recordingsQuery.docs.length} recording metadata documents for user: $userId',
      );
    } catch (e) {
      LoggingService.error('Error deleting all user data: $e', 'UserService');
      rethrow;
    }
  }
}
