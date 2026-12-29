/// The plurals of the usual packaging units, which the server names in the
/// singular. A unit that is not here keeps its name for every number.
const _plurals = {
  'قطعة': 'قطع',
  'علبة': 'علب',
  'كيس': 'أكياس',
  'عبوة': 'عبوات',
  'زوج': 'أزواج',
  'لفة': 'لفات',
  'صندوق': 'صناديق',
  'كرتونة': 'كراتين',
  'مشط': 'أمشاط',
};

/// [unit] as it is said after [count]: the plural from 3 to 10 ("4 علب",
/// also 103 to 110), else the name as it is ("2 علبة", "43 قطعة").
String unitWord(String unit, int count) {
  final rest = count.abs() % 100;
  return rest >= 3 && rest <= 10 ? _plurals[unit.trim()] ?? unit : unit;
}
