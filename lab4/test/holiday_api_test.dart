import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lab4/lab4.dart';
import 'package:test/test.dart';

http.Response jsonOk(String body) => http.Response.bytes(
  utf8.encode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  group('HolidayApi', () {
    test('перетворює відповідь на список свят і кодує адресу', () async {
      Uri? requested;
      final client = MockClient((request) async {
        requested = request.url;
        return jsonOk(
          '[{"date":"2026-01-01","localName":"Новий рік","name":"New Year"}]',
        );
      });

      final holidays = await HolidayApi(client).fetch(2026, 'UA');

      expect(holidays.single.localName, 'Новий рік');
      expect(holidays.single.date, DateTime(2026, 1, 1));
      expect(requested?.path, endsWith('/PublicHolidays/2026/UA'));
    });

    test('код відповіді не 2xx дає BadStatus', () async {
      final client = MockClient((request) async => http.Response('', 503));

      await expectLater(
        HolidayApi(client).fetch(2026, 'UA'),
        throwsA(isA<BadStatus>().having((e) => e.statusCode, 'код', 503)),
      );
    });

    test('некоректне тіло дає BadPayload', () async {
      final client = MockClient((request) async => jsonOk('не json'));

      await expectLater(
        HolidayApi(client).fetch(2026, 'UA'),
        throwsA(isA<BadPayload>()),
      );
    });

    test('об’єкт без потрібного поля дає BadPayload', () async {
      final client = MockClient((request) async => jsonOk('[{"date":1}]'));

      await expectLater(
        HolidayApi(client).fetch(2026, 'UA'),
        throwsA(isA<BadPayload>()),
      );
    });

    test('відсутність з’єднання дає ConnectionFailure', () async {
      final client = MockClient(
        (request) async => throw http.ClientException('немає мережі'),
      );

      await expectLater(
        HolidayApi(client).fetch(2026, 'UA'),
        throwsA(isA<ConnectionFailure>()),
      );
    });
  });
}
