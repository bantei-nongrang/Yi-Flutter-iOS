import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:yi_app/app_colors.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  Future<void> _openEmail(BuildContext context) async {
    try {
      if (await launchUrl(Uri.parse('mailto:yiadmin.com@gmail.com'))) return;
    } catch (_) {
      // Keep the contact address available when no email app is installed.
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Please email us at yiadmin.com@gmail.com.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('Privacy Policy')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: DefaultTextStyle.merge(
              style: const TextStyle(
                color: AppColors.primaryColor,
                fontSize: 16,
                height: 1.5,
              ),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                children: [
                  Semantics(
                    header: true,
                    child: const Text(
                      'Privacy Policy – Yï App',
                      style:
                          TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Yï is a grocery delivery app in Shillong, run by a Sole Proprietorship.',
                  ),
                  const SizedBox(height: 12),
                  const Text('By using Yï, you agree to this policy.'),
                  const _PolicyHeading('1. What We Collect'),
                  const _PolicyBullet(
                      'Name, Phone Number, Email – to create your account'),
                  const _PolicyBullet(
                      'Delivery Address & Location – to deliver your groceries'),
                  const _PolicyBullet(
                      'Order History – to show your past orders'),
                  const _PolicyBullet(
                      'Device Info & App Usage – to fix bugs and improve the app'),
                  const SizedBox(height: 8),
                  const Text('We do not collect your bank / UPI PIN.'),
                  const _PolicyHeading('2. How We Use It'),
                  const _PolicyBullet('To process and deliver your orders'),
                  const _PolicyBullet(
                      'To contact you about your order or delivery'),
                  const _PolicyBullet('To send order updates and offers'),
                  const _PolicyBullet('To improve the app and prevent fraud'),
                  const _PolicyHeading('3. Sharing'),
                  const Text('We do not sell your data. We share only with:'),
                  const SizedBox(height: 8),
                  const _PolicyBullet(
                      'Delivery partner – only your name, phone and delivery address to deliver your order'),
                  const _PolicyBullet(
                      'Payment gateway – to process payment securely'),
                  const _PolicyBullet('As required by law'),
                  const _PolicyHeading('4. Your Control'),
                  const Text(
                    'You can edit your profile, view orders, and delete your account anytime from the app. To delete your data, contact us and we will delete it within 30 days.',
                  ),
                  const _PolicyHeading('5. Security'),
                  const Text(
                    'Your data is stored securely. Please do not share your OTP with anyone, including our delivery partner.',
                  ),
                  const _PolicyHeading('6. Contact Us'),
                  const Text('Yï – Grocery Delivery, Shillong'),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => _openEmail(context),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.primaryColor,
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        textStyle: const TextStyle(fontSize: 16, height: 1.5),
                      ),
                      child: const Text(
                        'Email: yiadmin.com@gmail.com',
                        style: TextStyle(decoration: TextDecoration.underline),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PolicyHeading extends StatelessWidget {
  const _PolicyHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _PolicyBullet extends StatelessWidget {
  const _PolicyBullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('•'),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
