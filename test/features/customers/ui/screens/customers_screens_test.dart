import 'dart:async';

import 'package:dental_warehouse/core/components/app_button.dart';
import 'package:dental_warehouse/core/components/app_text_field.dart';
import 'package:dental_warehouse/core/components/choice_chips.dart';
import 'package:dental_warehouse/core/components/confirm_dialog.dart';
import 'package:dental_warehouse/core/components/error_state.dart';
import 'package:dental_warehouse/core/components/status_banner.dart';
import 'package:dental_warehouse/core/logic/business/customers/customer_type.dart';
import 'package:dental_warehouse/core/logic/network/api_result.dart';
import 'package:dental_warehouse/features/customers/ui/widgets/customer_row_widget.dart';
import 'package:dental_warehouse/features/customers/ui/widgets/customer_type_chips_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/customers_app.dart';
import '../../../../helpers/pump_component.dart';

// Arabic copy the user sees (app_ar.arb).
const _add = 'إضافة زبون';
const _retry = 'إعادة المحاولة';
const _offline = 'لا يوجد اتصال بالإنترنت';
const _clinic = 'عيادة الشفاء التخصصية';
const _laila = 'د. ليلى حداد';
const _ahmad = 'أحمد السيد';

Finder _field(String label) => find.descendant(
  of: find.widgetWithText(AppTextField, label),
  matching: find.byType(TextField),
);

/// The page's vertical list (the type chips scroll sideways).
Finder get _pageList => find
    .descendant(
      of: find.byType(ListView),
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    )
    .first;

Future<void> _tapVisible(WidgetTester tester, String text) async {
  await tester.scrollUntilVisible(find.text(text), 200, scrollable: _pageList);
  // scrollUntilVisible stops at the first visible pixel: bring it all in.
  await tester.drag(_pageList, const Offset(0, -200));
  // Let any overscroll settle: a moving list ignores taps on its children.
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await settle(tester);
}

/// go_router's location does not follow push in widget tests, so each
/// page is identified by what it shows.
Finder get _onList => find.text('ابحث بالاسم أو الهاتف أو المحل');
Finder get _onAddForm => find.widgetWithText(AppBar, 'إضافة زبون');
Finder get _onEditForm => find.text('تعديل الزبون');
Finder _onDetailsOf(String name) => find.descendant(
  of: find.ancestor(
    of: find.widgetWithText(AppBar, 'تفاصيل الزبون'),
    matching: find.byType(Scaffold),
  ),
  matching: find.text(name),
);

/// A type chip of the form (the list's type chips stay under the page).
Finder _formRole(String label) => find.descendant(
  of: find.byType(ChoiceChips<CustomerType>),
  matching: find.text(label),
);

Future<void> _openDetails(WidgetTester tester, String name) async {
  await tester.tap(find.text(name).first);
  await settle(tester);
}

