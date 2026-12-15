import 'package:dental_warehouse/core/data/models/customer_model.dart';

/// The server's `role_label` for each role, as the fakes send it.
const Map<CustomerRole, String> fakeRoleLabels = {
  CustomerRole.student: 'طالب',
  CustomerRole.doctor: 'طبيب',
  CustomerRole.pharmacist: 'صيدلي',
  CustomerRole.public: 'عموم',
};

CustomerModel _c(
  int id,
  String name,
  CustomerRole role,
  String phone, {
  String? shopName,
  String? address,
  String? notes,
}) => CustomerModel(
  id: CustomerId(id),
  name: name,
  role: role,
  roleLabel: fakeRoleLabels[role],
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
    CustomerRole.doctor,
    '0944123456',
    shopName: 'عيادة الشفاء التخصصية',
    address: 'دمشق - المزة - شارع الجلاء',
  ),
  _c(
    2,
    'د. ليلى حداد',
    CustomerRole.doctor,
    '0933456789',
    shopName: 'مركز حداد لطب الأسنان',
    address: 'دمشق - أبو رمانة',
  ),
  _c(
    3,
    'أحمد السيد',
    CustomerRole.student,
    '0955111222',
    notes: 'سنة رابعة - جامعة دمشق',
  ),
  _c(
    4,
    'مركز الابتسامة',
    CustomerRole.doctor,
    '0988777666',
    shopName: 'مركز الابتسامة',
    address: 'حمص - الإنشاءات',
  ),
  _c(
    5,
    'د. سامي العلي',
    CustomerRole.doctor,
    '0944555666',
    address: 'حلب - الفرقان',
  ),
  _c(6, 'رنا خليل', CustomerRole.student, '0966333444'),
  _c(
    7,
    'مختبر النور للأسنان',
    CustomerRole.public,
    '0113334455',
    address: 'دمشق - البرامكة',
    notes: 'مختبر تعويضات',
  ),
  _c(
    8,
    'د. هالة منصور',
    CustomerRole.doctor,
    '0937888999',
    shopName: 'عيادة منصور',
    address: 'اللاذقية - الزراعة',
  ),
  _c(
    9,
    'د. ياسر عبد الله',
    CustomerRole.pharmacist,
    '0944999888',
    shopName: 'صيدلية الحياة',
    address: 'دمشق - المالكي',
  ),
]);
