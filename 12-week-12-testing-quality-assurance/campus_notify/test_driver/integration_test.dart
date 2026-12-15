import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// Driver untuk `flutter drive`: menyimpan screenshot perangkat ke folder
/// `screenshots/` di root project.
Future<void> main() async {
  await integrationDriver(
    onScreenshot: (String name, List<int> bytes, [Map<String, Object?>? args]) async {
      final file = File('screenshots/$name.png');
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(bytes);
      stdout.writeln('screenshot -> ${file.path}');
      return true;
    },
  );
}
