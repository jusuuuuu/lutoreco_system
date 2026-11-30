import 'package:flutter/material.dart';

import 'app_theme.dart';

Future<bool> showLogoutConfirmation(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierColor: Colors.black54,
    builder: (dialogContext) {
      return const LogoutConfirmationDialog();
    },
  );

  return confirmed ?? false;
}

class LogoutConfirmationDialog extends StatelessWidget {
  const LogoutConfirmationDialog({super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Dialog(
      alignment: Alignment.center,
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: BorderSide(color: AppColors.border),
      ),
      child: SizedBox(
        width: 390,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(26, 30, 26, 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Logout icon
              Container(
                width: 66,
                height: 66,
                decoration: BoxDecoration(
                  color: AppColors.accentSoft,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Icon(
                  Icons.logout_rounded,
                  color: AppColors.accent,
                  size: 28,
                ),
              ),

              const SizedBox(height: 22),

              // Dialog heading
              Text(
                'Leaving so soon?',
                textAlign: TextAlign.center,
                style: textTheme.headlineSmall?.copyWith(
                  color: AppColors.text,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.7,
                ),
              ),

              const SizedBox(height: 14),

              // Confirmation message
              Text(
                'Are you sure you want to log out of your '
                'LutoReco account?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSoft,
                  fontSize: 14,
                  height: 1.6,
                ),
              ),

              const SizedBox(height: 27),

              // Stay on Dashboard
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.onPrimary,
                    elevation: 0,
                    minimumSize: const Size(0, 49),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop(false);
                  },
                  child: const Text('Stay on Dashboard'),
                ),
              ),

              const SizedBox(height: 10),

              // Confirm logout
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.surface,
                    foregroundColor: AppColors.error,
                    minimumSize: const Size(0, 49),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    side: BorderSide(
                      color: AppColors.error.withValues(alpha: 0.45),
                      width: 1,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop(true);
                  },
                  child: const Text('Yes, log out'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
