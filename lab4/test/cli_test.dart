import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lab4/lab4.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  group('CliRunner', () {
    late Directory dir;
    late StringBuffer out;
    late StringBuffer err;
    late String dataPath;
    late String csvPath;

    CliRunner makeRunner({http.Client Function()? clientFactory}) => CliRunner(
      out: out,
      err: err,
      clientFactory:
          clientFactory ??
          () => MockClient((request) async => http.Response('', 500)),
      clock: fixedNow,
    );

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('lab4_cli_');
      out = StringBuffer();
      err = StringBuffer();
      dataPath = p.join(dir.path, 'schedule.json');
      csvPath = p.join(dir.path, 'schedule.csv');
      await File(csvPath)
          .writeAsString([lectureLine, labLine, practiceLine].join('\n'));
    });

    tearDown(() async {
      await dir.delete(recursive: true);
    });

    test('--help друкує довідку й повертає 0', () async {
      final code = await makeRunner().run(['--help']);

      expect(code, exitOk);
      expect(out.toString(), contains('Команди'));
    });

    test('невідома опція дає код 64 і повідомлення в err', () async {
      final code = await makeRunner().run(['--nope']);

      expect(code, exitUsage);
      expect(err.toString(), contains('Помилка'));
    });

    test('без команди повертає 64', () async {
      final code = await makeRunner().run([]);

      expect(code, exitUsage);
    });

    test('import створює JSON, а list фільтрує за днем', () async {
      final importCode = await makeRunner().run([
        '--data',
        dataPath,
        'import',
        '--source',
        csvPath,
      ]);
      final listCode = await makeRunner().run([
        '--data',
        dataPath,
        'list',
        '--day',
        'monday',
      ]);

      expect(importCode, exitOk);
      expect(listCode, exitOk);
      expect(out.toString(), contains('Імпортовано 3 занять'));
      expect(out.toString(), contains('Програмування мовою Dart'));
      expect(out.toString(), isNot(contains('Бази даних')));
    });

    test('list з невідомим днем повертає 64', () async {
      final code = await makeRunner().run([
        '--data',
        dataPath,
        'list',
        '--day',
        'sunday',
      ]);

      expect(code, exitUsage);
    });

    test('import без файлу повертає 65 і пише в err', () async {
      final code = await makeRunner().run([
        '--data',
        dataPath,
        'import',
        '--source',
        p.join(dir.path, 'none.csv'),
      ]);

      expect(code, exitData);
      expect(err.toString(), contains('Помилка файлу'));
    });

    test('holidays друкує свята з API', () async {
      final runner = makeRunner(
        clientFactory: () => MockClient(
          (request) async => http.Response.bytes(
            utf8.encode(
              '[{"date":"2026-01-01","localName":"Новий рік","name":"New Year"}]',
            ),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );

      final code = await runner.run(['--data', dataPath, 'holidays']);

      expect(code, exitOk);
      expect(out.toString(), contains('Новий рік'));
      expect(out.toString(), contains('четвер'));
    });

    test('holidays при збої мережі повертає 69', () async {
      final runner = makeRunner(
        clientFactory: () => MockClient(
          (request) async => throw http.ClientException('немає мережі'),
        ),
      );

      final code = await runner.run(['--data', dataPath, 'holidays']);

      expect(code, exitNetwork);
      expect(err.toString(), contains('Помилка мережі'));
    });
  });
}
