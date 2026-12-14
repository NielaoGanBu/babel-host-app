import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test(
    'Tidal widgets depend only on Flutter foundations, Dart and each other',
    () {
      final root = Directory('lib/babel/tidal/ui');
      final directive = RegExp(
        r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''',
        multiLine: true,
      );
      final files = root
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));
      expect(files, isNotEmpty);
      final errors = <String>[];
      for (final file in files) {
        for (final match in directive.allMatches(file.readAsStringSync())) {
          final uri = match[1]!;
          if (uri.startsWith('dart:') ||
              uri == 'package:flutter/widgets.dart' ||
              uri == 'package:flutter/services.dart') {
            continue;
          }
          final target = uri.startsWith('package:fl_clash/')
              ? uri.replaceFirst('package:fl_clash/', 'lib/')
              : p.join(file.parent.path, uri);
          if (uri.startsWith('package:') &&
                  !uri.startsWith('package:fl_clash/') ||
              !p.isWithin(
                root.absolute.path,
                p.normalize(p.absolute(target)),
              )) {
            errors.add('${file.path} -> $uri');
          }
        }
      }
      expect(errors, isEmpty, reason: errors.join('\n'));
    },
  );
}
