import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/constants/app_dimens.dart';
import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/providers/player_provider.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/widgets/glass_modal.dart';

class SleepTimerBottomSheet extends StatefulWidget {
  const SleepTimerBottomSheet({super.key});

  @override
  State<SleepTimerBottomSheet> createState() => _SleepTimerBottomSheetState();
}

class _SleepTimerBottomSheetState extends State<SleepTimerBottomSheet> {
  Duration _selectedDuration = const Duration(minutes: 30);
  final TextEditingController _durationController = TextEditingController(
    text: '30',
  );
  bool _useHours = false;

  bool get _canSetTimer {
    final value = int.tryParse(_durationController.text);
    if (value == null || value <= 0) return false;
    return _useHours ? value <= 24 : value <= 1440;
  }

  @override
  void dispose() {
    _durationController.dispose();
    super.dispose();
  }

  void _selectDuration(Duration duration) {
    setState(() {
      _selectedDuration = duration;
      _useHours = duration.inMinutes >= 60 && duration.inMinutes % 60 == 0;
      _durationController.text = _useHours
          ? '${duration.inHours}'
          : '${duration.inMinutes}';
    });
  }

  Color getTextColorForBackground(Color backgroundColor) {
    return backgroundColor.computeLuminance() > 0.5
        ? Colors.black
        : Colors.white;
  }

