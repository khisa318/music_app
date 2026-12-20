import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/providers/settings_provider.dart';
import 'settings_item.dart';

class AppearanceSettingsSection extends StatelessWidget {
  const AppearanceSettingsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return SettingsGroup(
      title: 'appearance_settings'.tr(),
      icon: Icons.palette_rounded,
      isDarkMode: isDarkMode,
      accentColor: Colors.white,
      children: [
        Consumer<SettingsProvider>(
          builder: (context, settingsProvider, child) {
            return SettingsToggleItem(
              icon: Icons.blur_off_rounded,
              title: 'reduce_effects'.tr(),
              subtitle: 'reduce_effects_subtitle'.tr(),
              value: settingsProvider.reduceEffectsEnabled,
              onChanged: (value) {
                settingsProvider.reduceEffectsEnabled = value;
              },
              isDarkMode: isDarkMode,
              accentColor: Colors.white,
            );
          },
        ),
      ],
    );
  }
}
