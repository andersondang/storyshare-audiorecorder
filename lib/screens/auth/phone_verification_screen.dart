import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/phone_verification_service.dart';
import '../../services/logging_service.dart';
import '../../services/user_service.dart';
import '../../utils/phone_formatter.dart';
import '../../main.dart';

class PhoneVerificationScreen extends StatefulWidget {
  final String phoneNumber;
  final String displayPhoneNumber;
  final VoidCallback? onSuccess;

  const PhoneVerificationScreen({
    super.key,
    required this.phoneNumber,
    required this.displayPhoneNumber,
    this.onSuccess,
  });

  @override
  State<PhoneVerificationScreen> createState() =>
      _PhoneVerificationScreenState();
}

class _PhoneVerificationScreenState extends State<PhoneVerificationScreen> {
  final _codeController = TextEditingController();
  bool _isLoading = false;
  bool _isResending = false;
  String? _verificationId;
  String? _errorMessage;
  int _secondsRemaining = 60;
  bool _canResend = false;

  @override
  void initState() {
    super.initState();
    _sendVerificationCode();
    _startCountdown();
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _secondsRemaining = 60;
    _canResend = false;

    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 1));
      if (mounted) {
        setState(() {
          _secondsRemaining--;
        });
        if (_secondsRemaining <= 0) {
          setState(() {
            _canResend = true;
          });
          return false;
        }
        return true;
      }
      return false;
    });
  }

  Future<void> _sendVerificationCode() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await PhoneVerificationService.verifyPhoneNumber(
        phoneNumber: widget.phoneNumber,
        onVerificationCompleted: _onAutoVerificationCompleted,
        onCodeSent: _onCodeSent,
        onVerificationFailed: _onVerificationFailed,
        timeout: 60,
      );
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to send verification code. Please try again.';
      });
      LoggingService.error(
        'Error sending verification code: $e',
        'PhoneVerification',
      );
    }
  }

  void _onAutoVerificationCompleted(PhoneAuthCredential credential) async {
    try {
      await PhoneVerificationService.signInWithCredential(credential);
      LoggingService.auth('Auto verification completed successfully');

      await _handleSuccessfulVerification();
    } catch (e) {
      setState(() {
        _errorMessage = 'Verification failed. Please try again.';
      });
      LoggingService.error('Auto verification failed: $e', 'PhoneVerification');
    }
  }

  void _onCodeSent(String verificationId, int? resendToken) {
    setState(() {
      _verificationId = verificationId;
      _isLoading = false;
    });
    LoggingService.auth('Verification code sent successfully');
  }

  void _onVerificationFailed(FirebaseAuthException e) {
    setState(() {
      _isLoading = false;
      _errorMessage = _getErrorMessage(e);
    });
    LoggingService.error(
      'Phone verification failed: ${e.message}',
      'PhoneVerification',
    );
  }

  String _getErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-phone-number':
        return 'The phone number is not valid.';
      case 'too-many-requests':
        return 'Too many requests. Please try again later.';
      case 'quota-exceeded':
        return 'SMS quota exceeded. Please try again later.';
      default:
        return 'Verification failed. Please try again.';
    }
  }

  Future<void> _verifyCode() async {
    final code = _codeController.text.trim();
    if (code.length != 6) {
      setState(() {
        _errorMessage = 'Please enter a 6-digit verification code.';
      });
      return;
    }

    if (_verificationId == null) {
      setState(() {
        _errorMessage =
            'Verification ID not available. Please request a new code.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final credential = PhoneVerificationService.createCredential(
        verificationId: _verificationId!,
        smsCode: code,
      );

      await PhoneVerificationService.signInWithCredential(credential);
      LoggingService.auth('Manual verification completed successfully');

      await _handleSuccessfulVerification();
    } on FirebaseAuthException catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = _getErrorMessage(e);
      });
      LoggingService.error(
        'Manual verification failed: ${e.message}',
        'PhoneVerification',
      );
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Verification failed. Please try again.';
      });
      LoggingService.error(
        'Unexpected error during verification: $e',
        'PhoneVerification',
      );
    }
  }

  Future<void> _resendCode() async {
    setState(() {
      _isResending = true;
      _errorMessage = null;
    });

    try {
      await PhoneVerificationService.verifyPhoneNumber(
        phoneNumber: widget.phoneNumber,
        onVerificationCompleted: _onAutoVerificationCompleted,
        onCodeSent: (verificationId, resendToken) {
          _onCodeSent(verificationId, resendToken);
          _startCountdown();
        },
        onVerificationFailed: _onVerificationFailed,
        timeout: 60,
      );
    } catch (e) {
      setState(() {
        _isResending = false;
        _errorMessage = 'Failed to resend code. Please try again.';
      });
      LoggingService.error(
        'Error resending verification code: $e',
        'PhoneVerification',
      );
    } finally {
      setState(() {
        _isResending = false;
      });
    }
  }

  Future<void> _handleSuccessfulVerification() async {
    try {
      // Check if current authenticated user already has a profile
      final hasProfile = await UserService.doesCurrentUserHaveProfile();
      
      if (hasProfile) {
        // User already has profile - treat as login
        LoggingService.auth('User already has profile - treating as login');
        
        if (mounted) {
          _showExistingUserMessage();
        }
      } else {
        // User is new - continue with registration
        LoggingService.auth('User is new - continuing with registration');
        
        if (mounted) {
          if (widget.onSuccess != null) {
            widget.onSuccess!();
          } else {
            Navigator.of(context).pop(true);
          }
        }
      }
    } catch (e) {
      LoggingService.error('Error checking user profile: $e', 'PhoneVerification');
      
      // On error, continue with registration flow
      if (mounted) {
        if (widget.onSuccess != null) {
          widget.onSuccess!();
        } else {
          Navigator.of(context).pop(true);
        }
      }
    }
  }

  void _showExistingUserMessage() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green),
              SizedBox(width: 8),
              Text('Welcome Back!'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your phone number ${USPhoneNumberUtils.formatForDisplay(widget.phoneNumber)} is already registered with StoryShare.',
              ),
              const SizedBox(height: 16),
              const Text(
                'You have been successfully signed in to your existing account.',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (context) => const VoiceRecorderPage()),
                  (route) => false,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Continue to App'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final isSmallScreen = screenHeight < 700;

    return Scaffold(
      appBar: AppBar(
        title: const Text('StoryShare'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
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
        child: SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                children: [
                  SizedBox(height: isSmallScreen ? 20 : 40),

                  // App Icon
                  Container(
                    width: isSmallScreen ? 100 : 120,
                    height: isSmallScreen ? 100 : 120,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(25),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 15,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(25),
                      child: Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                          ),
                        ),
                        child: Image.asset(
                          'assets/icons/singer.png',
                          width: isSmallScreen ? 56 : 64,
                          height: isSmallScreen ? 56 : 64,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Title
                  Text(
                    'Verify Your Phone',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 16),

                  // Subtitle
                  Text(
                    'We\'ve sent a 6-digit verification code to',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 8),

                  // Phone number
                  Text(
                    USPhoneNumberUtils.formatForDisplay(
                      widget.displayPhoneNumber,
                    ),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 40),

                  // Verification Code Input
                  TextField(
                    controller: _codeController,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    maxLength: 6,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      letterSpacing: 8,
                      fontWeight: FontWeight.bold,
                    ),
                    decoration: InputDecoration(
                      hintText: '000000',
                      hintStyle: TextStyle(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.3),
                        letterSpacing: 8,
                      ),
                      counterText: '',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: Theme.of(context).colorScheme.primary,
                          width: 2,
                        ),
                      ),
                    ),
                    onChanged: (value) {
                      if (_errorMessage != null) {
                        setState(() {
                          _errorMessage = null;
                        });
                      }

                      // Auto-submit when 6 digits are entered
                      if (value.length == 6) {
                        _verifyCode();
                      }
                    },
                  ),

                  const SizedBox(height: 20),

                  // Error Message
                  if (_errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.red.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            color: Colors.red,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: TextStyle(color: Colors.red.shade700),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // Verify Button
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _verifyCode,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Colors.white,
                        elevation: 4,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.verified_user, size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  'Verify Code',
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

                  const SizedBox(height: 24),

                  // Resend Code Section
                  if (_canResend) ...[
                    TextButton(
                      onPressed: _isResending ? null : _resendCode,
                      child: _isResending
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Theme.of(context).colorScheme.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Text('Resending...'),
                              ],
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.refresh, size: 18),
                                const SizedBox(width: 4),
                                const Text('Resend Code'),
                              ],
                            ),
                    ),
                  ] else ...[
                    Text(
                      'Resend code in ${_secondsRemaining}s',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
