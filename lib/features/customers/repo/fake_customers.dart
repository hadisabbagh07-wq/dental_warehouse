import 'package:dental_warehouse/core/data/models/customer_model.dart';

/// The server's `price_tier_label` for each tier, as the fakes send it.
const Map<PriceTier, String> fakePriceTierLabels = {
  PriceTier.first: 'السعر الأول',
  PriceTier.second: 'السعر الثاني',
};

CustomerModel _c(
  int id,
  String name,
  PriceTier priceTier,
  String phone, {
  String? shopName,
  String? address,
  String? notes,
}) => CustomerModel(
  id: CustomerId(id),
  name: name,
  priceTier: priceTier,
  priceTierLabel: fakePriceTierLabels[priceTier],
  phone: phone,
  shopName: shopName,
  address: address,
  notes: notes,
);

/// Realistic sample customers for fake-data runs and tests. Ids, names
/// and phones are the ones the sale and invoice fakes use.
final List<CustomerModel> fakeCustomers = List.unmodifiable([
  _c(
    1,
    'عيادة الشفاء التخصصية',
    PriceTier.first,
    '0944123456',
    shopName: 'عيادة الشفاء التخصصية',
    address: 'دمشق - المزة - شارع الجلاء',
  ),
  _c(
    2,
    'د. ليلى حداد',
    PriceTier.first,
    '0933456789',
    shopName: 'مركز حداد لطب الأسنان',
    address: 'دمشق - أبو رمانة',
  ),
  _c(
    3,
    'أحمد السيد',
    PriceTier.second,
    '0955111222',
    notes: 'سنة رابعة - جامعة دمشق',
  ),
  _c(
    4,
    'مركز الابتسامة',
    PriceTier.first,
    '0988777666',
    shopName: 'مركز الابتسامة',
    address: 'حمص - الإنشاءات',
  ),
  _c(
    5,
    'د. سامي العلي',
    PriceTier.first,
    '0944555666',
    address: 'حلب - الفرقان',
  ),
  _c(6, 'رنا خليل', PriceTier.second, '0966333444'),
  _c(
    7,
    'مختبر النور للأسنان',
    PriceTier.second,
    '0113334455',
    address: 'دمشق - البرامكة',
    notes: 'مختبر تعويضات',
  ),
  _c(
    8,
    'د. هالة منصور',
    PriceTier.first,
    '0937888999',
    shopName: 'عيادة منصور',
    address: 'اللاذقية - الزراعة',
  ),
  _c(
    9,
    'د. ياسر عبد الله',
    PriceTier.first,
    '0944999888',
    shopName: 'صيدلية الحياة',
    address: 'دمشق - المالكي',
  ),
]);
