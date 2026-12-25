import 'dart:io';

import 'package:dart_code_linter/src/logger/logger.dart';
import 'package:test/test.dart';

import '../helpers/stdout_fake.dart';

void main() {
  group('Logger', () {
    late StdoutFake output; // ignore: close_sinks
    late StdoutFake err; // ignore: close_sinks

    setUp(() {
      output = StdoutFake();
      err = StdoutFake();
    });

    void log(void Function(Logger logger) body) => IOOverrides.runZoned(
          () => body(Logger(output)),
          stdout: () => output,
          stderr: () => err,
        );

    void writeAll(Logger logger) {
      logger
        ..write('<write>')
        ..info('<info>')
        ..success('<success>')
        ..printConfig({'<config>': true})
        ..updateAvailable('1.0.0', '<update>', 'link')
        ..progress.start('<start>')
        ..progress.update('<progress>')
        ..progress.complete('<complete>');
    }

    const messages = [
      '<write>',
      '<info>',
      '<success>',
      '<config>',
      '<update>',
      '<start>',
      '<progress>',
      '<complete>',
    ];

    test('writes to the output by default', () {
      log(writeAll);

      expect(output.text, stringContainsInOrder(messages));
      expect(err.text, isEmpty);
    });

    test('writes nothing to the output with useStderr', () {
      log((logger) => writeAll(logger..useStderr = true));

      expect(output.text, isEmpty);
      expect(err.text, stringContainsInOrder(messages));
    });

    test('goes back to the output when useStderr is turned off', () {
      log((logger) => writeAll(
            logger
              ..useStderr = true
              ..useStderr = false,
          ));

      expect(output.text, stringContainsInOrder(messages));
      expect(err.text, isEmpty);
    });

    test('stays silent with useStderr', () {
      log((logger) {
        logger
          ..isSilent = true
          ..useStderr = true
          ..printConfig({'<config>': true})
          ..updateAvailable('1.0.0', '<update>', 'link')
          ..progress.start('<start>')
          ..progress.complete('<complete>');
      });

      expect(output.text, isEmpty);
      expect(err.text, isEmpty);
    });
  });
}
