import 'package:flutter/material.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';

enum ButtonVariant { filled, outlined, text, danger }

/// The one button style. Shows a spinner while [loading] and ignores taps.
class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final ButtonVariant variant;
  final IconData? icon;
  final bool expand;
  final bool compact;

  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.variant = ButtonVariant.filled,
    this.icon,
    this.expand = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final (Color background, Color foreground, BorderSide border) =
        switch (variant) {
          ButtonVariant.filled => (
            context.foreground,
            context.background,
            BorderSide.none,
          ),
          ButtonVariant.outlined => (
            Colors.transparent,
            context.foreground,
            BorderSide(color: context.hairline),
          ),
          ButtonVariant.text => (
            Colors.transparent,
            context.foreground,
            BorderSide.none,
          ),
          ButtonVariant.danger => (
            AppColors.danger,
            Colors.white,
            BorderSide.none,
          ),
        };
    final solid =
        variant == ButtonVariant.filled || variant == ButtonVariant.danger;

    final child = loading
        ? SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: compact ? 16 : 18),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: compact ? 13 : 15,
                  ),
                ),
              ),
            ],
          );

    final button = TextButton(
      onPressed: loading ? null : onPressed,
      style: TextButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor: solid
            ? background.withValues(alpha: loading ? 1 : 0.35)
            : Colors.transparent,
        disabledForegroundColor: foreground.withValues(alpha: 0.6),
        minimumSize: Size(0, compact ? 34 : 48),
        padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(compact ? 10 : 12),
          side: border,
        ),
      ),
      child: child,
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}
