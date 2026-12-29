import 'package:dental_warehouse/core/logic/business/stock/unit_words.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the plural from 3 to 10, also after a hundred; else the name', () {
    for (final (count, word) in [
      (0, 'علبة'),
      (1, 'علبة'),
      (2, 'علبة'),
      (3, 'علب'),
      (10, 'علب'),
      (11, 'علبة'),
      (43, 'علبة'),
      (102, 'علبة'),
      (105, 'علب'),
      (-4, 'علب'),
    ]) {
      expect(unitWord('علبة', count), word, reason: '$count');
    }
  });

  test('every unit of the server has its plural; another keeps its name', () {
    for (final (unit, plural) in [
      ('قطعة', 'قطع'),
      ('كيس', 'أكياس'),
      ('عبوة', 'عبوات'),
      ('زوج', 'أزواج'),
      ('لفة', 'لفات'),
      ('صندوق', 'صناديق'),
      ('كرتونة', 'كراتين'),
      ('مشط', 'أمشاط'),
      ('ربطة', 'ربطة'),
    ]) {
      expect(unitWord(unit, 4), plural);
    }
  });
}
