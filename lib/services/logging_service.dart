import 'package:flutter/foundation.dart';

/// Centralized logging service for the StoryShare app
/// Provides structured logging with different levels and conditional output
class LoggingService {
  static const String _appName = 'StoryShare';

  /// Log levels
  static const String _debug = 'DEBUG';
  static const String _info = 'INFO';
  static const String _warning = 'WARNING';
  static const String _error = 'ERROR';

  /// Whether to enable logging (only in debug mode)
  static bool get _isLoggingEnabled => kDebugMode;

  /// Format a log message with timestamp and level
  static String _formatMessage(
    String level,
    String message, [
    String? context,
  ]) {
    final timestamp = DateTime.now().toIso8601String();
    final contextPrefix = context != null ? '[$context] ' : '';
    return '$timestamp [$_appName] [$level] $contextPrefix$message';
  }

  /// Debug level logging - most verbose, for development only
  static void debug(String message, [String? context]) {
    if (_isLoggingEnabled) {
      debugPrint(_formatMessage(_debug, message, context));
    }
  }

  /// Info level logging - general information
  static void info(String message, [String? context]) {
    if (_isLoggingEnabled) {
      debugPrint(_formatMessage(_info, message, context));
    }
  }

  /// Warning level logging - potential issues
  static void warning(String message, [String? context]) {
    if (_isLoggingEnabled) {
      debugPrint(_formatMessage(_warning, message, context));
    }
  }

  /// Error level logging - actual errors and exceptions
  static void error(String message, [String? context]) {
    if (_isLoggingEnabled) {
      debugPrint(_formatMessage(_error, message, context));
    }
  }

  /// Trace level logging - for detailed debugging
  static void trace(String message, [String? context]) {
    if (_isLoggingEnabled) {
      debugPrint(_formatMessage(_debug, message, context));
    }
  }

  /// Log with user context - useful for tracking user-specific operations
  static void infoWithUserContext(String message, [String? userId]) {
    final userContext = userId != null ? 'User:$userId' : 'Anonymous';
    info(message, userContext);
  }

  /// Log errors with user context
  static void errorWithUserContext(String message, [String? userId]) {
    final userContext = userId != null ? 'User:$userId' : 'Anonymous';
    error(message, userContext);
  }

  /// Log Firebase operations
  static void firebase(String message) {
    debug(message, 'Firebase');
  }

  /// Log authentication operations
  static void auth(String message) {
    debug(message, 'Auth');
  }

  /// Log phone verification operations
  static void phoneVerification(String message) {
    debug(message, 'PhoneVerification');
  }
}
