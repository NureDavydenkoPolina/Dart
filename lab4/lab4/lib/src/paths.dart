/// Шляхи до файлів даних за замовчуванням.
library;

import 'package:path/path.dart' as p;

/// Файл JSON із розкладом за замовчуванням (`data/schedule.json`).
final String defaultDataPath = p.join('data', 'schedule.json');

/// Файл CSV із вхідним розкладом за замовчуванням (`data/schedule.csv`).
final String defaultCsvPath = p.join('data', 'schedule.csv');
