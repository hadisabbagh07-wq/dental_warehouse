import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';
import 'package:flutter_test/flutter_test.dart';

/// A sale the signed-in seller left unfinished on the server, for
/// د. ليلى حداد; the device does not know it. Answers its id.
Future<int> leaveSaleOpen(
  FakeSalesRepo server, {
  List<int> products = const [1, 2],
}) async {
  final opened = await server.open(const OpenDraftRequest(customerId: 2));
  final id = opened.dataOrNull!.id;
  for (final product in products) {
    await server.addItem(id, AddItemRequest.product(product, quantity: 1));
  }
  return id;
}

/// The sale on screen is the draft [id].
Matcher isReadyWith(int id) =>
    isA<SaleDraftReady>().having((s) => s.invoice.id, 'invoice id', id);
