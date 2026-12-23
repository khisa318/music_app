import 'package:flutter/material.dart';

bool isRtl(BuildContext context) =>
    Directionality.of(context) == TextDirection.rtl;

IconData directionalIcon(
  BuildContext context, {
  required IconData ltr,
  required IconData rtl,
}) {
  return isRtl(context) ? rtl : ltr;
}

IconData backArrowIcon(BuildContext context) {
  return directionalIcon(
    context,
    ltr: Icons.arrow_back_ios_new_rounded,
    rtl: Icons.arrow_forward_ios_rounded,
  );
}

IconData simpleBackArrowIcon(BuildContext context) {
  return directionalIcon(
    context,
    ltr: Icons.arrow_back,
    rtl: Icons.arrow_forward,
  );
}

IconData forwardArrowIcon(BuildContext context) {
  return directionalIcon(
    context,
    ltr: Icons.arrow_forward_rounded,
    rtl: Icons.arrow_back_rounded,
  );
}

IconData forwardChevronIcon(BuildContext context) {
  return directionalIcon(
    context,
    ltr: Icons.chevron_right_rounded,
    rtl: Icons.chevron_left_rounded,
  );
}
