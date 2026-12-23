import 'dart:ui';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/immersive/immersive_tokens.dart';
import '../../core/providers/connectivity_provider.dart';

class ConnectivityStatusWidget extends StatelessWidget {
  final Widget child;
  final bool showPersistentIndicator;

  const ConnectivityStatusWidget({
    super.key,
    required this.child,
    this.showPersistentIndicator = false,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<ConnectivityProvider>(
      builder: (context, connectivity, _) {
        return Stack(
          children: [
            child,
            if (!connectivity.isConnected && showPersistentIndicator)
              PositionedDirectional(
                top: 0,
                start: 0,
                end: 0,
                child: _buildOfflineIndicator(context),
              ),
          ],
        );
      },
    );
  }

  Widget _buildOfflineIndicator(BuildContext context) {
    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: AppDimens.paddingSm,
            horizontal: AppDimens.paddingLg,
          ),
          decoration: BoxDecoration(
            color: Colors.orange.shade800.withValues(alpha: 0.55),
            border: Border(
              bottom: BorderSide(color: ImmersiveTokens.glassEdge),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.wifi_off,
                color: Colors.white,
                size: AppDimens.iconXs,
              ),
              const SizedBox(width: AppDimens.spacingSm),
              Expanded(
                child: Text(
                  'offline_mode_notice'.tr(),
                  style: AppTextStyles.caption().copyWith(
                    color: Colors.white,
                    fontWeight: AppTextStyles.weightMedium,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ConnectivitySnackBar {
  static void show(BuildContext context, bool isConnected) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isConnected ? Icons.wifi : Icons.wifi_off,
              color: Colors.white,
              size: AppDimens.iconMd,
            ),
            SizedBox(width: AppDimens.spacingMd),
            Expanded(
              child: Text(
                isConnected
                    ? 'connection_restored'.tr()
                    : 'offline_mode_notice'.tr(),
                style: AppTextStyles.bodyMd().copyWith(color: Colors.white),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        backgroundColor: isConnected ? Colors.green : Colors.orange.shade700,
        duration: Duration(seconds: isConnected ? 2 : 4),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.all(AppDimens.paddingLg),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimens.radiusSm),
        ),
      ),
    );
  }
}

class ConnectivityRetryWidget extends StatelessWidget {
  final VoidCallback? onRetry;
  final String? message;

  const ConnectivityRetryWidget({super.key, this.onRetry, this.message});

  @override
  Widget build(BuildContext context) {
    return Consumer<ConnectivityProvider>(
      builder: (context, connectivity, _) {
        if (connectivity.isConnected) {
          return const SizedBox.shrink();
        }

        return Container(
          padding: EdgeInsets.all(AppDimens.paddingLg),
          margin: EdgeInsets.all(AppDimens.paddingLg),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(AppDimens.radiusLg),
            border: Border.all(
              color: Colors.orange.shade300,
              width: AppDimens.borderWidthThin,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.wifi_off,
                size: AppDimens.iconHero,
                color: Colors.orange.shade600,
              ),
              SizedBox(height: AppDimens.spacingMd),
              Text(
                message ?? 'no_internet_connection'.tr(),
                style: AppTextStyles.subtitle().copyWith(
                  color: Theme.of(context).textTheme.bodyLarge?.color,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: AppDimens.spacingSm),
              Text(
                'check_your_connection_and_retry'.tr(),
                style: AppTextStyles.bodyMd().copyWith(
                  color: Theme.of(context).textTheme.bodyMedium?.color,
                ),
                textAlign: TextAlign.center,
              ),
              if (onRetry != null) ...[
                SizedBox(height: AppDimens.spacingLg),
                ElevatedButton.icon(
                  onPressed: () async {
                    await connectivity.refreshConnectivity();
                    if (connectivity.isConnected && onRetry != null) {
                      onRetry!();
                    }
                  },
                  icon: const Icon(Icons.refresh),
                  label: Text('retry'.tr()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange.shade600,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppDimens.radiusSm),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
