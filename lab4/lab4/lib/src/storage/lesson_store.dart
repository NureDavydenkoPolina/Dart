/// Сховища занять: у пам’яті та у файлі формату JSON.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../model/lesson.dart';

/// Сховище занять. Реалізацію можна підмінити, наприклад у тестах.
abstract interface class LessonStore {
  /// Повертає всі збережені заняття.
  Future<List<Lesson>> load();

  /// Зберігає [lessons], замінюючи попередній вміст.
  Future<void> save(List<Lesson> lessons);
}

/// Сховище в оперативній пам’яті. Дані зникають разом із програмою.
class MemoryLessonStore implements LessonStore {
  /// Створює сховище з початковим вмістом [initial].
  MemoryLessonStore([Iterable<Lesson> initial = const []])
    : _lessons = List<Lesson>.of(initial);

  final List<Lesson> _lessons;

  @override
  Future<List<Lesson>> load() async => List<Lesson>.of(_lessons);

  @override
  Future<void> save(List<Lesson> lessons) async {
    final copy = List<Lesson>.of(lessons);
    _lessons
      ..clear()
      ..addAll(copy);
  }
}

/// Сховище у файлі формату JSON: `{"lessons": [ ... ]}`.
class JsonFileLessonStore implements LessonStore {
  /// Створює сховище, яке працює з файлом за шляхом [path].
  JsonFileLessonStore(this.path);

  /// Створює сховище з файлом [fileName] у каталозі [directory].
  ///
  /// Шлях будується через `p.join`, а не конкатенацією рядків.
  JsonFileLessonStore.inDirectory(
    String directory, {
    String fileName = 'schedule.json',
  }) : path = p.join(directory, fileName);

  /// Шлях до файлу.
  final String path;

  /// Читає файл. Якщо файлу немає, повертає порожній список.
  ///
  /// Кидає [FormatException], якщо вміст не схожий на збережений розклад.
  @override
  Future<List<Lesson>> load() async {
    final file = File(path);
    if (!await file.exists()) return [];
    final decoded = jsonDecode(await file.readAsString());
    if (decoded case {'lessons': final List<Object?> items}) {
      return [for (final item in items) Lesson.fromJson(_asObject(item))];
    }
    throw const FormatException('очікувався об’єкт із полем «lessons»');
  }

  @override
  Future<void> save(List<Lesson> lessons) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    const encoder = JsonEncoder.withIndent('  ');
    final text = encoder.convert({
      'lessons': [for (final lesson in lessons) lesson.toJson()],
    });
    await file.writeAsString('$text\n');
  }
}

Map<String, Object?> _asObject(Object? value) {
  if (value is Map<String, Object?>) return value;
  throw const FormatException('елемент списку має бути JSON-об’єктом');
}
