import 'package:dio/dio.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:yi_app/Services/auth_api_service.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/app_colors.dart';

import '../UI/Widgets/Organisms/cupertino_logout_dialog.dart';
import '../UI/Widgets/Organisms/delete_account_sheet.dart';
import 'package:provider/provider.dart';
import '../Providers/cart_provider.dart';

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

  void _showDeleteAccountSheet() {
    final cart = context.read<CartProvider>();
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => DeleteAccountSheet(
        authApiService: _authApiService,
        tokenStorage: _authTokenStorage,
        cart: cart,
      ),
    );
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
    return _buildModernProfile(context);
  }

    /* Legacy profile layout retained below for reference.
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
            const SizedBox(height: 12),
            _ProfileAccountHeader(
              isLoading: _isLoadingProfile,
              name: _userName,
              phone: _userPhone,
            ),
            const SizedBox(height: 18),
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
              icon: Icons.lightbulb_outline,
              title: 'Suggestion Box',
              callback: () {
                Navigator.of(context).pushNamed('/suggestion-box');
              },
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
              icon: Icons.description_outlined,
              title: 'Terms and Conditions',
              callback: () {
                Navigator.of(context).pushNamed('/app/terms');
              },
            ),
            customListTile(
              icon: Icons.quiz_outlined,
              title: 'FAQ',
              callback: () {
                Navigator.of(context).pushNamed('/app/faq');
              },
            ),
            customListTile(
              icon: Icons.assignment_return_outlined,
              title: 'Return Policy',
              callback: () {
                Navigator.of(context).pushNamed('/app/return-policy');
              },
            ),
            customListTile(
              icon: Icons.support_agent_outlined,
              title: 'Help & Support',
              callback: () {
                Navigator.of(context).pushNamed('/app/help-support');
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
    */
  Widget _buildModernProfile(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.greyWhiteColor,
      appBar: AppBar(
        backgroundColor: AppColors.greyWhiteColor,
        surfaceTintColor: AppColors.greyWhiteColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        leadingWidth: 25,
        title: const Text('Profile'),
      ),
      body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'My Account',
                  style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                _ModernProfileHeader(
                  isLoading: _isLoadingProfile,
                  name: _userName,
                  phone: _userPhone,
                  onEdit: _isLoadingProfile || _isUpdatingProfile
                      ? null
                      : _showEditProfileDialog,
                ),
                const SizedBox(height: 24),
                _ProfileSection(
                  title: 'YOUR INFORMATION',
                  children: [
                    _ProfileMenuRow(
                      icon: Icons.person_outline_rounded,
                      title: _isUpdatingProfile
                          ? 'Saving Profile...'
                          : 'Edit Profile',
                      subtitle: 'Update your name and email',
                      onTap: _isLoadingProfile || _isUpdatingProfile
                          ? null
                          : _showEditProfileDialog,
                    ),
                    _ProfileMenuRow(
                      icon: Icons.inventory_2_outlined,
                      title: 'My Orders',
                      subtitle: 'View and manage your orders',
                      onTap: () => Navigator.of(context).pushNamed('/orders'),
                    ),
                    _ProfileMenuRow(
                      icon: Icons.location_on_outlined,
                      title: 'Address Book',
                      subtitle: 'Manage saved delivery addresses',
                      showDivider: false,
                      onTap: () =>
                          Navigator.of(context).pushNamed('/user/address'),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                _ProfileSection(
                  title: 'OTHERS',
                  children: [
                    _ProfileMenuRow(
                      icon: Icons.lightbulb_outline_rounded,
                      title: 'Suggestion Box',
                      subtitle: 'Share an idea with us',
                      onTap: () =>
                          Navigator.of(context).pushNamed('/suggestion-box'),
                    ),
                    _ProfileMenuRow(
                      icon: Icons.ios_share_outlined,
                      title: 'Share the app',
                      subtitle: 'Invite friends to Shop Yi',
                      onTap: () =>
                          Share.share('YÃ app', subject: 'YÃ Grocery App'),
                    ),
                    _ProfileMenuRow(
                      icon: Icons.info_outline_rounded,
                      title: 'About Us',
                      subtitle: 'Learn more about Shop Yi',
                      onTap: () =>
                          Navigator.of(context).pushNamed('/app/about'),
                    ),
                    _ProfileMenuRow(
                      icon: Icons.description_outlined,
                      title: 'Terms and Conditions',
                      subtitle: 'Read our terms of service',
                      onTap: () =>
                          Navigator.of(context).pushNamed('/app/terms'),
                    ),
                    _ProfileMenuRow(
                      icon: Icons.quiz_outlined,
                      title: 'FAQ',
                      subtitle: 'Answers to common questions',
                      onTap: () => Navigator.of(context).pushNamed('/app/faq'),
                    ),
                    _ProfileMenuRow(
                      icon: Icons.privacy_tip_outlined,
                      title: 'Privacy Policy',
                      subtitle: 'How we use and protect your data',
                      onTap: () => Navigator.of(context)
                          .pushNamed('/app/privacy-policy'),
                    ),
                    _ProfileMenuRow(
                      icon: Icons.assignment_return_outlined,
                      title: 'Return Policy',
                      subtitle: 'View our return policy',
                      onTap: () =>
                          Navigator.of(context).pushNamed('/app/return-policy'),
                    ),
                    _ProfileMenuRow(
                      icon: Icons.support_agent_outlined,
                      title: 'Help & Support',
                      subtitle: 'Get help with your account',
                      onTap: () =>
                          Navigator.of(context).pushNamed('/app/help-support'),
                    ),
                    _ProfileMenuRow(
                      icon: Icons.logout_rounded,
                      title: 'Log out',
                      subtitle: 'Sign out of your account',
                      showDivider: false,
                      onTap: () => showCupertinoDialog(
                        context: context,
                        builder: (_) => const CupertinoLogoutDialog(),
                      ),
                    ),
                    _ProfileMenuRow(
                      icon: Icons.delete_outline_rounded,
                      title: 'Delete Account',
                      subtitle: 'Permanently delete your account',
                      foregroundColor: Colors.red,
                      showDivider: false,
                      onTap: _showDeleteAccountSheet,
                    ),
                  ],
                ),
              ],
            ),
          )),
    );
  }
}

