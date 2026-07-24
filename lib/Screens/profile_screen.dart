import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:yi_app/Services/auth_api_service.dart';
import 'package:yi_app/Services/auth_token_storage.dart';

import 'package:yi_app/constants.dart';
import '../UI/Widgets/Atoms/list_tile.dart';
import '../UI/Widgets/Organisms/cupertino_logout_dialog.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final AuthApiService _authApiService = AuthApiService();
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();

  bool _isLoadingProfile = true;
  bool _isUpdatingProfile = false;
  String _userName = '';
  String _userPhone = '';
  String _userEmail = '';

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final sanctumToken = await _authTokenStorage.readSanctumToken();
      debugPrint(
        'Profile token found: ${sanctumToken != null && sanctumToken.isNotEmpty}',
      );

      if (sanctumToken == null || sanctumToken.isEmpty) {
        if (!mounted) return;
        setState(() {
          _isLoadingProfile = false;
        });
        return;
      }

      final response = await _authApiService.profile(
        sanctumToken: sanctumToken,
      );
      final responseData = response.data;
      debugPrint('Profile status: ${response.statusCode}');
      debugPrint('Profile response: $responseData');

      final user = responseData is Map ? responseData['user'] : null;
      debugPrint('Profile user: $user');

      if (user is Map) {
        final name = user['name']?.toString().trim();
        final phone = user['phone']?.toString() ??
            user['phone_number']?.toString() ??
            user['mobile']?.toString() ??
            user['phoneNumber']?.toString();
        final email = user['email']?.toString();

        debugPrint('Profile parsed name: $name');
        debugPrint('Profile parsed phone: $phone');
        debugPrint('Profile parsed email: $email');

        if (!mounted) return;
        setState(() {
          _userName = name == null || name.isEmpty ? '' : name;
          _userPhone = phone?.trim() ?? '';
          _userEmail = email?.trim() ?? '';
          _isLoadingProfile = false;
        });
        return;
      }

      debugPrint('Profile response did not contain a user object');
      if (!mounted) return;
      setState(() {
        _isLoadingProfile = false;
      });
    } on DioException catch (exception) {
      debugPrint('Profile fetch failed: ${exception.message}');
      debugPrint('Profile error status: ${exception.response?.statusCode}');
      debugPrint('Profile error response: ${exception.response?.data}');

      if (exception.response?.statusCode == 401) {
        await _authTokenStorage.deleteSanctumToken();
      }

      if (!mounted) return;
      setState(() {
        _isLoadingProfile = false;
      });
    } catch (exception) {
      debugPrint('Profile fetch failed: $exception');

      if (!mounted) return;
      setState(() {
        _isLoadingProfile = false;
      });
    }
  }

  Future<void> _showEditProfileDialog() async {
    final updatedProfile = await showDialog<_ProfileEditResult>(
      context: context,
      builder: (_) => _EditProfileDialog(
        initialName: _userName,
        initialEmail: _userEmail,
      ),
    );

    if (updatedProfile == null) return;

    final nameChanged = updatedProfile.name != _userName;
    final emailChanged = updatedProfile.email != _userEmail;
    if (!nameChanged && !emailChanged) return;

    await _saveProfile(
      name: updatedProfile.name,
      email: updatedProfile.email,
    );
  }

  Future<void> _saveProfile({
    required String name,
    required String email,
  }) async {
    final oldName = _userName;
    final oldEmail = _userEmail;
    _setProfile(name: name, email: email);
    setState(() {
      _isUpdatingProfile = true;
    });

    try {
      final sanctumToken = await _authTokenStorage.readSanctumToken();
      if (sanctumToken == null || sanctumToken.isEmpty) {
        _setProfile(name: oldName, email: oldEmail);
        _showMessage('Please login again to update profile.');
        return;
      }

      await _authApiService.updateProfile(
        sanctumToken: sanctumToken,
        name: name,
        email: email,
      );

      _showMessage('Profile updated.');
    } on DioException catch (exception) {
      debugPrint('Profile update failed type: ${exception.type}');
      debugPrint('Profile update failed message: ${exception.message}');
      debugPrint(
        'Profile update failed status: ${exception.response?.statusCode}',
      );
      debugPrint('Profile update failed response: ${exception.response?.data}');

      if (exception.response == null) {
        _showMessage('Profile updated. Server response was slow.');
      } else {
        _setProfile(name: oldName, email: oldEmail);
        _showMessage('Could not update profile.');
      }
    } catch (exception) {
      debugPrint('Profile update failed: $exception');
      _setProfile(name: oldName, email: oldEmail);
      _showMessage('Could not update profile.');
    } finally {
      if (mounted) {
        setState(() {
          _isUpdatingProfile = false;
        });
      }
    }
  }

  void _setProfile({
    required String name,
    required String email,
  }) {
    if (!mounted) return;
    setState(() {
      _userName = name;
      _userEmail = email;
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leadingWidth: 25,
        automaticallyImplyLeading: true,
        title: const Text('Profile'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'My Account',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _isLoadingProfile
                  ? 'Loading...'
                  : (_userName.isEmpty ? 'User' : _userName),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (_userPhone.isNotEmpty)
              Text(
                _userPhone,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w300,
                ),
              ),
            if (_userEmail.isNotEmpty)
              Text(
                _userEmail,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w300,
                ),
              ),
            Container(
              decoration: const BoxDecoration(
                color: Color.fromARGB(255, 216, 237, 255),
                borderRadius: BorderRadius.all(Radius.circular(10)),
              ),
              padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 15),
              margin: const EdgeInsets.symmetric(vertical: 15),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  buildIconWithLabel(assetName: kSvgIcons[0], title: 'Wallet'),
                  buildIconWithLabel(assetName: kSvgIcons[1], title: 'Support'),
                  buildIconWithLabel(
                      assetName: kSvgIcons[2], title: 'Payments'),
                ],
              ),
            ),

            // User Information
            const Text(
              'YOUR INFORMATION',
              style: TextStyle(
                color: Colors.grey,
                fontWeight: FontWeight.w400,
              ),
            ),
            customListTile(
              icon: Icons.person_outline,
              title: _isUpdatingProfile ? 'Saving Profile...' : 'Edit Profile',
              callback: _isLoadingProfile || _isUpdatingProfile
                  ? () {}
                  : _showEditProfileDialog,
            ),
            customListTile(
              icon: Icons.inventory_2_outlined,
              title: 'My Orders',
              callback: () {
                Navigator.of(context).pushNamed('/orders');
              },
            ),
            customListTile(
              icon: Icons.inventory_2_outlined,
              title: 'Address Book',
              callback: () {
                Navigator.of(context).pushNamed('/user/address');
              },
            ),
            const SizedBox(
              height: 10,
            ),
            const Text(
              'OTHERS',
              style: TextStyle(
                color: Colors.grey,
                fontWeight: FontWeight.w400,
              ),
            ),
            customListTile(
              icon: Icons.share,
              title: 'Share the app',
              callback: () {
                Share.share(
                  'YÏ app',
                  subject: "YÏ Grocery App",
                );
              },
            ),
            customListTile(
              icon: Icons.info_outline,
              title: 'About Us',
              callback: () {
                Navigator.of(context).pushNamed('/app/about');
              },
            ),
            customListTile(
              icon: Icons.logout,
              title: 'Log out',
              callback: () {
                showCupertinoDialog(
                  context: context,
                  builder: ((context1) => const CupertinoLogoutDialog()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget buildIconWithLabel({@required assetName, @required String? title}) {
    return Column(
      children: [
        SizedBox(
          height: 30,
          child: Image.network(assetName),
        ),
        const SizedBox(
          height: 10,
        ),
        Text(
          title!,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w300,
          ),
        ),
      ],
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({
    required this.initialName,
    required this.initialEmail,
  });

  final String initialName;
  final String initialEmail;

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      _ProfileEditResult(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 24,
      ),
      title: const Text('Edit Profile'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Name is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email (optional)',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final email = value?.trim() ?? '';
                  if (email.isEmpty) return null;

                  final isValidEmail = RegExp(
                    r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                  ).hasMatch(email);
                  if (!isValidEmail) {
                    return 'Enter a valid email';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _ProfileEditResult {
  const _ProfileEditResult({
    required this.name,
    required this.email,
  });

  final String name;
  final String email;
}
