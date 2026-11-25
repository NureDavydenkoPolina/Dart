import 'package:lab4/lab4.dart';

const String lectureLine =
    'Програмування мовою Dart;Баличев М.Д.;лекція;понеділок;08:30;Ж-301;2026-09-01';
const String labLine =
    'Програмування мовою Dart;Баличев М.Д.;лабораторна;середа;10:10;Л-204;2026-09-01';
const String practiceLine =
    'Бази даних;Шевченко Т.М.;практика;вівторок;11:50;Л-112;2026-09-02';

/// Фіксований «поточний» час для перевірки дат.
DateTime fixedNow() => DateTime(2026, 11, 20);

Lesson lecture() => Lesson.fromCsv(lectureLine);
Lesson lab() => Lesson.fromCsv(labLine);
Lesson practice() => Lesson.fromCsv(practiceLine);
