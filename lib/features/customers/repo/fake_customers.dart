import 'package:dental_warehouse/core/data/models/customer_model.dart';

/// The server's `type_label` for each type, as the fakes send it.
const Map<CustomerType, String> fakeTypeLabels = {
  CustomerType.doctor: 'طبيب',
  CustomerType.student: 'طالب',
  CustomerType.pharmacist: 'صيدلي',
  CustomerType.lab: 'مخبر',
  CustomerType.public: 'عموم',
};

CustomerModel _c(
  int id,
  String name,
  CustomerType type,
  String phone, {
  String? shopName,
  String? address,
  String? notes,
}) => CustomerModel(
  id: CustomerId(id),
  name: name,
  type: type,
  typeLabel: fakeTypeLabels[type],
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
    CustomerType.doctor,
    '0944123456',
    shopName: 'عيادة الشفاء التخصصية',
    address: 'دمشق - المزة - شارع الجلاء',
  ),
  _c(
    2,
    'د. ليلى حداد',
    CustomerType.doctor,
    '0933456789',
    shopName: 'مركز حداد لطب الأسنان',
    address: 'دمشق - أبو رمانة',
  ),
  _c(
    3,
    'أحمد السيد',
    CustomerType.student,
    '0955111222',
    notes: 'سنة رابعة - جامعة دمشق',
  ),
  _c(
    4,
    'مركز الابتسامة',
    CustomerType.doctor,
    '0988777666',
    shopName: 'مركز الابتسامة',
    address: 'حمص - الإنشاءات',
  ),
  _c(
    5,
    'د. سامي العلي',
    CustomerType.doctor,
    '0944555666',
    address: 'حلب - الفرقان',
  ),
  _c(6, 'رنا خليل', CustomerType.student, '0966333444'),
  _c(
    7,
    'مختبر النور للأسنان',
    CustomerType.lab,
    '0113334455',
    address: 'دمشق - البرامكة',
    notes: 'مختبر تعويضات',
  ),
  _c(
    8,
    'د. هالة منصور',
    CustomerType.doctor,
    '0937888999',
    shopName: 'عيادة منصور',
    address: 'اللاذقية - الزراعة',
  ),
  _c(
    9,
    'د. ياسر عبد الله',
    CustomerType.pharmacist,
    '0944999888',
    shopName: 'صيدلية الحياة',
    address: 'دمشق - المالكي',
  ),
]);
