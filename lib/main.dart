import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'games/game_registry.dart';
import 'hub/screens/hub_home_screen.dart';
import 'hub/services/hub_controller.dart';
import 'hub/services/offline_storage.dart';
import 'hub/theme/hub_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: HubTheme.cabinSurface,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final storage = await OfflineStorage.init();
  final controller = HubController(
    storage: storage,
    modules: GameRegistry.modules,
  );

  runApp(PassportArcadeApp(controller: controller));
}

class PassportArcadeApp extends StatelessWidget {
  const PassportArcadeApp({super.key, required this.controller});

  final HubController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Passport Arcade',
      debugShowCheckedModeBanner: false,
      theme: HubTheme.build(),
      home: HubHomeScreen(controller: controller),
    );
  }
}
