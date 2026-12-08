import 'package:dental_warehouse/app/router.dart';
import 'package:dental_warehouse/core/design_system/theme/app_theme.dart';
import 'package:dental_warehouse/core/design_system/theme/theme_mode_controller.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class App extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      onGenerateTitle: (context) => context.l10n.appTitle,
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(routerProvider),
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themeModeControllerProvider),
      locale: appLocale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        // Material, Cupertino and widgets delegates (material_ui package).
        ...GlobalMaterialLocalizations.delegates,
      ],
    );
  }
}
