import 'package:flutter/material.dart';

import '../../../settings/presentation/screens/profile_settings_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  Widget build(BuildContext context) {
    return ProfileSettingsScreen(embedded: embedded);
  }
}
