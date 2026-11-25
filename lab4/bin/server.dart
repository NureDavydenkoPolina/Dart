import 'dart:io';

import 'package:args/args.dart';
import 'package:lab4/lab4.dart';
import 'package:shelf/shelf_io.dart' as io;

Future<void> main(List<String> arguments) async {
  final parser = ArgParser()
    ..addOption(
      'port',
      abbr: 'p',
      defaultsTo: '8080',
      help: 'Порт HTTP-сервера.',
    )
    ..addOption(
      'data',
      abbr: 'd',
      defaultsTo: defaultDataPath,
      help: 'JSON-файл із розкладом.',
    )
    ..addFlag('help', abbr: 'h', negatable: false, help: 'Показати довідку.');

  final ArgResults results;
  try {
    results = parser.parse(arguments);
  } on FormatException catch (error) {
    stderr.writeln('Помилка: ${error.message}');
    exitCode = exitUsage;
    return;
  }
  if (results.flag('help')) {
    stdout.writeln('Використання: server [опції]\n${parser.usage}');
    return;
  }
  final port = int.tryParse(results.option('port') ?? '');
  if (port == null) {
    stderr.writeln('Порт має бути числом.');
    exitCode = exitUsage;
    return;
  }
  final dataPath = results.option('data') ?? defaultDataPath;
  final handler = buildHandler(
    JsonFileLessonStore(dataPath),
    log: stdout.writeln,
  );
  final server = await io.serve(handler, InternetAddress.loopbackIPv4, port);
  stdout.writeln('Сервіс слухає http://${server.address.host}:${server.port}');
}
