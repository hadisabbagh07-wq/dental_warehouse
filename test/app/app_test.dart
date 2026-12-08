import 'package:dental_warehouse/app/app.dart';
import 'package:dental_warehouse/app/env.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('app starts with an injected config', (tester) async {
    final config = AppConfig.resolve(
      flavor: Flavor.dev,
      apiBaseUrl: '',
      useFakeData: true,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appConfigProvider.overrideWithValue(config)],
        child: const App(),
      ),
    );
    expect(find.text('dental_warehouse'), findsOneWidget);
  });
}
