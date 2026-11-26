import 'package:material_ui/material_ui.dart';

import '../../../app_colors.dart';

Widget customTextButton(
  context, {
  String? title = "Continue",
  required Function callback,
  EdgeInsets? padding,
  Color? color,
  Color? textColor,
  EdgeInsets? margin,
}) =>
    ElevatedButton(
      onPressed: () => callback(),
      style: TextButton.styleFrom(
        backgroundColor: color ?? AppColors.redAccentColor,
        foregroundColor: textColor ?? Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(
            Radius.circular(10.0),
          ),
        ),
        padding: padding,
      ),
      child: Text(
        title ?? 'Continue',
        style: const TextStyle(
          fontWeight: FontWeight.w600,
        ),
      ),
    );
