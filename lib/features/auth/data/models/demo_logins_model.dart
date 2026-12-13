import 'package:meta/meta.dart';

/// One demo login shown on the login screen.
typedef DemoLogin = ({String email, String password});

/// The demo accounts of a `USE_FAKE_DATA` dev build. Registered only by
/// `fake_repos.dart` (main_dev.dart), so a prod build has none and the
/// login screen shows no demo hint.
@immutable
final class DemoLoginsModel {
  const new({required this.worker, required this.admin});

  final DemoLogin worker;
  final DemoLogin admin;
}
