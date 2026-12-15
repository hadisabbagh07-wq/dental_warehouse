import 'package:dental_warehouse/core/data/models/customer_model.dart';
import 'package:dental_warehouse/core/data/models/money_pair.dart';
import 'package:dental_warehouse/features/invoices/data/models/invoice_enums.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'customer_account_model.g.dart';

/// `GET /customers/{id}/account` (Admin): the customer's balance and open
/// invoices, all amounts the server's.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class CustomerAccountModel {
  const new({
    required this.customer,
    required this.invoiced,
    required this.paid,
    required this.outstandingDebt,
    required this.overdueDebt,
    required this.credit,
    required this.netBalance,
    this.openInvoicesCount = 0,
    this.openInvoices = const [],
  });

  factory fromJson(Map<String, Object?> json) =>
      _$CustomerAccountModelFromJson(json);

  Map<String, Object?> toJson() => _$CustomerAccountModelToJson(this);

  final CustomerModel customer;
  final MoneyPair invoiced;
  final MoneyPair paid;
  final MoneyPair outstandingDebt;
  final MoneyPair overdueDebt;
  final MoneyPair credit;
  final MoneyPair netBalance;
  final int openInvoicesCount;
  final List<OpenInvoiceModel> openInvoices;
}

/// An unpaid or partly paid invoice of the account.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class OpenInvoiceModel {
  const new({
    required this.id,
    required this.invoiceNumber,
    required this.paymentStatus,
    required this.total,
    required this.paid,
    required this.due,
    this.finalizedAt,
    this.dueDate,
    this.isOverdue = false,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$OpenInvoiceModelFromJson(json);

  Map<String, Object?> toJson() => _$OpenInvoiceModelToJson(this);

  final int id;
  final String invoiceNumber;
  final DateTime? finalizedAt;
  final DateTime? dueDate;
  final bool isOverdue;

  @JsonKey(unknownEnumValue: PaymentStatus.unknown)
  final PaymentStatus paymentStatus;
  final MoneyPair total;
  final MoneyPair paid;
  final MoneyPair due;
}
