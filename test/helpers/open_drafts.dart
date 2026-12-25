import 'package:dental_warehouse/core/logic/singleton/singleton.dart';
import 'package:dental_warehouse/core/services/sale_draft/sale_draft_cubit.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_model.dart';
import 'package:dental_warehouse/features/invoices/data/requests/sale_draft_request.dart';
import 'package:dental_warehouse/features/invoices/repo/fake_sales_repo.dart';

/// Two open drafts of the signed-in seller: د. ليلى حداد with one product,
/// then a walk-in sale with two. Answers their ids, the older one first.
Future<(int, int)> seedDrafts(FakeSalesRepo server) async {
  Future<int> draft({required List<int> products, int? customer}) async {
    final opened = await server.open(OpenDraftRequest(customerId: customer));
    final id = opened.dataOrNull!.id;
    for (final product in products) {
      await server.addItem(id, AddItemRequest.product(product, quantity: 1));
    }
    return id;
  }

  return (
    await draft(products: [1], customer: 2),
    await draft(products: [1, 2]),
  );
}

/// The current sale of the app under test.
InvoiceModel currentSale() =>
    (sl<SaleDraftCubit>().state as SaleDraftReady).invoice;
