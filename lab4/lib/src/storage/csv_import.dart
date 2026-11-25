/// Імпорт розкладу з великого текстового файлу CSV.
library;

import 'dart:convert';
import 'dart:io';

import '../model/lesson.dart';

/// Читає файл [path] по рядках, не завантажуючи його в пам’ять цілком.
///
/// Конвеєр: `openRead` дає байти, `utf8.decoder` перетворює їх на текст,
/// `LineSplitter` ділить текст на рядки.
Stream<String> readLines(String path) =>
    File(path)
        .openRead()
        .transform(utf8.decoder)
        .transform(const LineSplitter());

/// Результат імпорту: коректні заняття та опис проблемних рядків.
typedef ImportResult = ({List<Lesson> lessons, List<String> problems});

/// Імпортує заняття з файлу CSV за шляхом [path].
///
/// Порожні рядки та рядки, що починаються з `#`, пропускаються. Дата [now]
/// потрібна, щоб відсікти дати з майбутнього.
Future<ImportResult> importCsv(String path, {required DateTime now}) async {
  final lessons = <Lesson>[];
  final problems = <String>[];
  var number = 0;
  await for (final line in readLines(path)) {
    number++;
    if (line.trim().isEmpty || line.startsWith('#')) continue;
    try {
      final lesson = Lesson.fromCsv(line);
      final violations = lesson.validate(now: now);
      if (violations.isEmpty) {
        lessons.add(lesson);
      } else {
        problems.add('рядок $number: ${violations.join(', ')}');
      }
    } on FormatException catch (error) {
      problems.add('рядок $number: ${error.message}');
    }
  }
  return (lessons: lessons, problems: problems);
}
