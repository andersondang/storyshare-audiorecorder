import 'package:firebase_auth/firebase_auth.dart';
import 'logging_service.dart';
import 'user_service.dart';

/// Authentication service for managing user authentication
class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Get current authenticated user
  static User? get currentUser => _auth.currentUser;

  /// Get current user's UID
  static String? get currentUserId => _auth.currentUser?.uid;

  /// Check if user is authenticated
  static bool get isAuthenticated => _auth.currentUser != null;

  /// Listen to authentication state changes
  static Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Sign out current user
  static Future<void> signOut() async {
    try {
      await _auth.signOut();
      LoggingService.auth('Successfully signed out');
    } catch (e) {
      LoggingService.error('Error signing out: $e', 'Auth');
      rethrow;
    }
  }

  /// Update current user's display name
  static Future<void> updateDisplayName(String displayName) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('No user is currently signed in');

    try {
      await user.updateDisplayName(displayName);
      LoggingService.auth('Display name updated successfully');
    } catch (e) {
      LoggingService.error('Error updating display name: $e', 'Auth');
      rethrow;
    }
  }

  /// Get current user's creation time
  static DateTime? get userCreationTime {
    final user = _auth.currentUser;
    return user?.metadata.creationTime;
  }

  /// Get current user's last sign in time
  static DateTime? get userLastSignInTime {
    final user = _auth.currentUser;
    return user?.metadata.lastSignInTime;
  }

  // Username/Password authentication methods

  /// Setup username and password for current authenticated user (after phone verification)
  static Future<void> setupUserCredentials(
    String username,
    String password,
  ) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('No user is currently signed in');

    try {
      LoggingService.auth(
        'Setting up credentials for phone-verified user: ${user.uid}',
      );

      final phoneNumber = user.phoneNumber;
      if (phoneNumber == null) throw Exception('User has no phone number');

      // Create user profile in Firestore
      await UserService.createUserProfile(
        username: username,
        phoneNumber: phoneNumber,
        skipUsernameCheck: true,
      );

      // Link email/password credential to existing phone-authenticated user
      final email = _usernameToEmail(username);
      LoggingService.auth('Linking email/password credential: $email');

      final credential = EmailAuthProvider.credential(
        email: email,
        password: password,
      );

      await user.linkWithCredential(credential);
      LoggingService.auth(
        'Successfully linked email/password credential to phone-verified user',
      );
      LoggingService.auth(
        'Registration: Phone+username+password setup completed',
      );
    } catch (e) {
      LoggingService.error('Error setting up credentials: $e', 'Auth');
      rethrow;
    }
  }

  /// Sign in with username and password
  static Future<UserCredential> signInWithUsernameAndPassword(
    String username,
    String password,
  ) async {
    try {
      LoggingService.auth('Starting username+password login for: "$username"');

      // Convert username to email format for Firebase Auth
      final email = _usernameToEmail(username);
      LoggingService.auth(
        'Username+password login: converting username "$username" to email "$email"',
      );

      LoggingService.auth('Attempting Firebase Auth sign in...');
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      LoggingService.auth('Firebase Auth sign in completed');
      LoggingService.auth('User UID: ${userCredential.user?.uid}');
      LoggingService.auth('User email: ${userCredential.user?.email}');
      LoggingService.auth(
        'User anonymous: ${userCredential.user?.isAnonymous}',
      );
      LoggingService.auth(
        'User verified: ${userCredential.user?.emailVerified}',
      );

      LoggingService.auth('Updating last login time...');
      await UserService.updateLastLogin();
      LoggingService.auth('Last login time updated');

      LoggingService.auth('Successfully signed in with username and password');
      return userCredential;
    } catch (e, stackTrace) {
      LoggingService.error('=== AUTH ERROR DEBUG ===', 'Auth');
      LoggingService.error('Login failed for username: "$username"', 'Auth');
      LoggingService.error('Error: $e', 'Auth');
      LoggingService.error('Stack trace: $stackTrace', 'Auth');

      // Provide specific error guidance
      if (e.toString().contains('user-not-found')) {
        LoggingService.error(
          'ERROR CAUSE: User account does not exist',
          'Auth',
        );
        LoggingService.error('SOLUTION: User needs to register first', 'Auth');
      } else if (e.toString().contains('wrong-password')) {
        LoggingService.error('ERROR CAUSE: Incorrect password', 'Auth');
        LoggingService.error('SOLUTION: Check password and try again', 'Auth');
      } else if (e.toString().contains('invalid-email')) {
        LoggingService.error('ERROR CAUSE: Invalid email format', 'Auth');
        LoggingService.error(
          'SOLUTION: Check username conversion logic',
          'Auth',
        );
      } else if (e.toString().contains('network-request-failed')) {
        LoggingService.error('ERROR CAUSE: Network connectivity issue', 'Auth');
        LoggingService.error('SOLUTION: Check internet connection', 'Auth');
      }
      LoggingService.error('=== END AUTH ERROR DEBUG ===', 'Auth');

      rethrow;
    }
  }

  /// Check if current user has setup a password
  static Future<bool> hasCurrentUserSetupPassword() async {
    final user = _auth.currentUser;
    if (user == null) return false;

    try {
      // Check if user profile exists in Firestore
      return await UserService.hasUserCompletedSetup();
    } catch (e) {
      LoggingService.error('Error checking current user setup: $e', 'Auth');
      return false;
    }
  }

  /// Get current user's username
  static Future<String?> getCurrentUserUsername() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    try {
      final userProfile = await UserService.getCurrentUserProfile();
      return userProfile?.username;
    } catch (e) {
      LoggingService.error('Error getting current user username: $e', 'Auth');
      return null;
    }
  }

  /// Delete current user account and all associated data
  static Future<void> deleteCurrentUserAccount() async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('No user is currently signed in');

    try {
      final userId = user.uid;
      
      // Delete all user data from Firestore (profile + recordings metadata)
      await UserService.deleteAllUserData(userId);

      // Delete Firebase Auth account
      await user.delete();
      LoggingService.auth('User account and all data deleted successfully');
    } catch (e) {
      LoggingService.error('Error deleting user account: $e', 'Auth');
      rethrow;
    }
  }

  // Helper methods

  /// Convert username to email format for Firebase Auth
  static String _usernameToEmail(String username) {
    return '${username.toLowerCase()}@storyshare.app';
  }

  /// Check if username is available
  static Future<bool> isUsernameAvailable(String username) async {
    return await UserService.isUsernameAvailable(username);
  }

  /// Sign in with phone number (for users who already completed SMS verification)
  static Future<UserCredential> signInWithPhoneNumber(
    String phoneNumber,
    String smsCode,
    String verificationId,
  ) async {
    try {
      LoggingService.auth('Starting phone number login for: $phoneNumber');
      
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      );
      
      final userCredential = await _auth.signInWithCredential(credential);
      
      // Mark user as SMS verified and update last login time
      await UserService.markSmsVerified(userCredential.user!.uid);
      await UserService.updateLastLogin();
      
      LoggingService.auth('Successfully signed in with phone number');
      return userCredential;
    } catch (e) {
      LoggingService.error('Phone number login failed: $e', 'Auth');
      rethrow;
    }
  }

  /// Check if user has completed phone verification
  static bool get isPhoneVerified {
    final user = _auth.currentUser;
    return user?.phoneNumber != null;
  }

  /// Update password for current authenticated user
  static Future<void> updatePassword(String newPassword) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('No user is currently signed in');

    try {
      await user.updatePassword(newPassword);
      LoggingService.auth('Password updated successfully');
    } catch (e) {
      LoggingService.error('Error updating password: $e', 'Auth');
      rethrow;
    }
  }

  /// Send SMS verification for password reset
  static Future<void> sendSmsVerification({
    required String phoneNumber,
    required Function(PhoneAuthCredential) verificationCompleted,
    required Function(FirebaseAuthException) verificationFailed,
    required Function(String, int?) codeSent,
    required Function(String) codeAutoRetrievalTimeout,
  }) async {
    try {
      LoggingService.auth('Sending SMS verification for password reset: $phoneNumber');
      
      await _auth.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        timeout: const Duration(seconds: 60),
        verificationCompleted: verificationCompleted,
        verificationFailed: verificationFailed,
        codeSent: codeSent,
        codeAutoRetrievalTimeout: codeAutoRetrievalTimeout,
      );
    } catch (e) {
      LoggingService.error('Error sending SMS verification: $e', 'Auth');
      rethrow;
    }
  }

  /// Verify SMS code and update password
  static Future<void> verifySmsAndUpdatePassword({
    required String verificationId,
    required String smsCode,
    required String newPassword,
  }) async {
    try {
      LoggingService.auth('Verifying SMS code and updating password');
      
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      );
      
      // Sign in with phone credential to verify identity
      await _auth.signInWithCredential(credential);
      
      // Update password
      await updatePassword(newPassword);
      
      LoggingService.auth('Password reset completed successfully');
    } catch (e) {
      LoggingService.error('Error verifying SMS and updating password: $e', 'Auth');
      rethrow;
    }
  }
}
