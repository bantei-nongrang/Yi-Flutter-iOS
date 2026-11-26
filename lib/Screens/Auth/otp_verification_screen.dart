import 'dart:async';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:yi_app/Services/auth_api_service.dart';
import 'package:yi_app/Services/auth_request_context_service.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/notification_service.dart';
import 'package:yi_app/UI/Widgets/Atoms/custom_text_field.dart';
import 'package:yi_app/app_colors.dart';
import 'package:yi_app/phone_auth_messages.dart';

class OTPVerificationScreen extends StatefulWidget {
  const OTPVerificationScreen({super.key, this.data});

  final dynamic data;

  @override
  State<OTPVerificationScreen> createState() => _OTPVerificationScreenState();
}

class _OTPVerificationScreenState extends State<OTPVerificationScreen> {
  late TextEditingController _otpController;
  late String _verificationId;
  int? _resendToken;
  int _secondsRemaining = 30;
  late Timer _timer;
  final AuthApiService _authApiService = AuthApiService();
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();
  bool _isVerifyingOtp = false;
  bool _isResendingOtp = false;

  @override
  void initState() {
    super.initState();
    _otpController = TextEditingController();
    _verificationId = widget.data['verificationId'];
    _resendToken = widget.data['resendToken'];
    _startTimer();
  }

  Future<void> _verifyOTP(BuildContext context, String value) async {
    final smsCode = value.trim();
    if (smsCode.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid OTP')),
      );
      return;
    }

    setState(() {
      _isVerifyingOtp = true;
    });

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: _verificationId,
        smsCode: smsCode,
      );

      final userCredential =
          await FirebaseAuth.instance.signInWithCredential(credential);

      if (!mounted) return;
      await _continueAfterFirebaseLogin(
        user: userCredential.user,
        phoneNumber: widget.data['phoneNumber'].toString(),
      );
    } on FirebaseAuthException catch (exception) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(exception.message ?? 'Invalid OTP'),
        ),
      );
    } on DioException catch (exception) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            exception.response?.data?['message']?.toString() ??
                'Failed to log in. Please try again.',
          ),
        ),
      );
    } on StateError catch (exception) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(exception.message),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isVerifyingOtp = false;
        });
      }
    }
  }

  void _startTimer() {
    const oneSec = Duration(seconds: 1);
    _timer = Timer.periodic(
      oneSec,
      (Timer timer) {
        if (_secondsRemaining == 1) {
          timer.cancel();
          setState(() {});
        } else {
          setState(() {
            _secondsRemaining--;
          });
        }
      },
    );
  }

  Future<void> _resendOTP() async {
    if (_isResendingOtp) return;

    setState(() {
      _isResendingOtp = true;
    });

    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: '+91${widget.data['phoneNumber']}',
        forceResendingToken: _resendToken,
        verificationCompleted: (PhoneAuthCredential credential) async {
          debugPrint('[Firebase Phone Auth] verificationCompleted (resend)');
          final userCredential =
              await FirebaseAuth.instance.signInWithCredential(credential);

          if (!mounted) return;
          await _continueAfterFirebaseLogin(
            user: userCredential.user,
            phoneNumber: widget.data['phoneNumber'].toString(),
          );
        },
        verificationFailed: (FirebaseAuthException exception) {
          debugPrint(
            '[Firebase Phone Auth] verificationFailed (resend): ${exception.code} - ${exception.message}',
          );
          if (!mounted) return;
          setState(() {
            _isResendingOtp = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(phoneVerificationFailureMessage(exception)),
            ),
          );
        },
        codeSent: (String verificationId, int? resendToken) {
          debugPrint('[Firebase Phone Auth] codeSent (resend)');
          if (!mounted) return;
          setState(() {
            _verificationId = verificationId;
            _resendToken = resendToken;
            _isResendingOtp = false;
            _secondsRemaining = 30;
          });
          if (_timer.isActive) {
            _timer.cancel();
          }
          _startTimer();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                verificationCodeSentMessage(
                    widget.data['phoneNumber'].toString()),
              ),
            ),
          );
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          debugPrint('[Firebase Phone Auth] codeAutoRetrievalTimeout (resend)');
          _verificationId = verificationId;
        },
      );
    } on FirebaseException catch (exception) {
      if (!mounted) return;
      setState(() {
        _isResendingOtp = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(exception.message ?? 'Firebase is not configured'),
        ),
      );
    }
  }

  Future<void> _continueAfterFirebaseLogin({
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
      debugPrint('Laravel OTP login status: ${response.statusCode}');
      debugPrint('Laravel OTP login response: ${response.data}');

      final sanctumToken = _authApiService.extractSanctumToken(response.data);
      final needsName = _authApiService.responseNeedsName(response.data);
      debugPrint('OTP login response needs name: $needsName');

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

        if (!mounted) return;
        Navigator.of(context).pushNamedAndRemoveUntil(
          '/home',
          (route) => false,
        );
        return;
      }
    } on DioException catch (exception) {
      debugPrint('Laravel OTP login failed type: ${exception.type}');
      debugPrint('Laravel OTP login failed message: ${exception.message}');
      debugPrint(
          'Laravel OTP login failed status: ${exception.response?.statusCode}');
      debugPrint(
          'Laravel OTP login failed response: ${exception.response?.data}');
      if (!_authApiService.exceptionNeedsName(exception)) {
        rethrow;
      }
    } on StateError catch (exception) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(exception.message),
        ),
      );
    }

    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(
      '/profile/name',
      (route) => false,
      arguments: {
        'phoneNumber': phoneNumber,
      },
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    _otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('OTP verification'),
      ),
      body: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 16,
            ),
            child: Center(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    verificationCodeSentMessage(
                        widget.data['phoneNumber'].toString()),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(
                    height: 10,
                  ),
                  const Text("Enter the code below to verify your account"),
                  const SizedBox(
                    height: 10,
                  ),
                  customTextField(
                    hintText: "Please enter OTP",
                    isPhoneNumberField: true,
                    maxLength: 6,
                    textEditingController: _otpController,
                    onFieldSubmitted: (value) {
                      _verifyOTP(context, value ?? '');
                      return null;
                    },
                  ),
                  const SizedBox(
                    height: 10,
                  ),
                  _timer.isActive
                      ? Text(
                          'Resend OTP in $_secondsRemaining',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      : Container(),
                  _timer.isActive == false
                      ? TextButton(
                          onPressed: _isResendingOtp ? null : _resendOTP,
                          child: Text(
                            _isResendingOtp ? "Resending..." : "Resend OTP",
                            style: const TextStyle(
                              color: AppColors.primaryGreenColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        )
                      : Container(),
                  const SizedBox(
                    height: 10,
                  ),
                  ElevatedButton(
                    onPressed: _isVerifyingOtp
                        ? null
                        : () => _verifyOTP(context, _otpController.text),
                    style: TextButton.styleFrom(
                      backgroundColor: AppColors.primaryGreenColor,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppColors.primaryGreenColor,
                      disabledForegroundColor: Colors.white,
                    ),
                    child:
                        Text(_isVerifyingOtp ? 'Verifying...' : 'Verify OTP'),
                  )
                ],
              ),
            ),
          )),
    );
  }
}
