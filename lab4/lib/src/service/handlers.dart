/// Обробники HTTP-сервісу розкладу на основі пакета shelf.
library;

import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../model/lesson.dart';
import '../model/lesson_extensions.dart';
import '../model/lesson_type.dart';
import '../model/weekday.dart';
import '../storage/lesson_store.dart';

/// Заголовки JSON-відповідей. Кодування UTF-8 вказано явно.
const Map<String, String> jsonHeaders = {
  'content-type': 'application/json; charset=utf-8',
};

/// Будує JSON-відповідь із кодом [status] і тілом [body].
Response jsonResponse(int status, Object? body) =>
    Response(status, body: jsonEncode(body), headers: jsonHeaders);

Response _error(int status, String message) =>
    jsonResponse(status, {'error': message});

/// Будує маршрутизатор сервісу над сховищем [store].
///
/// Маршрути: `GET /items` (фільтри `day` і `type`), `GET /items/<id>`
/// (404, якщо заняття немає) і `POST /items` (400 на некоректне тіло,
/// 409 для дубліката). Годинник [clock] потрібен для перевірки дат у тестах.
Router buildRouter(LessonStore store, {DateTime Function()? clock}) {
  final now = clock ?? DateTime.now;
  final router = Router(
    notFoundHandler: (Request request) => _error(404, 'маршрут не знайдено'),
  );

  router.get('/items', (Request request) async {
    final params = request.url.queryParameters;
    Iterable<Lesson> lessons = await store.load();
    final dayText = params['day'];
    if (dayText != null) {
      final day = Weekday.tryParse(dayText);
      if (day == null) return _error(400, 'невідомий день «$dayText»');
      lessons = lessons.onDay(day);
    }
    final typeText = params['type'];
    if (typeText != null) {
      final LessonType type;
      try {
        type = LessonType.parse(typeText);
      } on FormatException catch (error) {
        return _error(400, error.message);
      }
      lessons = lessons.where((lesson) => lesson.type == type);
    }
    return jsonResponse(200, [
      for (final lesson in lessons.sortedBySchedule()) lesson.toJson(),
    ]);
  });

  router.get('/items/<rawId>', (Request request, String rawId) async {
    // pathSegments вже містить декодований ідентифікатор.
    final id = request.url.pathSegments.last;
    final lessons = await store.load();
    final lesson = lessons.where((item) => item.id == id).firstOrNull;
    if (lesson == null) return _error(404, 'заняття «$id» не знайдено');
    return jsonResponse(200, lesson.toJson());
  });

  router.post('/items', (Request request) async {
    final Lesson lesson;
    try {
      final decoded = jsonDecode(await request.readAsString());
      if (decoded is! Map<String, Object?>) {
        throw const FormatException('очікувався JSON-об’єкт');
      }
      lesson = Lesson.fromJson(decoded);
    } on FormatException catch (error) {
      return _error(400, error.message);
    }
    final violations = lesson.validate(now: now());
    if (violations.isNotEmpty) return _error(400, violations.join('; '));
    final lessons = await store.load();
    if (lessons.any((item) => item.id == lesson.id)) {
      return _error(409, 'заняття «${lesson.id}» уже існує');
    }
    await store.save([...lessons, lesson]);
    return jsonResponse(201, lesson.toJson());
  });

  return router;
}

/// Проміжний обробник: журналює метод, шлях, код відповіді та час.
Middleware requestLogger(void Function(String line) log) {
  return (Handler inner) {
    return (Request request) async {
      final watch = Stopwatch()..start();
      final response = await inner(request);
      watch.stop();
      log(
        '${request.method} /${request.url} -> ${response.statusCode} '
        '(${watch.elapsedMilliseconds} мс)',
      );
      return response;
    };
  };
}

/// Будує повний обробник: журналювання та маршрути над сховищем [store].
Handler buildHandler(
  LessonStore store, {
  void Function(String line)? log,
  DateTime Function()? clock,
}) {
  return const Pipeline()
      .addMiddleware(requestLogger(log ?? (line) {}))
      .addHandler(buildRouter(store, clock: clock).call);
}
