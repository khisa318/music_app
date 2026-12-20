import 'package:flutter/material.dart';

import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/theme/app_theme.dart';

class ImmersiveLibraryChipRow extends StatelessWidget {
  const ImmersiveLibraryChipRow({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final accent = _accentOf(context);

    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: ImmersiveTokens.gutter),
        itemCount: labels.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final selected = index == selectedIndex;

          return Material(
            color: selected
                ? accent.withValues(alpha: 0.18)
                : Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(21),
            child: InkWell(
              borderRadius: BorderRadius.circular(21),
              onTap: () => onSelected(index),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Semantics(
                  button: true,
                  selected: selected,
                  child: Center(
                    child: Text(
                      labels[index],
                      style: ImmersiveTokens.subhead.copyWith(
                        color: selected ? accent : ImmersiveTokens.textPrimary,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class ImmersiveLibraryHeaderAction extends StatelessWidget {
  const ImmersiveLibraryHeaderAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.07),
      borderRadius: BorderRadius.circular(ImmersiveTokens.buttonRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(ImmersiveTokens.buttonRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Semantics(
            button: true,
            label: label,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: ImmersiveTokens.textSecondary),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: ImmersiveTokens.caption.copyWith(
                    color: ImmersiveTokens.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Color _accentOf(BuildContext context) =>
    Theme.of(context).extension<MusiXAccent>()?.color ?? ImmersiveTokens.accent;
