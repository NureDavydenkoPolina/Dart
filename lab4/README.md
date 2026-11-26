# Лабораторна робота 4 (Dart)

Давиденко П.І., група ПЗПІ-23-3. Варіант 4: «Розклад занять групи».

Це завершення наскрізного проєкту. Модель розкладу з лабораторних 2 і 3 тепер лежить у пакеті канонічної структури. Застосунок вміє читати CSV, зберігати розклад у JSON, брати дані з зовнішнього REST API і віддавати розклад через власний HTTP-сервіс.

## Як запустити

```bash
dart pub get
dart format .
dart analyze
dart test
```

Консольний застосунок:

```bash
dart run bin/lab4.dart --help
dart run bin/lab4.dart import
dart run bin/lab4.dart list --day monday
dart run bin/lab4.dart list --type лекція
dart run bin/lab4.dart holidays --year 2026 --country UA
```

HTTP-сервіс:

```bash
dart run bin/server.dart --port 8080
curl http://localhost:8080/items
curl "http://localhost:8080/items?day=monday"
curl http://localhost:8080/items/missing
curl -X POST http://localhost:8080/items -H "content-type: application/json" -d '{"subject":"Фізика","teacher":"Іваненко І.І.","type":"лекція","day":"friday","startMinutes":690,"room":"Ж-101","addedOn":"2026-09-05"}'
```

Скомпільований застосунок:

```bash
mkdir -p build
dart compile exe bin/lab4.dart -o build/lab4.exe
```

Потрібен Dart SDK 3.13 або новіший.

## Структура проєкту

```
bin/lab4.dart                      точка входу консольного застосунку
bin/server.dart                    точка входу HTTP-сервісу
lib/lab4.dart                      фасад з директивами export
lib/src/model/                     Lesson, Weekday, LessonType, розширення
lib/src/storage/                   LessonStore, JSON-файл, імпорт CSV
lib/src/network/                   клієнт API свят, типи помилок
lib/src/cli/                       CliRunner, розбір аргументів
lib/src/service/                   обробники shelf, Middleware
data/schedule.csv                  вхідні дані
test/                              модульні тести
```

Логіка лежить у `lib/`, бо код із `bin/` неможливо імпортувати, а отже, і протестувати. У `bin/` залишилось лише створення залежностей і запуск. Реалізація прихована в `lib/src/`, а назовні видно тільки те, що експортує фасад `lib/lab4.dart`.

## Вибір рішень

Сховище. Інтерфейс `LessonStore` з методами `load` і `save` має дві реалізації: `MemoryLessonStore` для тестів і `JsonFileLessonStore` для файлу. Консольна програма й HTTP-сервіс працюють з інтерфейсом, тому тест підставляє сховище в пам’яті.

JSON. Методи `toJson` і `fromJson` написано вручну, без кодогенерації. Результат `jsonDecode` має тип `Object?`, тому `fromJson` перевіряє тип кожного поля й кидає `FormatException` з поясненням. Звичайне приведення `as String` кидало б `TypeError`, який не є помилкою даних. День зберігається як ім’я константи (`monday`), тип як назва (`лекція`), дата як `РРРР-ММ-ДД`.

Файли. Шляхи будуються через `p.join`. Вхідний CSV читається через `openRead()` з конвеєром `utf8.decoder` і `LineSplitter`, тому файл не завантажується в пам’ять цілком.

Зовнішній API. Для даних узято Nager.Date (державні свята): сервіс відкритий, ключ не потрібен, а свята впливають на розклад. Команда `holidays` показує, на який день тижня припадає свято і скільки занять у цей день за розкладом.

Мережа. Клієнт `http.Client` передається у `HolidayApi` ззовні, тому тести підставляють `MockClient`. Три рівні відмов мають свої типи: `ConnectionFailure` (немає з’єднання), `BadStatus` (код не 2xx) і `BadPayload` (некоректне тіло). Клієнт закривається у блоці `finally`.

Коди завершення. 0 — успіх, 64 — неправильні аргументи, 65 — проблема з файлом або даними, 69 — збій мережі. Помилки йдуть у `stderr`.

HTTP-сервіс. Три маршрути: `GET /items` з фільтрами `day` і `type`, `GET /items/<id>` з відповіддю 404 і `POST /items` з відповіддю 400 на некоректне тіло. Для дубліката повертається 409, для створеного заняття 201. Усі відповіді мають `content-type: application/json; charset=utf-8`. Проміжний обробник `requestLogger` журналює метод, шлях, код відповіді та час.

## Залежності з pub.dev

Пакети нижче лежать у `dependencies`, бо потрібні застосунку під час роботи.

### args

Навіщо. Розбір аргументів командного рядка: команди, опції, довідка.

Альтернативи. Ручний розбір `List<String>` або `package:cli_script`. Ручний розбір не дає довідки й перевірки опцій, а `cli_script` зайвий для трьох команд.

### http

Навіщо. HTTP-клієнт для запитів до зовнішнього API. Його `MockClient` дозволяє підміняти мережу в тестах.

Альтернативи. `dart:io` `HttpClient` і `package:dio`. `HttpClient` низькорівневий, а `dio` має більше можливостей, ніж потрібно для одного GET.

### path

Навіщо. Побудова шляхів через `p.join` без ручної роботи з роздільниками.

Альтернативи. Конкатенація рядків. Вона ламається на різних платформах.

### shelf

Навіщо. Основа HTTP-сервісу: `Request`, `Response`, `Pipeline`, `Middleware`.

Альтернативи. `dart:io` `HttpServer` напряму, `package:dart_frog`, `package:serverpod`. Завдання прямо вимагає shelf.

### shelf_router

Навіщо. Маршрути з параметрами (`/items/<id>`).

Альтернативи. Ручний розбір шляху в одному обробнику. Це заплутує код.

Нижче dev-залежності, бо потрібні лише під час розробки.

### lints

Навіщо. Правила для `dart analyze` (`recommended.yaml`).

Альтернативи. `flutter_lints`, `very_good_analysis`.

### test

Навіщо. Модульні тести. Вона в `dev_dependencies`, бо застосунку під час роботи тести не потрібні, а користувач пакета не має їх завантажувати.

Альтернативи. `package:checks`. Для цієї роботи вистачає `expect` і матчерів.

Що розглядалося й не підключено:

- `json_serializable` для кодогенерації JSON. Не потрібен: у завданні кодогенерація не застосовується.
- `intl` для форматування дат. Не потрібен: вистачає `toIso8601String()`.
- `mockito`. Не потрібен: `MockClient` і `MemoryLessonStore` замінюють моки.

Файл `pubspec.lock` закомічено, бо це застосунок, а не бібліотека: так збірка відтворюється.

## Використання `!`, `late`, `dynamic`

У `lib/` і `bin/` не використовуються взагалі. У тестах `late` стоїть у змінних, які заповнює `setUp`.

## Вивід `dart analyze`

![alt text](image.png)

## Вивід `dart test`

![alt text](image-1.png)
