import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:lab4/lab4.dart';

Future<void> main(List<String> arguments) async {
  final runner = CliRunner(
    out: stdout,
    err: stderr,
    clientFactory: http.Client.new,
  );
  exitCode = await runner.run(arguments);
}
