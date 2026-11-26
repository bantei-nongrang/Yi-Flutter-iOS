import 'dart:async';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:yi_app/Services/auth_api_service.dart';
import 'package:yi_app/Services/auth_request_context_service.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/notification_service.dart';
import 'package:yi_app/UI/Widgets/Atoms/custom_button.dart';
import 'package:yi_app/UI/Widgets/Atoms/custom_text_field.dart';
import 'package:yi_app/app_colors.dart';
import 'package:yi_app/phone_auth_messages.dart';

class LoginwithMobileWidget extends StatefulWidget {
  const LoginwithMobileWidget({
    super.key,
  });

  @override
  State<LoginwithMobileWidget> createState() => _LoginwithMobileWidgetState();
}

class _LoginwithMobileWidgetState extends State<LoginwithMobileWidget> {
  late TextEditingController _textEditingController;
  final AuthApiService _authApiService = AuthApiService();
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();
  bool _isSendingOtp = false;

  @override
  void initState() {
    super.initState();
    _textEditingController = TextEditingController();
  }

  @override
  void dispose() {
    super.dispose();
    _textEditingController.dispose();
  }

  Future<void> _authorizeWithPhoneNumber(BuildContext context) async {
    FocusScope.of(context).unfocus();

    final phoneNumber = _textEditingController.text.trim();
    if (phoneNumber.length != 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid phone number')),
      );
      return;
    }

    setState(() {
      _isSendingOtp = true;
    });

    Timer? requestTimer;
    void stopSendingOtp() {
      requestTimer?.cancel();
      if (mounted) {
        setState(() {
          _isSendingOtp = false;
        });
      }
    }

