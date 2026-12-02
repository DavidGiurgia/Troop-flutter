import 'package:flutter/material.dart';
import 'package:zic_flutter/core/network/api_exception.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';

void showToast(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

void showError(BuildContext context, Object error) =>
    showToast(context, errorMessage(error));

/// Runs [action] and shows its error as a toast. Returns true on success.
Future<bool> runGuarded(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
    return true;
  } catch (e) {
    if (context.mounted) showError(context, e);
    return false;
  }
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  String? message,
  String confirmLabel = 'Confirm',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        title,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text('Cancel', style: TextStyle(color: context.muted)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(
            confirmLabel,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: destructive ? AppColors.danger : context.foreground,
            ),
          ),
        ),
      ],
    ),
  );
  return result ?? false;
}

class SheetAction {
  final IconData icon;
  final String label;
  final bool destructive;
  final VoidCallback onTap;

  const SheetAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });
}

/// A bottom sheet listing actions. It closes before the chosen action runs.
Future<void> showActions(BuildContext context, List<SheetAction> actions) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final a in actions)
            ListTile(
              leading: Icon(
                a.icon,
                color: a.destructive ? AppColors.danger : null,
              ),
              title: Text(
                a.label,
                style: TextStyle(
                  color: a.destructive ? AppColors.danger : null,
                ),
              ),
              onTap: () {
                Navigator.pop(sheet);
                a.onTap();
              },
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
