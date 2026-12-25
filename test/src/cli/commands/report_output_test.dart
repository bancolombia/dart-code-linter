import 'dart:convert';
import 'dart:io';

import 'package:dart_code_linter/src/cli/cli_runner.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:xml/xml.dart';

import '../../helpers/stdout_fake.dart';

const _analyze = ['analyze', '--no-fatal-warnings'];

/// Every command finds something here.
const _files = {
  'main.dart': '''
import 'app_i18n.dart';

dynamic unused(dynamic value) => value;

void nullable(int? value) {}

void main() {
  nullable(1);
  print(AppI18n.title);
}
''',
  'app_i18n.dart': '''
class AppI18n {
  static String get title => 'title';
  static String get unusedTitle => 'unused';
}
''',
  'unused_file.dart': 'int value = 1;',
};

void main() {
  group('Output of a command', () {
    late Directory root;

    setUpAll(() {
      root = Directory(
        Directory.systemTemp
            .createTempSync('dcl_report_output_')
            .resolveSymbolicLinksSync(),
      );

      File(p.join(root.path, 'analysis_options.yaml')).writeAsStringSync('''
dart_code_linter:
  rules:
    - avoid-dynamic
''');
      Directory(p.join(root.path, 'empty')).createSync();
      _files.forEach((name, content) {
        File(p.join(root.path, 'lib', name))
          ..createSync(recursive: true)
          ..writeAsStringSync(content);
      });
    });

    tearDownAll(() => root.deleteSync(recursive: true));

    // CliRunner.run exits the process, so run the command directly.
    Future<({String err, String out})> run(
      List<String> arguments, {
      String target = 'lib',
    }) async {
      final out = StdoutFake(); // ignore: close_sinks
      final err = StdoutFake(); // ignore: close_sinks

      await IOOverrides.runZoned(
        () {
          final runner = CliRunner();

          return runner.runCommand(runner.parse([
            ...arguments,
            target,
            '--root-folder=${root.path}',
          ]));
        },
        stdout: () => out,
        stderr: () => err,
      );

      return (out: out.text, err: err.text);
    }

    <String, Object? Function(String)>{
      'checkstyle': (out) =>
          XmlDocument.parse(out).findAllElements('error').toList(),
      'codeclimate': (out) => [
            for (final record in out.split('\x00'))
              if (record.trim().isNotEmpty) jsonDecode(record),
          ],
      'gitlab': jsonDecode,
      'json': (out) => (jsonDecode(out) as Map<String, Object?>)['records'],
    }.forEach((reporter, parse) {
      test('should only have the $reporter report of analyze', () async {
        final result = await run([..._analyze, '--reporter=$reporter']);

        expect(parse(result.out), isA<List<Object?>>());
        expect(parse(result.out), isNotEmpty);
        expect(result.err, contains('Analysis is completed'));
      });
    });

    for (final command in [
      ['check-unnecessary-nullable', '--no-fatal-found'],
      ['check-unused-code', '--no-fatal-unused'],
      ['check-unused-files', '--no-fatal-unused'],
      ['check-unused-l10n', '--no-fatal-unused'],
    ]) {
      test('should only have the json report of ${command.first}', () async {
        final result = await run([...command, '--reporter=json']);

        expect(jsonDecode(result.out), isA<Map<String, Object?>>());
        expect(result.err, contains('Analysis is completed'));
      });
    }

    test('should be an empty list for gitlab without files', () async {
      final result =
          await run([..._analyze, '--reporter=gitlab'], target: 'empty');

      expect(jsonDecode(result.out), isEmpty);
    });

    <String, String>{
      '--print-config': 'Merged config',
      '--verbose': 'Analyzing ',
      '--cyclomatic-complexity=abc': "'abc' invalid value",
    }.forEach((option, message) {
      test('should only have the report with $option', () async {
        final result = await run([..._analyze, '--reporter=gitlab', option]);

        expect(jsonDecode(result.out), isNotEmpty);
        expect(result.err, contains(message));
      });
    });

    for (final reporter in ['console', 'console-verbose', 'github', 'html']) {
      test('should keep the progress with the $reporter reporter', () async {
        final result = await run([
          ..._analyze,
          '--reporter=$reporter',
          '--output-directory=${p.join(root.path, 'metrics')}',
        ]);

        expect(result.out, contains('Analysis is completed'));
        expect(result.err, isEmpty);
      });
    }
  });
}
