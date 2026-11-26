import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:yi_app/Services/auth_api_service.dart';
import 'package:yi_app/Services/auth_request_context_service.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/notification_service.dart';
import 'package:yi_app/app_colors.dart';

class NameEntryScreen extends StatefulWidget {
  const NameEntryScreen({super.key, this.data});

  final dynamic data;

  @override
  State<NameEntryScreen> createState() => _NameEntryScreenState();
}

class _NameEntryScreenState extends State<NameEntryScreen> {
  final TextEditingController _nameController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final AuthApiService _authApiService = AuthApiService();
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();
  bool _isSaving = false;

  String get _phoneNumber {
    final data = widget.data;
    if (data is Map && data['phoneNumber'] != null) {
      return data['phoneNumber'].toString();
    }

    return FirebaseAuth.instance.currentUser?.phoneNumber ?? '';
  }

  Future<void> _continueToHome() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isSaving = true;
    });

    final name = _nameController.text.trim();

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw FirebaseAuthException(
          code: 'user-not-found',
          message: 'Please verify your phone number again',
        );
      }

      await user.updateDisplayName(name);

      final idToken = await user.getIdToken();
      if (idToken == null || idToken.isEmpty) {
        throw FirebaseAuthException(
          code: 'missing-id-token',
          message: 'Failed to create Firebase token',
        );
      }

      debugPrint('Firebase ID token: $idToken');

      final authRequestContext = await AuthRequestContextService().build();
      final response = await _authApiService.registerUser(
        name: name,
        idToken: idToken,
        phone: _phoneNumber,
        deviceId: authRequestContext.deviceId,
        fcmToken: authRequestContext.fcmToken,
        deviceType: authRequestContext.deviceType,
      );

      debugPrint('Login Response: ${response.data}');

      final sanctumToken = _authApiService.extractSanctumToken(response.data);
      if (sanctumToken == null || sanctumToken.isEmpty) {
        throw StateError('Laravel response did not include a Sanctum token');
      }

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
        arguments: {
          'name': name,
          'phoneNumber': _phoneNumber,
          'firebaseUid': user.uid,
        },
      );
    } on FirebaseAuthException catch (exception) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(exception.message ?? 'Failed to save your name'),
        ),
      );
    } on DioException catch (exception) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            exception.response?.data?['message']?.toString() ??
                'Failed to register your account',
          ),
        ),
      );
    } on StateError catch (exception) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(exception.message),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.white,
        statusBarIconBrightness: Brightness.dark,
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 30),
                const Text(
                  'Tell us your name',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'This helps us personalize your orders and account.',
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _nameController,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  maxLength: 40,
                  decoration: const InputDecoration(
                    counterText: '',
                    hintText: 'Enter your name',
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey, width: 1.0),
                      borderRadius: BorderRadius.all(Radius.circular(8.0)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(
                        color: AppColors.primaryGreenColor,
                        width: 1.0,
                      ),
                      borderRadius: BorderRadius.all(Radius.circular(8.0)),
                    ),
                    errorBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.redAccent),
                      borderRadius: BorderRadius.all(Radius.circular(8.0)),
                    ),
                    focusedErrorBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.redAccent),
                      borderRadius: BorderRadius.all(Radius.circular(8.0)),
                    ),
                  ),
                  validator: (value) {
                    final name = value?.trim() ?? '';
                    if (name.length < 2) {
                      return 'Please enter your name';
                    }
                    return null;
                  },
                  onFieldSubmitted: (_) => _continueToHome(),
                ),
                const Spacer(),
                ElevatedButton(
                  onPressed: _isSaving ? null : _continueToHome,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGreenColor,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.primaryGreenColor,
                    disabledForegroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(Radius.circular(10.0)),
                    ),
                  ),
                  child: Text(_isSaving ? 'Saving...' : 'Continue'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
