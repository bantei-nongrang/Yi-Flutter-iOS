import 'package:firebase_auth/firebase_auth.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yi_app/Services/auth_api_service.dart';
import 'package:yi_app/Services/auth_token_storage.dart';

import '../../../app_colors.dart';

class CupertinoLogoutDialog extends StatelessWidget {
  const CupertinoLogoutDialog({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return CupertinoAlertDialog(
      title: const Text('Logout'),
      content: const Column(
        children: [
          SizedBox(
            height: 10,
          ),
          Text(
            'Are you sure you want to logout?',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 12,
            ),
          ),
        ],
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () {
            Navigator.of(context).pop();
          },
          child: const Text(
            'Cancel',
            style: TextStyle(
              color: AppColors.primaryGreenColor,
              fontWeight: FontWeight.w400,
              fontSize: 15,
            ),
          ),
        ),
        CupertinoDialogAction(
          onPressed: () async {
            final authTokenStorage = AuthTokenStorage();
            final sanctumToken = await authTokenStorage.readSanctumToken();

            if (sanctumToken != null && sanctumToken.isNotEmpty) {
              try {
                await AuthApiService().logout(sanctumToken: sanctumToken);
              } catch (exception) {
                debugPrint('Laravel logout failed: $exception');
              }
            }

            await authTokenStorage.deleteSanctumToken();
            await FirebaseAuth.instance.signOut();

            if (!context.mounted) return;
            Navigator.of(context).pushNamedAndRemoveUntil(
              '/login',
              (Route<dynamic> route) => false,
            );
          },
          child: const Text(
            'Logout',
            style: TextStyle(
              color: AppColors.primaryGreenColor,
              fontWeight: FontWeight.w400,
              fontSize: 15,
            ),
          ),
        ),
      ],
    );
  }
}

// TODO: Change the Icons From Network to Assets
