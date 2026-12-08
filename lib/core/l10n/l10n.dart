import 'package:dental_warehouse/core/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

export 'package:dental_warehouse/core/l10n/generated/app_localizations.dart';

/// Arabic is the default and the only locale offered to users.
/// English exists so tests can catch hard-coded strings.
const appLocale = Locale('ar');

extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
