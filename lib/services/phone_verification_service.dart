import 'package:firebase_auth/firebase_auth.dart';
import 'logging_service.dart';

/// Service for handling phone number verification
class PhoneVerificationService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Verify phone number for registration
  static Future<void> verifyPhoneNumber({
    required String phoneNumber,
    required Function(PhoneAuthCredential) onVerificationCompleted,
    required Function(String, int?) onCodeSent,
    required Function(FirebaseAuthException) onVerificationFailed,
    int? timeout = 60,
  }) async {
    try {
      LoggingService.auth('Starting phone verification for: $phoneNumber');

      await _auth.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        timeout: Duration(seconds: timeout!),
        verificationCompleted: (PhoneAuthCredential credential) {
          LoggingService.auth('Phone verification completed automatically');
          onVerificationCompleted(credential);
        },
        verificationFailed: (FirebaseAuthException e) {
          LoggingService.error(
            'Phone verification failed: ${e.message}',
            'PhoneVerification',
          );
          onVerificationFailed(e);
        },
        codeSent: (String verificationId, int? resendToken) {
          LoggingService.auth('SMS code sent successfully');
          onCodeSent(verificationId, resendToken);
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          LoggingService.auth('Code auto retrieval timeout');
        },
      );
    } catch (e) {
      LoggingService.error(
        'Error during phone verification: $e',
        'PhoneVerification',
      );
      rethrow;
    }
  }

  /// Create credential from verification code
  static PhoneAuthCredential createCredential({
    required String verificationId,
    required String smsCode,
  }) {
    return PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode,
    );
  }

  /// Sign in with phone credential (for registration flow)
  static Future<UserCredential> signInWithCredential(
    PhoneAuthCredential credential,
  ) async {
    try {
      LoggingService.auth('Signing in with phone credential for registration');
      final userCredential = await _auth.signInWithCredential(credential);
      LoggingService.auth('Successfully signed in with phone credential');
      return userCredential;
    } catch (e) {
      LoggingService.error(
        'Error signing in with phone credential: $e',
        'PhoneVerification',
      );
      rethrow;
    }
  }
}
