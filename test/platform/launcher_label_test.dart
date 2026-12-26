import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The name under the app icon: "SAHLI" in every language (Saleh,
/// 2026-12-26). Written as plain text, not a string resource, so no
/// translation can change it.
void main() {
  test('Android', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(
      RegExp('android:label="([^"]*)"').allMatches(manifest).map((m) => m[1]),
      ['SAHLI'],
    );
  });

  test('iOS', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    for (final key in ['CFBundleDisplayName', 'CFBundleName']) {
      expect(plist, matches('<key>$key</key>\\s*<string>SAHLI</string>'));
    }
  });
}
