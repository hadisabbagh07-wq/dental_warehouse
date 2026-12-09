import 'package:dental_warehouse/core/constants/server/app_config.dart';
import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/session/session_cubit.dart';
import 'package:dental_warehouse/core/theme/theme_cubit.dart';

/// Short accessors for UI and bootstrap code only. Never use them inside
/// repos, cubits or business logic: inject through the constructor so tests
/// can pass fakes (CLAUDE.md v2 section 4).
abstract final class Statics {
  static AppConfig get config => sl<AppConfig>();
  static ThemeCubit get themeCubit => sl<ThemeCubit>();
  static SessionCubit get session => sl<SessionCubit>();
}
