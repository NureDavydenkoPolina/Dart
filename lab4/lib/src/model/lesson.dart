/// Заняття розкладу: незмінний клас-сутність.
library;

import 'entity.dart';
import 'lesson_type.dart';
import 'time_utils.dart';
import 'weekday.dart';

/// Роздільник полів у рядку CSV.
const String fieldSeparator = ';';

/// Кількість полів у правильному рядку.
const int fieldCount = 7;

/// Тривалість одного заняття (пари) у хвилинах.
const int lessonDurationMinutes = 90;

/// Найраніший допустимий початок заняття (08:00) у хвилинах від півночі.
const int earliestStartMinutes = 8 * minutesInHour;

/// Найпізніший допустимий початок заняття (19:00) у хвилинах від півночі.
const int latestStartMinutes = 19 * minutesInHour;

/// Заняття: дисципліна, викладач, тип, день, початок, аудиторія, дата запису.
///
/// Об’єкт незмінний: усі поля `final`. Початок зберігається в хвилинах
/// від півночі. Поля оголошено в первинному конструкторі.
class const Lesson(
  final String subject,
  final String teacher,
  final LessonType type,
  final Weekday day,
  final int startMinutes,
  final String room,
  final DateTime addedOn,
) extends Entity with Printable {
  static final Map<String, Lesson> _cache = {};

  /// Розбирає рядок CSV у заняття.
  ///
  /// Кидає [FormatException], якщо рядок пошкоджений.
  factory Lesson.fromCsv(String line) {
    final fields = line.split(fieldSeparator).map((f) => f.trim()).toList();
    if (fields.length != fieldCount) {
      throw FormatException(
        'очікувалось $fieldCount полів, знайдено ${fields.length}',
      );
    }
    final [subject, teacher, typeText, dayText, timeText, room, dateText] =
        fields;
    if (subject.isEmpty || teacher.isEmpty || room.isEmpty) {
      throw const FormatException('порожнє обов’язкове поле');
    }
    final day = Weekday.tryParse(dayText);
    if (day == null) {
      throw FormatException('невідомий день «$dayText»');
    }
    final start = parseClock(timeText);
    if (start == null) {
      throw FormatException('час «$timeText» не схожий на ГГ:ХХ');
    }
    final addedOn = DateTime.tryParse(dateText);
    // tryParse переносить надлишок (2026-13-45 стає 2027-02-14),
    // тому порівнюємо відформатовану дату з вхідним рядком.
    if (addedOn == null || addedOn.asIsoDate != dateText) {
      throw FormatException('некоректна дата «$dateText»');
    }
    return Lesson(
      subject,
      teacher,
      LessonType.parse(typeText),
      day,
      start,
      room,
      addedOn,
    );
  }

  /// Те саме, що [Lesson.fromCsv], але для однакового рядка повертає
  /// вже створений об’єкт.
  factory Lesson.cached(String line) =>
      _cache.putIfAbsent(line.trim(), () => Lesson.fromCsv(line));

  @override
  String get id => '${day.name}-${startMinutes.asClock}-$room';

  /// Тривалість заняття в хвилинах.
  int get durationMinutes => lessonDurationMinutes;

  /// Час закінчення в хвилинах від півночі.
  int get endMinutes => startMinutes + durationMinutes;

  /// Проміжок часу у форматі `ГГ:ХХ–ГГ:ХХ`.
  String get timeRange => '${startMinutes.asClock}–${endMinutes.asClock}';

  /// Перевіряє значення й повертає список порушень.
  ///
  /// Порожній список означає, що заняття коректне. Дата [now] потрібна,
  /// щоб відсікти дати з майбутнього.
  List<String> validate({required DateTime now}) => [
    if (startMinutes < earliestStartMinutes ||
        startMinutes > latestStartMinutes)
      'початок ${startMinutes.asClock} поза межами '
          '${earliestStartMinutes.asClock}–${latestStartMinutes.asClock}',
    if (addedOn.isAfter(now)) 'дата запису ${addedOn.asIsoDate} у майбутньому',
  ];

  /// Вік запису в днях відносно [now].
  int ageInDays({required DateTime now}) => now.difference(addedOn).inDays;

  /// Перетворює заняття на структуру, придатну для `jsonEncode`.
  Map<String, Object?> toJson() => {
    'subject': subject,
    'teacher': teacher,
    'type': type.label,
    'day': day.name,
    'startMinutes': startMinutes,
    'room': room,
    'addedOn': addedOn.asIsoDate,
  };

  /// Створює заняття зі структури, яку повернув `jsonDecode`.
  ///
  /// Тип кожного поля перевіряється явно. Кидає [FormatException], якщо поле
  /// відсутнє, має неправильний тип або неприпустиме значення.
  factory Lesson.fromJson(Map<String, Object?> json) {
    final day = Weekday.tryParse(_requireText(json, 'day'));
    if (day == null) {
      throw FormatException('невідомий день «${json['day']}»');
    }
    final startMinutes = json['startMinutes'];
    if (startMinutes is! int) {
      throw const FormatException('поле «startMinutes» має бути цілим числом');
    }
    final dateText = _requireText(json, 'addedOn');
    final addedOn = DateTime.tryParse(dateText);
    if (addedOn == null || addedOn.asIsoDate != dateText) {
      throw FormatException('некоректна дата «$dateText»');
    }
    return Lesson(
      _requireText(json, 'subject'),
      _requireText(json, 'teacher'),
      LessonType.parse(_requireText(json, 'type')),
      day,
      startMinutes,
      _requireText(json, 'room'),
      addedOn,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Lesson &&
      other.subject == subject &&
      other.teacher == teacher &&
      other.type == type &&
      other.day == day &&
      other.startMinutes == startMinutes &&
      other.room == room &&
      other.addedOn == addedOn;

  @override
  int get hashCode =>
      Object.hash(subject, teacher, type, day, startMinutes, room, addedOn);

  @override
  String toString() =>
      '${day.label} $timeRange · ${type.label} · $subject · $room';
}

/// Повертає текстове поле [key] або кидає [FormatException].
String _requireText(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is String) return value;
  throw FormatException('поле «$key» має бути рядком');
}