class _ModernProfileHeader extends StatelessWidget {
  const _ModernProfileHeader({
    required this.isLoading,
    required this.name,
    required this.phone,
    required this.onEdit,
  });

  final bool isLoading;
  final String name;
  final String phone;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final displayName = isLoading
        ? 'Loading profile...'
        : (name.trim().isEmpty ? 'User' : name.trim());
    final displayPhone = isLoading
        ? 'Please wait'
        : (phone.trim().isEmpty ? 'Phone number unavailable' : phone.trim());

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _profileCardDecoration(),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: const Color(0xffEEF0F2),
            child: Icon(Icons.person_outline_rounded, size: 30, color: Colors.grey.shade800),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(displayPhone, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: Colors.grey.shade600, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton(
            onPressed: onEdit,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.black,
              side: BorderSide(color: Colors.grey.shade300),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: const Size(0, 34),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            child: const Text('Edit'),
          ),
        ],
      ),
    );
  }
}

class _ProfileSection extends StatelessWidget {
  const _ProfileSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 9),
          child: Text(title, style: TextStyle(fontSize: 12, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: Colors.grey.shade600)),
        ),
        Container(
          decoration: _profileCardDecoration(),
          child: Column(children: children),
        ),
      ],
    );
  }
}

class _ProfileMenuRow extends StatelessWidget {
  const _ProfileMenuRow({required this.icon, required this.title, required this.subtitle, required this.onTap, this.showDivider = true, this.foregroundColor});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool showDivider;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(color: Color(0xffF1F2F3), shape: BoxShape.circle),
                    child: Icon(icon, size: 19, color: foregroundColor ?? const Color(0xff353535)),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: foregroundColor)),
                        const SizedBox(height: 2),
                        Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right_rounded, color: Colors.grey.shade600, size: 22),
                ],
              ),
            ),
          ),
        ),
        if (showDivider) Padding(padding: const EdgeInsets.only(left: 67), child: Divider(height: 1, color: Colors.grey.shade200)),
      ],
    );
  }
}

BoxDecoration _profileCardDecoration() {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(20),
    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.035), blurRadius: 14, offset: const Offset(0, 6))],
  );
}

class _ProfileAccountHeader extends StatelessWidget {
  const _ProfileAccountHeader({
    required this.isLoading,
    required this.name,
    required this.phone,
  });

  final bool isLoading;
  final String name;
  final String phone;

  @override
  Widget build(BuildContext context) {
    final displayName = isLoading
        ? 'Loading profile...'
        : (name.trim().isEmpty ? 'User' : name.trim());
    final displayPhone = isLoading
        ? 'Please wait'
        : (phone.trim().isEmpty ? 'Phone number unavailable' : phone.trim());

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.phone_outlined,
                      size: 16,
                      color: Colors.grey.shade600,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        displayPhone,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          CircleAvatar(
            radius: 31,
            backgroundColor: AppColors.greyWhiteColor,
            child: Icon(
              Icons.person_outline,
              size: 34,
              color: Colors.grey.shade700,
            ),
          ),
        ],
      ),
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
