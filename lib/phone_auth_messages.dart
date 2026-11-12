import 'package:firebase_auth/firebase_auth.dart';

String verificationCodeSentMessage(String phoneNumber) {
  final digits = phoneNumber.replaceAll(RegExp(r'\D'), '');
  final visibleCount = digits.length >= 4 ? 4 : 0;
  final masked = '${'*' * (digits.length - visibleCount)}'
      '${digits.substring(digits.length - visibleCount)}';
  return 'Verification code sent to +91 $masked';
}

String phoneVerificationFailureMessage(FirebaseAuthException exception) {
  final message = exception.message?.trim();
  return message != null && message.isNotEmpty
      ? 'Phone verification failed: $message'
      : 'Phone verification failed (${exception.code}). Please try again.';
}
