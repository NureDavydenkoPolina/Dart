/// Клієнт зовнішнього REST API державних свят (Nager.Date).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Державне свято.
class Holiday {
  /// Створює свято з датою [date] та назвами [localName] і [name].
  const Holiday(this.date, this.localName, this.name);

  /// Створює свято зі структури, яку повернув `jsonDecode`.
  ///
  /// Кидає [FormatException], якщо поле відсутнє або має неправильний тип.
  factory Holiday.fromJson(Map<String, Object?> json) {
    final dateText = _requireText(json, 'date');
    final date = DateTime.tryParse(dateText);
    if (date == null) {
      throw FormatException('некоректна дата «$dateText»');
    }
    return Holiday(
      date,
      _requireText(json, 'localName'),
      _requireText(json, 'name'),
    );
  }

  /// Дата свята.
  final DateTime date;

  /// Назва свята українською.
  final String localName;

  /// Назва свята англійською.
  final String name;

  @override
  String toString() => '$localName ($name)';
}

String _requireText(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is String) return value;
  throw FormatException('поле «$key» має бути рядком');
}

/// Розбирає тіло відповіді API у список свят.
///
/// Кидає [FormatException], якщо тіло не є JSON-масивом об’єктів зі свят.
List<Holiday> parseHolidays(String body) {
  final decoded = jsonDecode(body);
  if (decoded is! List<Object?>) {
    throw const FormatException('очікувався JSON-масив');
  }
  return [
    for (final item in decoded)
      if (item is Map<String, Object?>)
        Holiday.fromJson(item)
      else
        throw const FormatException('елемент масиву має бути JSON-об’єктом'),
  ];
}

/// Помилка взаємодії із зовнішнім API. Запечатаний клас: три рівні відмов.
sealed class ApiFailure implements Exception {
  /// Створює помилку з описом [message].
  ApiFailure(this.message);

  /// Опис помилки.
  final String message;

  @override
  String toString() => message;
}

/// Немає з’єднання: `SocketException`, `ClientException`, перевищено час.
final class ConnectionFailure extends ApiFailure {
  /// Створює помилку з’єднання з описом [message].
  ConnectionFailure(super.message);
}

/// Сервер відповів кодом, відмінним від 2xx.
final class BadStatus extends ApiFailure {
  /// Створює помилку для коду відповіді [statusCode].
  BadStatus(this.statusCode) : super('сервер відповів кодом $statusCode');

  /// Код відповіді.
  final int statusCode;
}

/// Тіло відповіді некоректне: `FormatException`.
final class BadPayload extends ApiFailure {
  /// Створює помилку тіла відповіді з описом [message].
  BadPayload(super.message);
}

/// Клієнт API державних свят.
///
/// Клієнт [http.Client] передається ззовні, тому в тестах його підміняють
/// на `MockClient`.
class HolidayApi {
  /// Створює клієнт, який надсилає запити через [_client].
  HolidayApi(
    this._client, {
    this._baseUrl = 'https://date.nager.at/api/v3',
    this.timeout = const Duration(seconds: 10),
  });

  final http.Client _client;
  final String _baseUrl;

  /// Час очікування відповіді.
  final Duration timeout;

  /// Завантажує державні свята країни [country] за рік [year].
  ///
  /// Кидає [ConnectionFailure], [BadStatus] або [BadPayload].
  Future<List<Holiday>> fetch(int year, String country) async {
    final uri = Uri.parse(
      '$_baseUrl/PublicHolidays/$year/${Uri.encodeComponent(country)}',
    );
    final http.Response response;
    try {
      response = await _client.get(uri).timeout(timeout);
    } on SocketException catch (error) {
      throw ConnectionFailure('немає з’єднання: ${error.message}');
    } on http.ClientException catch (error) {
      throw ConnectionFailure('немає з’єднання: ${error.message}');
    } on TimeoutException {
      throw ConnectionFailure('перевищено час очікування відповіді');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw BadStatus(response.statusCode);
    }
    try {
      return parseHolidays(utf8.decode(response.bodyBytes));
    } on FormatException catch (error) {
      throw BadPayload('некоректне тіло відповіді: ${error.message}');
    }
  }
}
