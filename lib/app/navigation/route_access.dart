import 'package:dental_warehouse/app/navigation/app_routes.dart';
import 'package:dental_warehouse/core/data/models/app_user_model.dart';

/// The session as navigation sees it.
sealed class SessionView {
  const new();
}

/// The stored session is being checked (start-up or retry).
final class SessionRestoring extends SessionView {
  const new();
}

/// The session could not be checked (for example offline).
final class SessionFailed extends SessionView {
  const new();
}

final class SessionSignedOut extends SessionView {
  const new();
}

final class SessionSignedIn extends SessionView {
  const new(this.user);

  final AppUserModel user;
}

const _fromParam = 'from';

/// Where the router should go instead of [location], or `null` to stay.
///
/// - Restoring or failed: the splash (which shows retry on failure).
/// - Signed out: the login screen, remembering the page that was asked for.
/// - Signed in: away from login/splash to the remembered page or home;
///   home if the route needs a permission the user does not have.
///
/// The UI hides what a user cannot do; this guard also blocks deep links.
/// The server stays the authority.
String? resolveRedirect(Uri location, SessionView session) {
  final path = location.path;
  if (path == AppRoutes.gallery) return null;
  final atEntry = path == AppRoutes.splash || path == AppRoutes.login;

  switch (session) {
    case SessionRestoring() || SessionFailed():
      return path == AppRoutes.splash
          ? null
          : _withFrom(AppRoutes.splash, _target(location));
    case SessionSignedOut():
      return path == AppRoutes.login
          ? null
          : _withFrom(AppRoutes.login, _target(location));
    case SessionSignedIn(:final user):
      if (atEntry) {
        return _allowedFrom(location.queryParameters[_fromParam], user) ??
            AppRoutes.home;
      }
      final permission = AppRoutes.permissionFor(path);
      if (permission != null && !user.can(permission)) return AppRoutes.home;
      return null;
  }
}

/// The page the user asked for; on login/splash, the one already saved.
String? _target(Uri location) {
  final path = location.path;
  if (path == AppRoutes.splash || path == AppRoutes.login) {
    return location.queryParameters[_fromParam];
  }
  return location.toString();
}

String _withFrom(String entry, String? from) {
  if (from == null || from == AppRoutes.home || !_isLocal(from)) return entry;
  return Uri(path: entry, queryParameters: {_fromParam: from}).toString();
}

/// Only in-app paths the user may open; never another host.
String? _allowedFrom(String? from, AppUserModel user) {
  if (from == null || !_isLocal(from)) return null;
  final path = Uri.parse(from).path;
  if (path == AppRoutes.splash || path == AppRoutes.login) return null;
  final permission = AppRoutes.permissionFor(path);
  if (permission != null && !user.can(permission)) return null;
  return from;
}

bool _isLocal(String value) =>
    value.startsWith('/') && !value.startsWith('//') && !value.contains(':');
