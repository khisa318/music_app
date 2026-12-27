import 'package:flutter/material.dart';

import '../../../../core/services/settings_storage_service.dart';
import '../../../main_screen/router/display_route.dart';
import '../../../settings/presentation/screens/youtube_login_screen.dart';

class YouTubeConnectOnboardingScreen extends StatefulWidget {
  const YouTubeConnectOnboardingScreen({super.key});

  @override
  State<YouTubeConnectOnboardingScreen> createState() =>
      _YouTubeConnectOnboardingScreenState();
}

class _YouTubeConnectOnboardingScreenState
    extends State<YouTubeConnectOnboardingScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => YouTubeLoginScreen(onFinish: _finish),
        ),
      );
    });
  }

  Future<void> _finish() async {
    final box = await SettingsStorageService.getBox();
    await box.put('first_time', false);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const MainScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(backgroundColor: Colors.black);
  }
}
