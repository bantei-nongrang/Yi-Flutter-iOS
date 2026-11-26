import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:yi_app/UI/Widgets/Organisms/login_screen_otp_sheet.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _logoController;
  late final Animation<double> _logoOpacity;

  @override
  void initState() {
    super.initState();
    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
      reverseDuration: const Duration(seconds: 1),
    );
    _logoOpacity = _logoController
        .drive(
          CurveTween(curve: Curves.easeInOut),
        )
        .drive(Tween<double>(begin: 1, end: 0.6));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final media = MediaQuery.of(context);
    if (media.disableAnimations || media.accessibleNavigation) {
      _logoController.stop();
      _logoController.value = 0;
    } else if (!_logoController.isAnimating) {
      _logoController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _logoController.dispose();
    super.dispose();
  }

  void _continue() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => const LoginwithMobileWidget(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: const Color(0xff0C0C0E),
      ),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: const Color(0xff0C0C0E),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final horizontalPadding =
                  constraints.maxWidth < 240 ? 12.0 : 24.0;
              final bottomPadding = constraints.maxHeight < 400 ? 16.0 : 32.0;
              return Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  16,
                  horizontalPadding,
                  bottomPadding,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, contentConstraints) {
                          // Fit only when space is constrained. This is a static
                          // layout calculation, independent of the logo fade.
                          return Align(
                            alignment: const Alignment(0, -0.15),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: SizedBox(
                                width: contentConstraints.maxWidth,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Center(
                                      child: FadeTransition(
                                        opacity: _logoOpacity,
                                        child: Image.asset(
                                          'Assets/logo.png',
                                          width: 136,
                                          // Reserve the original 2550:3300 asset proportions
                                          // before decoding so the surrounding layout stays fixed.
                                          height: 136 * 3300 / 2550,
                                          fit: BoxFit.contain,
                                          semanticLabel: 'Yï BY US',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 48),
                                    const Text(
                                      'Welcome to Yï',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 28,
                                        fontWeight: FontWeight.w500,
                                        height: 1.25,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    const Text(
                                      'Discover your favorite products,\nall in one place.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Color(0xffA6A6AA),
                                        fontSize: 15,
                                        fontWeight: FontWeight.w400,
                                        height: 1.6,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 56,
                      child: ElevatedButton(
                        onPressed: _continue,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black,
                          surfaceTintColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          elevation: 0,
                          animationDuration: Duration.zero,
                          splashFactory: NoSplash.splashFactory,
                          overlayColor: Colors.transparent,
                          minimumSize: const Size.fromHeight(56),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            height: 1.25,
                          ),
                        ),
                        child: const Row(
                          children: [
                            SizedBox(width: 28),
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('Continue',
                                    textAlign: TextAlign.center),
                              ),
                            ),
                            SizedBox(width: 8),
                            Icon(Icons.arrow_forward_rounded, size: 20),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
