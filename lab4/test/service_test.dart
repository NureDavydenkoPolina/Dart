import 'dart:convert';

import 'package:lab4/lab4.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

Request get(String path) => Request('GET', Uri.parse('http://localhost$path'));

Request post(String body) =>
    Request('POST', Uri.parse('http://localhost/items'), body: body);

Future<Object?> bodyOf(Response response) async =>
    jsonDecode(await response.readAsString());

void main() {
  group('HTTP-сервіс', () {
    late MemoryLessonStore store;
    late Handler handler;

    setUp(() {
      store = MemoryLessonStore([lecture(), lab(), practice()]);
      handler = buildHandler(store, clock: fixedNow);
    });

    test('GET /items повертає всі заняття в UTF-8', () async {
      final response = await handler(get('/items'));

      expect(response.statusCode, 200);
      expect(
        response.headers['content-type'],
        'application/json; charset=utf-8',
      );
      expect(await bodyOf(response), hasLength(3));
    });

    test('GET /items?day=monday фільтрує за днем', () async {
      final response = await handler(get('/items?day=monday'));

      final items = await bodyOf(response) as List<Object?>;
      expect(items, hasLength(1));
    });

    test('GET /items?type= фільтрує за типом, закодованим у URL', () async {
      final type = Uri.encodeQueryComponent('практика');

      final response = await handler(get('/items?type=$type'));

      expect(await bodyOf(response), hasLength(1));
    });

    test('GET /items з невідомим днем дає 400', () async {
      final response = await handler(get('/items?day=sunday'));

      expect(response.statusCode, 400);
    });

    test('GET /items/<id> повертає заняття', () async {
      final id = Uri.encodeComponent(lecture().id);

      final response = await handler(get('/items/$id'));

      expect(response.statusCode, 200);
      final json = await bodyOf(response) as Map<String, Object?>;
      expect(json['subject'], 'Програмування мовою Dart');
    });

    test('GET /items/<id> для відсутнього заняття дає 404', () async {
      final response = await handler(get('/items/missing'));

      expect(response.statusCode, 404);
    });

    test('POST /items створює заняття й повертає 201', () async {
      final newLesson = Lesson.fromCsv(
        'Англійська мова;Бондаренко Л.С.;практика;п’ятниця;08:30;Г-305;2026-09-03',
      );

      final response = await handler(post(jsonEncode(newLesson.toJson())));

      expect(response.statusCode, 201);
      expect(await store.load(), hasLength(4));
    });

    test('POST /items з некоректним тілом дає 400', () async {
      final response = await handler(post('це не JSON'));

      expect(response.statusCode, 400);
      expect(await store.load(), hasLength(3));
    });

    test('POST /items без обов’язкового поля дає 400', () async {
      final json = lecture().toJson()..remove('teacher');

      final response = await handler(post(jsonEncode(json)));

      expect(response.statusCode, 400);
    });

    test('POST /items з дублікатом дає 409', () async {
      final response = await handler(post(jsonEncode(lecture().toJson())));

      expect(response.statusCode, 409);
    });

    test('невідомий маршрут дає 404 у форматі JSON', () async {
      final response = await handler(get('/nothing'));

      expect(response.statusCode, 404);
      expect(await bodyOf(response), containsPair('error', isA<String>()));
    });

    test('проміжний обробник журналює запит', () async {
      final lines = <String>[];
      final logged = buildHandler(store, log: lines.add, clock: fixedNow);

      await logged(get('/items'));

      expect(lines.single, startsWith('GET /items -> 200'));
    });
  });
}
