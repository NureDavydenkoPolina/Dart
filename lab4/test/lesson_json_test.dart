import 'package:lab4/lab4.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  group('Lesson JSON', () {
    test('toJson і fromJson дають рівне заняття', () {
      final original = lecture();

      final restored = Lesson.fromJson(original.toJson());

      expect(restored, original);
    });

    test('toJson записує день як ім’я константи, а тип як назву', () {
      final json = lecture().toJson();

      expect(json['day'], 'monday');
      expect(json['type'], 'лекція');
      expect(json['startMinutes'], 510);
      expect(json['addedOn'], '2026-09-01');
    });

    test('fromJson кидає FormatException, якщо поля немає', () {
      final json = lecture().toJson()..remove('room');

      expect(() => Lesson.fromJson(json), throwsFormatException);
    });

    test('fromJson кидає FormatException для поля неправильного типу', () {
      final json = lecture().toJson()..['startMinutes'] = '08:30';

      expect(() => Lesson.fromJson(json), throwsFormatException);
    });

    test('fromJson відхиляє неіснуючу дату', () {
      final json = lecture().toJson()..['addedOn'] = '2026-13-45';

      expect(() => Lesson.fromJson(json), throwsFormatException);
    });
  });
}