    requestTimer = Timer(const Duration(seconds: 30), () {
      debugPrint('Firebase OTP request watchdog timeout');
      stopSendingOtp();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Phone verification is taking too long. Check Firebase phone-auth setup and try again.',
          ),
        ),
      );
    });

    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: '+91$phoneNumber',
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) async {
          debugPrint('[Firebase Phone Auth] verificationCompleted');

          try {
            final userCredential =
                await FirebaseAuth.instance.signInWithCredential(credential);

            if (!context.mounted) return;
            await _continueAfterFirebaseLogin(
              context: context,
              user: userCredential.user,
              phoneNumber: phoneNumber,
            );
          } on FirebaseAuthException catch (exception) {
            debugPrint(
              'Firebase OTP auto sign-in failed: ${exception.code} - ${exception.message}',
            );
            if (!context.mounted) return;
            stopSendingOtp();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(exception.message ?? 'Auto verification failed'),
              ),
            );
          } on DioException catch (exception) {
            debugPrint('Laravel auto login failed: ${exception.message}');
            if (!context.mounted) return;
            stopSendingOtp();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  exception.response?.data?['message']?.toString() ??
                      'Failed to log in. Please try again.',
                ),
              ),
            );
          } on StateError catch (exception) {
            debugPrint('Auth metadata lookup failed: $exception');
            if (!context.mounted) return;
            stopSendingOtp();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(exception.message),
              ),
            );
          }
        },
        verificationFailed: (FirebaseAuthException exception) {
          debugPrint(
            '[Firebase Phone Auth] verificationFailed: ${exception.code} - ${exception.message}',
          );
          if (!context.mounted) return;
          stopSendingOtp();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                phoneVerificationFailureMessage(exception),
              ),
            ),
          );
        },
        codeSent: (String verificationId, int? resendToken) {
          debugPrint('[Firebase Phone Auth] codeSent');
          if (!context.mounted) return;
          stopSendingOtp();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(verificationCodeSentMessage(phoneNumber)),
            ),
          );
          Navigator.of(context).popAndPushNamed(
            '/otp/verify',
            arguments: {
              'phoneNumber': phoneNumber,
              'verificationId': verificationId,
              'resendToken': resendToken,
            },
          );
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          debugPrint('[Firebase Phone Auth] codeAutoRetrievalTimeout');
          if (!context.mounted) return;
          stopSendingOtp();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('OTP request timed out. Please try again.'),
            ),
          );
        },
      );
    } on FirebaseException catch (exception) {
      if (!context.mounted) return;
      stopSendingOtp();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            exception.message ??
                'Firebase is not configured (${exception.code})',
          ),
        ),
      );
    } catch (exception) {
      debugPrint('Firebase OTP unexpected error: $exception');
      if (!context.mounted) return;
      stopSendingOtp();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to send OTP. Please try again.'),
        ),
      );
    }
  }

  Future<void> _continueAfterFirebaseLogin({
    required BuildContext context,
    required User? user,
    required String phoneNumber,
  }) async {
    if (user == null) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'Please verify your phone number again',
      );
    }

    final idToken = await user.getIdToken();
    if (idToken == null || idToken.isEmpty) {
      throw FirebaseAuthException(
        code: 'missing-id-token',
        message: 'Failed to create Firebase token',
      );
    }
    final name = user.displayName?.trim() ?? '';

    try {
      final authRequestContext = await AuthRequestContextService().build();
      final response = await _authApiService.loginUser(
        idToken: idToken,
        name: name,
        phone: phoneNumber,
        deviceId: authRequestContext.deviceId,
        fcmToken: authRequestContext.fcmToken,
        deviceType: authRequestContext.deviceType,
      );
      debugPrint('Laravel auto login status: ${response.statusCode}');
      debugPrint('Laravel auto login response: ${response.data}');

      final sanctumToken = _authApiService.extractSanctumToken(response.data);
      final needsName = _authApiService.responseNeedsName(response.data);
      debugPrint('Auto login response needs name: $needsName');

      if (sanctumToken != null && sanctumToken.isNotEmpty && !needsName) {
        await _authTokenStorage.saveSanctumToken(sanctumToken);
        await NotificationService.instance.syncAuthenticatedSession(
          sanctumToken: sanctumToken,
          userData: _authApiService.extractUserData(response.data),
        );
        if (authRequestContext.fcmToken != null &&
            authRequestContext.fcmToken!.isNotEmpty) {
          await FirebaseMessaging.instance.subscribeToTopic('customers');
        }

        if (!context.mounted) return;
        Navigator.of(context).pushNamedAndRemoveUntil(
          '/home',
          (route) => false,
        );
        return;
      }
    } on DioException catch (exception) {
      debugPrint('Laravel auto login failed type: ${exception.type}');
      debugPrint('Laravel auto login failed message: ${exception.message}');
      debugPrint(
        'Laravel auto login failed status: ${exception.response?.statusCode}',
      );
      debugPrint(
          'Laravel auto login failed response: ${exception.response?.data}');
      if (!_authApiService.exceptionNeedsName(exception)) {
        rethrow;
      }
    } on StateError catch (exception) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(exception.message),
        ),
      );
    }

    if (!context.mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(
      '/profile/name',
      (route) => false,
      arguments: {
        'phoneNumber': phoneNumber,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: MediaQuery.of(context).viewInsets,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 16,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(18.0),
                topRight: Radius.circular(18.0),
              ),
            ),
            child: Center(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Log in or Sign up',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(
                    height: 10,
                  ),
                  customTextField(
                    isPhoneNumberField: true,
                    textEditingController: _textEditingController,
                    prefix: "+91  ",
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return "Please enter a valid phone number";
                      }
                      if (value.length != 10) {
                        return "Please enter a valid phone number";
                      }
                      return null;
                    },
                  ),
                  const SizedBox(
                    height: 10,
                  ),
                  customTextButton(
                    context,
                    callback: () async {
                      if (_isSendingOtp) return;
                      await _authorizeWithPhoneNumber(context);
                    },
                    title: _isSendingOtp ? "Sending..." : "Continue",
                    padding: const EdgeInsets.symmetric(
                      horizontal: 110,
                      vertical: 8,
                    ),
                    color: AppColors.primaryGreenColor,
                  ),
                  const SizedBox(
                    height: 10,
                  ),
                  const Text(
                    'By continuing, you agree to our terms of service and privacy policy',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  )
                ],
              ),
            ),
          ),
        ));
  }
}
