import 'package:dental_warehouse/core/data/models/customer_model.dart';

CustomerModel _c(
  int id,
  String name,
  String phone, {
  String? shopName,
  String? address,
  String? notes,
}) => CustomerModel(
  id: CustomerId(id),
  name: name,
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
    '0944123456',
    shopName: 'عيادة الشفاء التخصصية',
    address: 'دمشق - المزة - شارع الجلاء',
  ),
  _c(
    2,
    'د. ليلى حداد',
    '0933456789',
    shopName: 'مركز حداد لطب الأسنان',
    address: 'دمشق - أبو رمانة',
  ),
  _c(3, 'أحمد السيد', '0955111222', notes: 'سنة رابعة - جامعة دمشق'),
  _c(
    4,
    'مركز الابتسامة',
    '0988777666',
    shopName: 'مركز الابتسامة',
    address: 'حمص - الإنشاءات',
  ),
  _c(5, 'د. سامي العلي', '0944555666', address: 'حلب - الفرقان'),
  _c(6, 'رنا خليل', '0966333444'),
  _c(
    7,
    'مختبر النور للأسنان',
    '0113334455',
    address: 'دمشق - البرامكة',
    notes: 'مختبر تعويضات',
  ),
  _c(
    8,
    'د. هالة منصور',
    '0937888999',
    shopName: 'عيادة منصور',
    address: 'اللاذقية - الزراعة',
  ),
  _c(
    9,
    'د. ياسر عبد الله',
    '0944999888',
    shopName: 'صيدلية الحياة',
    address: 'دمشق - المالكي',
  ),
]);
