import 'package:dental_warehouse/app/router.dart';
import 'package:dental_warehouse/core/l10n/l10n.dart';
import 'package:dental_warehouse/core/theme/theme.dart';
import 'package:dental_warehouse/core/theme/theme_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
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
      themeMode: context.watch<ThemeCubit>().state,
      locale: appLocale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        // Material, Cupertino and widgets delegates (material_ui package).
        ...GlobalMaterialLocalizations.delegates,
      ],
      // `nested` (via flutter_bloc) still imports package:flutter/material.dart,
      // so legacy Material lookups need the official bridge (ADR-0004). Remove
      // it once tool/material_import_audit.dart reports no such package.
      builder: (context, child) =>
          // ignore: deprecated_member_use, temporary bridge by design.
          MaterialUiCompatibilityBridge(child: child!),
    );
  }
}
