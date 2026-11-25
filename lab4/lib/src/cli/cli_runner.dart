/// Консольний застосунок: розбір аргументів і виконання команд.
library;

import 'dart:io';

import 'package:args/args.dart';
import 'package:http/http.dart' as http;

import '../model/lesson.dart';
import '../model/lesson_extensions.dart';
import '../model/lesson_type.dart';
import '../model/time_utils.dart';
import '../model/weekday.dart';
import '../network/holiday_api.dart';
import '../paths.dart';
import '../storage/csv_import.dart';
import '../storage/lesson_store.dart';

/// Код завершення: успіх.
const int exitOk = 0;

/// Код завершення: неправильні аргументи командного рядка.
const int exitUsage = 64;

/// Код завершення: проблеми з файлом або даними.
const int exitData = 65;

/// Код завершення: збій мережевої взаємодії.
const int exitNetwork = 69;

/// Виконує команди консольного застосунку.
///
/// Вивід і створення HTTP-клієнта передаються ззовні, тому клас можна
/// перевіряти тестами без реальної мережі й консолі.
class CliRunner {
  /// Створює виконавця.
  ///
  /// [out] — звичайний вивід, [err] — потік помилок, [clientFactory] створює
  /// HTTP-клієнт, [clock] повертає поточний час.
  CliRunner({
    required this.out,
    required this.err,
    required this.clientFactory,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Куди писати звичайний вивід.
  final StringSink out;

  /// Куди писати повідомлення про помилки.
  final StringSink err;

  /// Створює HTTP-клієнт. Клієнт закривається після кожної команди.
  final http.Client Function() clientFactory;

  final DateTime Function() _clock;

  /// Будує розбирач аргументів: глобальні опції та три команди.
  ArgParser buildParser() {
    final importParser = ArgParser()
      ..addOption(
        'source',
        abbr: 's',
        help: 'CSV-файл із розкладом.',
        defaultsTo: defaultCsvPath,
      );
    final listParser = ArgParser()
      ..addOption('day', help: 'Лише заняття цього дня (monday або понеділок).')
      ..addOption('type', help: 'Лише заняття цього типу (лекція).');
    final holidaysParser = ArgParser()
      ..addOption('year', help: 'Рік (за замовчуванням поточний).')
      ..addOption('country', help: 'Код країни.', defaultsTo: 'UA');
    return ArgParser()
      ..addOption(
        'data',
        abbr: 'd',
        help: 'JSON-файл із розкладом.',
        defaultsTo: defaultDataPath,
      )
      ..addFlag('help', abbr: 'h', negatable: false, help: 'Показати довідку.')
      ..addCommand('import', importParser)
      ..addCommand('list', listParser)
      ..addCommand('holidays', holidaysParser);
  }

  /// Текст довідки.
  String usage() {
    final parser = buildParser();
    return 'Використання: lab4 [опції] <команда> [опції команди]\n\n'
        'Опції:\n${parser.usage}\n\n'
        'Команди:\n'
        '  import    імпортувати розклад із CSV у JSON (--source)\n'
        '  list      показати заняття (--day, --type)\n'
        '  holidays  державні свята з REST API (--year, --country)';
  }

  /// Виконує програму з аргументами [arguments] і повертає код завершення.
  Future<int> run(List<String> arguments) async {
    final ArgResults results;
    try {
      results = buildParser().parse(arguments);
    } on FormatException catch (error) {
      err
        ..writeln('Помилка: ${error.message}')
        ..writeln(usage());
      return exitUsage;
    }
    if (results.flag('help')) {
      out.writeln(usage());
      return exitOk;
    }
    final command = results.command;
    if (command == null) {
      err
        ..writeln('Не вказано команду.')
        ..writeln(usage());
      return exitUsage;
    }
    final dataPath = results.option('data') ?? defaultDataPath;
    try {
      return switch (command.name) {
        'import' => await _import(command, dataPath),
        'list' => await _list(command, dataPath),
        'holidays' => await _holidays(command, dataPath),
        _ => _unknown(command.name),
      };
    } on FileSystemException catch (error) {
      err.writeln('Помилка файлу: ${error.message} (${error.path})');
      return exitData;
    } on FormatException catch (error) {
      err.writeln('Некоректні дані: ${error.message}');
      return exitData;
    } on ApiFailure catch (error) {
      err.writeln('Помилка мережі: ${error.message}');
      return exitNetwork;
    }
  }

  int _unknown(String? name) {
    err.writeln('Невідома команда «$name».');
    return exitUsage;
  }

  Future<int> _import(ArgResults command, String dataPath) async {
    final source = command.option('source') ?? defaultCsvPath;
    final result = await importCsv(source, now: _clock());
    for (final problem in result.problems) {
      err.writeln(problem);
    }
    await JsonFileLessonStore(dataPath).save(result.lessons);
    out.writeln(
      'Імпортовано ${result.lessons.length} занять, '
      'пропущено ${result.problems.length}. Файл: $dataPath',
    );
    return exitOk;
  }

  Future<int> _list(ArgResults command, String dataPath) async {
    Iterable<Lesson> lessons = await JsonFileLessonStore(dataPath).load();
    final dayText = command.option('day');
    if (dayText != null) {
      final day = Weekday.tryParse(dayText);
      if (day == null) {
        err.writeln('Невідомий день «$dayText».');
        return exitUsage;
      }
      lessons = lessons.onDay(day);
    }
    final typeText = command.option('type');
    if (typeText != null) {
      final LessonType type;
      try {
        type = LessonType.parse(typeText);
      } on FormatException catch (error) {
        err.writeln('Помилка: ${error.message}.');
        return exitUsage;
      }
      lessons = lessons.where((lesson) => lesson.type == type);
    }
    final sorted = lessons.sortedBySchedule();
    if (sorted.isEmpty) {
      out.writeln('Занять не знайдено.');
      return exitOk;
    }
    for (final lesson in sorted) {
      out.writeln(lesson);
    }
    return exitOk;
  }

  Future<int> _holidays(ArgResults command, String dataPath) async {
    final yearText = command.option('year');
    final year = yearText == null ? _clock().year : int.tryParse(yearText);
    if (year == null) {
      err.writeln('Рік має бути числом, отримано «$yearText».');
      return exitUsage;
    }
    final country = (command.option('country') ?? 'UA').toUpperCase();
    final holidays = await _fetchHolidays(year, country);
    final lessons = await JsonFileLessonStore(dataPath).load();
    out.writeln('Державні свята $country за $year рік: ${holidays.length}');
    for (final holiday in holidays) {
      final index = holiday.date.weekday - 1;
      final String note;
      if (index < Weekday.values.length) {
        final day = Weekday.values[index];
        note =
            '${day.label}, занять за розкладом: ${lessons.onDay(day).length}';
      } else {
        note = 'вихідний';
      }
      out.writeln('${holiday.date.asIsoDate}  ${holiday.localName}  ($note)');
    }
    return exitOk;
  }

  Future<List<Holiday>> _fetchHolidays(int year, String country) async {
    final client = clientFactory();
    try {
      return await HolidayApi(client).fetch(year, country);
    } finally {
      client.close();
    }
  }
}
