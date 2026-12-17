import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_text_styles.dart';

enum AppButtonVariant { login, guest, primary, secondary }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.variant,
    this.width = 207,
    this.height = 53,
    this.isLoading = false,
    this.backgroundColor,
    this.textStyle,
    this.disabledBackgroundColor,
    this.leading,
    this.horizontalPadding = 20,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final double width;
  final double height;
  final bool isLoading;
  final Color? backgroundColor;
  final TextStyle? textStyle;
  final Color? disabledBackgroundColor;
  final Widget? leading;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final isLogin = variant == AppButtonVariant.login;
    final isSecondary = variant == AppButtonVariant.secondary;
    final text = Text(
      label,
      textAlign: TextAlign.center,
      style: textStyle ?? AppTextStyles.button,
    );

    return SizedBox(
      width: width,
      height: height,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor:
              backgroundColor ??
              switch (variant) {
                AppButtonVariant.login => AppColors.loginButton,
                AppButtonVariant.guest => AppColors.guestButton,
                AppButtonVariant.primary => AppColors.primary,
                AppButtonVariant.secondary => AppColors.buttonSecondary,
              },
          foregroundColor: isLogin
              ? AppColors.white
              : isSecondary
              ? AppColors.textSecondary
              : AppColors.textPrimary,
          disabledBackgroundColor:
              disabledBackgroundColor ?? AppColors.disabled,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          side: isSecondary ? const BorderSide(color: AppColors.border) : null,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(62),
          ),
        ),
        child: isLoading
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: isLogin ? AppColors.white : AppColors.textPrimary,
                ),
              )
            : leading == null
            ? text
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  leading!,
                  const SizedBox(width: 2),
                  Flexible(child: text),
                ],
              ),
      ),
    );
  }
}
