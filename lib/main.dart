import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'brand/app_brand.dart';
import 'screens/home_shell.dart';
import 'state/app_state.dart';
import 'state/theme_controller.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Manrope'], license);
  });
  runApp(const SykepticalsInjectorApp());
}

class SykepticalsInjectorApp extends StatelessWidget {
  const SykepticalsInjectorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeController()),
        ChangeNotifierProvider(create: (_) => AppState()..init()),
      ],
      child: const _AppRoot(),
    );
  }
}

class _AppRoot extends StatelessWidget {
  const _AppRoot();

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>();
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ??
        WidgetsBinding.instance.platformDispatcher.accessibilityFeatures
            .disableAnimations;

    return MaterialApp(
      title: AppBrand.name,
      debugShowCheckedModeBanner: false,
      themeMode: theme.mode,
      theme: buildAppTheme(),
      darkTheme: buildDarkTheme(),
      themeAnimationDuration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
      builder: (context, child) {
        AppColors.setThemeBrightness(Theme.of(context).brightness);
        return child!;
      },
      home: const HomeShell(),
    );
  }
}