void main() {
  group('customers list', () {
    testWidgets('a worker sees every customer and can add one', (tester) async {
      await pumpCustomersApp(tester);
      expect(find.byType(CustomerRowWidget), findsWidgets);
      expect(find.text(_laila), findsOneWidget);
      expect(find.text('طالب'), findsWidgets);
      expect(find.text(_add), findsOneWidget);
      await tester.expectAccessible();
    });

    testWidgets('loading shows the skeleton', (tester) async {
      final gate = Completer<void>();
      await pumpCustomersApp(tester, setup: (repo) => repo.gate = gate);
      expect(find.byType(CustomerRowsSkeletonWidget), findsOneWidget);
      expect(find.byType(CustomerRowWidget), findsNothing);
      gate.complete();
      await settle(tester);
      expect(find.text(_laila), findsOneWidget);
    });

    testWidgets('search is debounced and filters by name or phone', (
      tester,
    ) async {
      await pumpCustomersApp(tester);
      await tester.enterText(find.byType(TextField), 'حداد');
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text(_ahmad), findsOneWidget);
      await settle(tester);
      expect(find.byType(CustomerRowWidget), findsOneWidget);
      expect(find.text(_laila), findsOneWidget);
    });

    testWidgets('a type chip lists only that type', (tester) async {
      await pumpCustomersApp(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(CustomerTypeChipsWidget),
          matching: find.text('صيدلي'),
        ),
      );
      await settle(tester);
      expect(find.byType(CustomerRowWidget), findsOneWidget);
      expect(find.text('د. ياسر عبد الله'), findsOneWidget);
      expect(find.text('صيدلية الحياة'), findsOneWidget);
      expect(find.text(_laila), findsNothing);
    });

    testWidgets('no results names the query; clearing shows everyone', (
      tester,
    ) async {
      await pumpCustomersApp(tester);
      await tester.enterText(find.byType(TextField), 'غير موجود');
      await settle(tester);
      expect(find.text('لا نتائج لـ «غير موجود»'), findsOneWidget);
      await tester.tap(find.text('مسح البحث'));
      await settle(tester);
      expect(find.text(_laila), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    });

    testWidgets('empty tells the user to add the first customer', (
      tester,
    ) async {
      await pumpCustomersApp(tester, seed: const []);
      expect(find.text('لا يوجد زبائن بعد'), findsOneWidget);
      // The app bar action and the empty-state action.
      expect(find.text(_add), findsNWidgets(2));
      await tester.tap(find.text(_add).last);
      await settle(tester);
      expect(_onAddForm, findsOneWidget);
    });

    testWidgets('a server error explains and retries', (tester) async {
      final repo = await pumpCustomersApp(
        tester,
        setup: (repo) => repo.failure = serverError,
      );
      expect(find.text('تعذّر تحميل الزبائن'), findsOneWidget);
      repo.failure = null;
      await tester.tap(find.text(_retry));
      await settle(tester);
      expect(find.byType(CustomerRowWidget), findsWidgets);
    });

    testWidgets('offline shows the offline state and retries', (tester) async {
      final repo = await pumpCustomersApp(
        tester,
        setup: (repo) => repo.failure = networkError,
      );
      expect(find.byType(ErrorState), findsOneWidget);
      expect(find.text(_offline), findsOneWidget);
      repo.failure = null;
      await tester.tap(find.text(_retry));
      await settle(tester);
      expect(find.byType(CustomerRowWidget), findsWidgets);
    });

    testWidgets('a failed refresh keeps the list under an offline banner', (
      tester,
    ) async {
      final repo = await pumpCustomersApp(tester);
      repo.failure = networkError;
      await tester.fling(_pageList, const Offset(0, 400), 1000);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(find.byType(StatusBanner), findsOneWidget);
      expect(find.text(_laila), findsOneWidget);
    });

    testWidgets('fits at text scale 1.3', (tester) async {
      await pumpCustomersApp(tester, token: adminToken, textScale: 1.3);
      expect(tester.takeException(), isNull);
    });
  });

  group('customer details', () {
    testWidgets('a worker sees contact data; no edit, money or delete', (
      tester,
    ) async {
      await pumpCustomersApp(tester);
      await _openDetails(tester, _laila);
      expect(_onDetailsOf(_laila), findsOneWidget);
      expect(find.text('0933456789'), findsOneWidget);
      expect(find.text('تعديل'), findsNothing);
      expect(find.text('سقف الدين'), findsNothing);
      expect(find.text('الديون والدفعات'), findsNothing);
      expect(find.text('حذف الزبون'), findsNothing);
      await tester.expectAccessible();
    });

    testWidgets('an admin also sees debts and delete; no credit limit', (
      tester,
    ) async {
      await pumpCustomersApp(tester, token: adminToken);
      await _openDetails(tester, _laila);
      expect(find.text('طبيب'), findsWidgets);
      expect(find.text('مركز حداد لطب الأسنان'), findsWidgets);
      expect(find.text('سقف الدين'), findsNothing);
      expect(find.text('الديون والدفعات'), findsOneWidget);
      expect(find.text('حذف الزبون'), findsOneWidget);
    });

    testWidgets('delete is red and asks by name, then removes the customer', (
      tester,
    ) async {
      await pumpCustomersApp(tester, token: adminToken);
      await _openDetails(tester, _ahmad);
      await _tapVisible(tester, 'حذف الزبون');
      expect(find.byType(ConfirmDialog), findsOneWidget);
      expect(find.text('حذف $_ahmad؟'), findsOneWidget);

      await tester.tap(find.text('إلغاء'));
      await settle(tester);
      // Still on the page (scrolled to its delete button).
      expect(find.text('حذف الزبون'), findsOneWidget);
      expect(find.byType(ConfirmDialog), findsNothing);
      final button = tester.widget<AppButton>(
        find.widgetWithText(AppButton, 'حذف الزبون'),
      );
      expect(button.variant, AppButtonVariant.danger);

      await _tapVisible(tester, 'حذف الزبون');
      await tester.tap(
        find.descendant(
          of: find.byType(ConfirmDialog),
          matching: find.text('حذف'),
        ),
      );
      await settle(tester);
      expect(_onList, findsOneWidget);
      expect(find.text(_ahmad), findsNothing);
      expect(find.text(_laila), findsOneWidget);
    });

    testWidgets('an unknown customer says so and leads back', (tester) async {
      await pumpCustomersApp(tester, location: '/customers/999');
      expect(find.text('هذا الزبون غير موجود'), findsOneWidget);
      await tester.tap(find.text('العودة إلى الزبائن'));
      await settle(tester);
      expect(_onList, findsOneWidget);
    });

    testWidgets('error and offline states retry', (tester) async {
      final repo = await pumpCustomersApp(
        tester,
        location: '/customers/1',
        setup: (repo) => repo.failure = serverError,
      );
      expect(find.text('تعذّر تحميل بيانات الزبون'), findsOneWidget);
      repo.failure = networkError;
      await tester.tap(find.text(_retry));
      await settle(tester);
      expect(find.text(_offline), findsOneWidget);
      repo.failure = null;
      await tester.tap(find.text(_retry));
      await settle(tester);
      expect(find.text(_clinic), findsWidgets);
    });
  });

  group('customer form', () {
    testWidgets('a worker adds a customer; the list shows it', (tester) async {
      await pumpCustomersApp(tester);
      await tester.tap(find.text(_add));
      await settle(tester);
      expect(_onAddForm, findsOneWidget);
      // Laravel has no credit limit and no second phone.
      expect(find.text('السقف بالدولار'), findsNothing);
      expect(find.text('هاتف آخر'), findsNothing);

      await _tapVisible(tester, 'حفظ الزبون');
      expect(find.text('اكتب اسم الزبون.'), findsOneWidget);
      expect(find.text('اختر نوع الزبون.'), findsOneWidget);
      expect(find.text('اكتب رقم الهاتف.'), findsOneWidget);

      await tester.enterText(_field('اسم الزبون'), 'سارة يوسف');
      await settle(tester);
      expect(find.text('اكتب اسم الزبون.'), findsNothing);
      await tester.tap(_formRole('طالب'));
      await settle(tester);
      expect(_field('اسم المحل أو العيادة'), findsOneWidget);
      await tester.enterText(_field('الهاتف'), '0944 555 666');
      await _tapVisible(tester, 'حفظ الزبون');

      expect(_onList, findsOneWidget);
      await tester.enterText(find.byType(TextField), 'سارة');
      await settle(tester);
      expect(find.text('سارة يوسف'), findsOneWidget);
    });

    testWidgets('a worker deep-linking to the edit form goes home', (
      tester,
    ) async {
      await pumpCustomersApp(tester, location: '/customers/1/edit');
      expect(_field('اسم الزبون'), findsNothing);
      expect(find.text('حفظ التعديلات'), findsNothing);
    });

    testWidgets('a 403 on an edit shows the message and keeps the input', (
      tester,
    ) async {
      final repo = await pumpCustomersApp(tester, token: adminToken);
      await _openDetails(tester, _laila);
      await _tapVisible(tester, 'تعديل');
      await tester.enterText(_field('اسم الزبون'), 'د. ليلى حداد الحلبي');
      repo.failure = const ApiError(ApiErrorType.permission, statusCode: 403);
      await _tapVisible(tester, 'حفظ التعديلات');
      expect(_onEditForm, findsOneWidget);
      expect(find.text('تعديل الزبون غير متاح لحسابك حالياً'), findsOneWidget);
      expect(find.text('د. ليلى حداد الحلبي'), findsOneWidget);
    });

    testWidgets('edit from details saves and shows the new name', (
      tester,
    ) async {
      await pumpCustomersApp(tester, token: adminToken);
      await _openDetails(tester, _laila);
      await _tapVisible(tester, 'تعديل');
      expect(_onEditForm, findsOneWidget);
      await tester.enterText(_field('اسم الزبون'), 'د. ليلى حداد الحلبي');
      await _tapVisible(tester, 'حفظ التعديلات');
      expect(_onDetailsOf('د. ليلى حداد الحلبي'), findsOneWidget);
    });

    testWidgets('leaving with unsaved changes asks first', (tester) async {
      await pumpCustomersApp(tester);
      await tester.tap(find.text(_add));
      await settle(tester);
      await tester.enterText(_field('اسم الزبون'), 'سارة');
      await settle(tester);

      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('تجاهل التعديلات؟'), findsOneWidget);
      await tester.tap(find.text('متابعة التعديل'));
      await settle(tester);
      expect(_onAddForm, findsOneWidget);

      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.tap(find.text('الخروج دون حفظ'));
      await settle(tester);
      expect(_onList, findsOneWidget);
    });

    testWidgets('a failed save keeps the input and can be retried', (
      tester,
    ) async {
      final repo = await pumpCustomersApp(tester);
      await tester.tap(find.text(_add));
      await settle(tester);
      await tester.enterText(_field('اسم الزبون'), 'سارة يوسف');
      await tester.tap(_formRole('عموم'));
      await tester.enterText(_field('الهاتف'), '0944 555 666');
      repo.failure = networkError;
      await _tapVisible(tester, 'حفظ الزبون');
      expect(find.byType(StatusBanner), findsOneWidget);
      expect(_onAddForm, findsOneWidget);

      // Retrying sends what was typed: nothing has to be entered again.
      repo.failure = null;
      await _tapVisible(tester, 'حفظ الزبون');
      expect(_onList, findsOneWidget);
      await tester.enterText(find.byType(TextField), 'سارة');
      await settle(tester);
      expect(find.text('سارة يوسف'), findsOneWidget);
    });

    testWidgets('edit loading error retries', (tester) async {
      final repo = await pumpCustomersApp(
        tester,
        token: adminToken,
        location: '/customers/1/edit',
        setup: (repo) => repo.failure = networkError,
      );
      expect(find.text(_offline), findsOneWidget);
      repo.failure = null;
      await tester.tap(find.text(_retry));
      await settle(tester);
      expect(_field('اسم الزبون'), findsOneWidget);
      expect(find.text(_clinic), findsWidgets);
    });

    testWidgets('admin form fits at text scale 1.3 and is accessible', (
      tester,
    ) async {
      await pumpCustomersApp(
        tester,
        token: adminToken,
        location: '/customers/new',
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);
      await tester.expectAccessible();
    });
  });
}
