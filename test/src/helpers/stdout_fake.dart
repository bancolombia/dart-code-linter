import 'dart:io';

import 'package:mocktail/mocktail.dart';

/// Keeps what is written, to tell stdout from stderr with [IOOverrides].
class StdoutFake extends Fake implements Stdout {
  final _buffer = StringBuffer();

  String get text => _buffer.toString();

  @override
  bool get supportsAnsiEscapes => false;

  @override
  void write(Object? object) => _buffer.write(object);

  @override
  void writeln([Object? object = '']) => _buffer.writeln(object);

  @override
  Future<void> close() async {}
}
