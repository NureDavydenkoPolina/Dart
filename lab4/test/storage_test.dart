import 'dart:io';

import 'package:lab4/lab4.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  group('сховища', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('lab4_storage_');
    });

    tearDown(() async {
      await dir.delete(recursive: true);
    });

    test('JsonFileLessonStore зберігає й читає заняття', () async {
      final store = JsonFileLessonStore.inDirectory(dir.path);

      await store.save([lecture(), lab()]);

      expect(await store.load(), [lecture(), lab()]);
    });

    test('відсутній файл дає порожній список', () async {
      final store = JsonFileLessonStore(p.join(dir.path, 'none.json'));

      expect(await store.load(), isEmpty);
    });

    test('пошкоджений файл кидає FormatException', () async {
      final path = p.join(dir.path, 'bad.json');
      await File(path).writeAsString('{"items": []}');

      await expectLater(
        JsonFileLessonStore(path).load(),
        throwsFormatException,
      );
    });

    test('MemoryLessonStore повертає копію даних', () async {
      final store = MemoryLessonStore([lecture()]);

      final first = await store.load();
      first.add(lab());

      expect(await store.load(), hasLength(1));
    });

    test('importCsv читає файл по рядках і збирає проблеми', () async {
      final path = p.join(dir.path, 'in.csv');
      await File(path).writeAsString(
        [
          '# коментар',
          lectureLine,
          '',
          'Невірний;рядок',
          practiceLine,
        ].join('\n'),
      );

      final result = await importCsv(path, now: fixedNow());

      expect(result.lessons, [lecture(), practice()]);
      expect(result.problems, hasLength(1));
      expect(result.problems.single, startsWith('рядок 4'));
    });

    test('importCsv кидає FileSystemException, якщо файлу немає', () async {
      await expectLater(
        importCsv(p.join(dir.path, 'none.csv'), now: fixedNow()),
        throwsA(isA<FileSystemException>()),
      );
    });
  });
}
