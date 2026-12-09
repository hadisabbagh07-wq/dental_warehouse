import 'dart:io';

import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/constants/server/caching_services.dart';
import 'package:dental_warehouse/core/theme/theme_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('cache_test'));
  tearDown(() async {
    await Hive.close();
    dir.deleteSync(recursive: true);
  });

  Future<CachingServices> open() =>
      CachingServices.open(directory: dir.path, boxName: KKeys.cacheBox);

  test('typed reads, writes and removes on a real Hive box', () async {
    final cache = await open();
    expect(cache.getString('a'), isNull);
    await cache.putString('a', 'x');
    await cache.putInt('n', 7);
    expect(cache.getString('a'), 'x');
    expect(cache.getInt('n'), 7);

    // A value of another type reads as absent instead of throwing.
    expect(cache.getInt('a'), isNull);
    expect(cache.getString('n'), isNull);

    await cache.remove('a');
    expect(cache.getString('a'), isNull);
    await cache.clear();
    expect(cache.getInt('n'), isNull);
  });

  test('values survive closing and reopening the box (app restart)', () async {
    await (await open()).putString(KKeys.themeMode, ThemeMode.dark.name);
    await Hive.close();

    final reopened = await open();
    expect(ThemeCubit(reopened).state, ThemeMode.dark);
  });
}
