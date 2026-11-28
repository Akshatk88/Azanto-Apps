import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/haptics.dart';
import '../../branding/app_colors.dart';
import '../../common_widgets/app_snackbar.dart';

/// "Join Azanto": sends restaurant owners and delivery partners to the Play
/// Store listing of the app they need.
class JoinAzantoSheet {
  const JoinAzantoSheet._();

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      useRootNavigator: true,
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _JoinAzantoBody(),
    );
  }
}

class _JoinAzantoBody extends StatelessWidget {
  const _JoinAzantoBody();

  Future<void> _openStore(BuildContext context, String url) async {
    Haptics.light();
    if (url.isEmpty) {
      AppSnackbar.info(context, 'This app is coming soon to the Play Store.');
      return;
    }
    var opened = false;
    try {
      // External, so the Play Store app opens rather than a page in this app.
      opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (!opened && context.mounted) {
      AppSnackbar.error(context, 'Could not open the Play Store. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppColors.textPrimaryLight;
    final secondaryColor =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        20 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.borderDark : AppColors.borderLight,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Text(
            'Join Azanto',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Download the app that fits you and get started',
            style: TextStyle(fontSize: 12.5, color: secondaryColor),
          ),
          const SizedBox(height: 14),
          _JoinOption(
            icon: Icons.storefront_rounded,
            title: 'Merchant App',
            subtitle: 'For restaurant owners',
            textColor: textColor,
            secondaryColor: secondaryColor,
            isDark: isDark,
            comingSoon: AppConstants.merchantAppUrl.isEmpty,
            onTap: () => _openStore(context, AppConstants.merchantAppUrl),
          ),
          const SizedBox(height: 10),
          _JoinOption(
            icon: Icons.delivery_dining_rounded,
            title: 'Delivery App',
            subtitle: 'For delivery partners',
            textColor: textColor,
            secondaryColor: secondaryColor,
            isDark: isDark,
            comingSoon: AppConstants.deliveryAppUrl.isEmpty,
            onTap: () => _openStore(context, AppConstants.deliveryAppUrl),
          ),
        ],
      ),
    );
  }
}

class _JoinOption extends StatelessWidget {
  const _JoinOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.textColor,
    required this.secondaryColor,
    required this.isDark,
    required this.comingSoon,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color textColor;
  final Color secondaryColor;
  final bool isDark;
  final bool comingSoon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark ? AppColors.borderDark : AppColors.borderLight,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.primary, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: secondaryColor),
                  ),
                ],
              ),
            ),
            if (comingSoon)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Coming soon',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              )
            else
              Icon(Icons.open_in_new_rounded, color: secondaryColor, size: 18),
          ],
        ),
      ),
    );
  }
}