  @override
  Widget build(BuildContext context) {
    final playerProvider = Provider.of<PlayerProvider>(context);
    final settingsProvider = Provider.of<SettingsProvider>(context);
    final accentColor = settingsProvider.accentColor;
    final isTimerActive = playerProvider.isSleepTimerActive;
    final isDarkMode = settingsProvider.themeMode == ThemeMode.dark;

    return GlassSheet(
      padding: const EdgeInsets.all(AppDimens.paddingLg),
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppDimens.radiusXl),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: AppDimens.dragHandleWidth,
            height: AppDimens.dragHandleHeight,
            margin: const EdgeInsets.only(bottom: AppDimens.spacingLg),
            decoration: BoxDecoration(
              color: ImmersiveTokens.textTertiary,
              borderRadius: BorderRadius.circular(AppDimens.radiusXxs),
            ),
          ),
          Text(
            'sleep_timer'.tr(),
            style: AppTextStyles.headingLg(
              isDarkMode: isDarkMode,
            ).copyWith(color: MainScreenColors.getTextColor(isDarkMode)),
          ),
          const SizedBox(height: AppDimens.spacingXxl),
          if (isTimerActive) ...[
            ValueListenableBuilder<Duration?>(
              valueListenable: playerProvider.sleepTimerRemaining,
              builder: (context, remaining, child) {
                if (remaining == null || remaining <= Duration.zero) {
                  return Text(
                    'timer_expired'.tr(),
                    style: AppTextStyles.subtitle(isDarkMode: isDarkMode)
                        .copyWith(
                          color: MainScreenColors.getTextColor(isDarkMode),
                        ),
                  );
                }
                String twoDigits(int n) => n.toString().padLeft(2, '0');
                final minutes = twoDigits(remaining.inMinutes.remainder(60));
                final seconds = twoDigits(remaining.inSeconds.remainder(60));
                final hours = twoDigits(remaining.inHours);
                return Column(
                  children: [
                    Text(
                      '${'remaining'.tr()}:',
                      style: AppTextStyles.caption(isDarkMode: isDarkMode)
                          .copyWith(
                            color: MainScreenColors.getTextColor(
                              isDarkMode,
                            ).withValues(alpha: 0.7),
                          ),
                    ),
                    Text(
                      '$hours:$minutes:$seconds',
                      style: AppTextStyles.titleLg(isDarkMode: isDarkMode)
                          .copyWith(
                            color: accentColor,
                            fontWeight: AppTextStyles.weightBold,
                          ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: AppDimens.spacingLg),
            ElevatedButton.icon(
              onPressed: () {
                playerProvider.cancelSleepTimer();
                Navigator.pop(context);
              },
              icon: Icon(
                Icons.cancel_outlined,
                color: getTextColorForBackground(accentColor),
              ),
              label: Text(
                'cancel_timer'.tr(),
                style: AppTextStyles.button(
                  color: getTextColorForBackground(accentColor),
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: accentColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppDimens.radiusLg),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.spacingXxl,
                  vertical: AppDimens.paddingMd,
                ),
              ),
            ),
            const SizedBox(height: AppDimens.spacingXxl),
          ],
          SwitchListTile(
            title: Text(
              'fade_out_effect'.tr(),
              style: AppTextStyles.subtitle(
                isDarkMode: isDarkMode,
              ).copyWith(color: MainScreenColors.getTextColor(isDarkMode)),
            ),
            value: settingsProvider.sleepTimerFadeEnabled,
            onChanged: (value) {
              settingsProvider.sleepTimerFadeEnabled = value;
            },
            activeThumbColor: accentColor,
          ),
          const SizedBox(height: AppDimens.spacingXxl),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              'select_duration'.tr(),
              style: AppTextStyles.subtitle(
                isDarkMode: isDarkMode,
              ).copyWith(color: MainScreenColors.getTextColor(isDarkMode)),
            ),
          ),
          const SizedBox(height: AppDimens.spacingMd),
          Wrap(
            spacing: AppDimens.spacingSm,
            runSpacing: AppDimens.spacingSm,
            children: [
              for (final preset in const [
                Duration(minutes: 15),
                Duration(minutes: 30),
                Duration(minutes: 45),
                Duration(hours: 1),
                Duration(hours: 2),
              ])
                ChoiceChip(
                  label: Text(
                    preset.inMinutes < 60
                        ? '${preset.inMinutes} min'
                        : '${preset.inHours} hr',
                  ),
                  selected: _selectedDuration == preset,
                  selectedColor: accentColor.withValues(alpha: 0.24),
                  onSelected: (_) => _selectDuration(preset),
                ),
            ],
          ),
          const SizedBox(height: AppDimens.spacingLg),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _durationController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (value) {
                    final amount = int.tryParse(value);
                    setState(() {
                      _selectedDuration = Duration(
                        minutes: amount == null
                            ? 0
                            : amount * (_useHours ? 60 : 1),
                      );
                    });
                  },
                  decoration: InputDecoration(
                    labelText: 'Custom duration',
                    hintText: _useHours ? '1' : '30',
                    suffixText: _useHours ? 'hr' : 'min',
                    errorText: _canSetTimer ? null : 'Enter a valid duration',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppDimens.radiusLg),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppDimens.spacingSm),
              ToggleButtons(
                isSelected: [!_useHours, _useHours],
                borderRadius: BorderRadius.circular(AppDimens.radiusLg),
                selectedColor: getTextColorForBackground(accentColor),
                fillColor: accentColor,
                onPressed: (index) {
                  setState(() {
                    _useHours = index == 1;
                    final amount = int.tryParse(_durationController.text) ?? 30;
                    _selectedDuration = Duration(
                      minutes: amount * (_useHours ? 60 : 1),
                    );
                  });
                },
                children: const [
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text('min'),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text('hr'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppDimens.spacingXxxl),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: _canSetTimer
                      ? () {
                          playerProvider.startSleepTimer(
                            _selectedDuration,
                            fade: settingsProvider.sleepTimerFadeEnabled,
                          );
                          Navigator.pop(context);
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accentColor,
                    foregroundColor: getTextColorForBackground(accentColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppDimens.radiusLg),
                    ),
                    padding: const EdgeInsets.symmetric(
                      vertical: AppDimens.spacingMdLg,
                    ),
                  ),
                  child: Text(
                    isTimerActive ? 'update_timer'.tr() : 'set_timer'.tr(),
                    style: AppTextStyles.button(
                      color: getTextColorForBackground(accentColor),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
