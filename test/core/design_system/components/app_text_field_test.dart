import 'package:dental_warehouse/core/design_system/components/app_text_field.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/pump_component.dart';

void main() {
  testWidgets('shows the label above and the error below', (tester) async {
    await tester.pumpComponent(
      const AppTextField(label: 'رقم الهاتف', errorText: 'أدخل رقمًا صحيحًا'),
    );
    expect(find.text('رقم الهاتف'), findsOneWidget);
    expect(find.text('أدخل رقمًا صحيحًا'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
  });

  testWidgets('typing calls onChanged and submit calls onSubmitted', (
    tester,
  ) async {
    final typed = <String>[];
    String? submitted;
    await tester.pumpComponent(
      AppTextField(
        label: 'الاسم',
        onChanged: typed.add,
        onSubmitted: (v) => submitted = v,
      ),
    );
    await tester.enterText(find.byType(TextField), 'سامر');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(typed.last, 'سامر');
    expect(submitted, 'سامر');
  });

  testWidgets('a password is hidden until the user shows it', (tester) async {
    await tester.pumpComponent(
      AppTextField(
        label: 'كلمة المرور',
        isPassword: true,
        controller: TextEditingController(text: 'Secret123'),
      ),
    );
    TextField field() => tester.widget<TextField>(find.byType(TextField));
    expect(field().obscureText, isTrue);
    expect(field().textDirection, TextDirection.ltr);
    expect(find.byTooltip('إظهار كلمة المرور'), findsOneWidget);

    await tester.tap(find.byTooltip('إظهار كلمة المرور'));
    await tester.pump();
    expect(field().obscureText, isFalse);
    expect(find.byTooltip('إخفاء كلمة المرور'), findsOneWidget);
  });

  testWidgets('ltr fields type left to right inside the RTL layout', (
    tester,
  ) async {
    await tester.pumpComponent(
      const AppTextField(label: 'البريد الإلكتروني', ltr: true),
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.textDirection, TextDirection.ltr);
    expect(field.autocorrect, isFalse);
  });

  testWidgets('disabled fields do not accept input', (tester) async {
    await tester.pumpComponent(
      const AppTextField(label: 'الملاحظات', enabled: false),
    );
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
  });

  testWidgets('is accessible and fits at text scale 1.3', (tester) async {
    final handle = tester.ensureSemantics();
    const field = Column(
      children: [
        AppTextField(label: 'البريد الإلكتروني', ltr: true),
        AppTextField(label: 'كلمة المرور', isPassword: true, errorText: 'خطأ'),
      ],
    );
    await tester.pumpComponent(field);
    await tester.expectAccessible();
    expect(
      tester.getSemantics(find.byType(TextField).first),
      matchesSemantics(
        label: 'البريد الإلكتروني',
        isTextField: true,
        isFocusable: true,
        isEnabled: true,
        hasEnabledState: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    await tester.expectNoOverflowAtLargeText(field);
    handle.dispose();
  });
}
