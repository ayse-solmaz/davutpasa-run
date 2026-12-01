import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Layers from lowest to highest. A file may import its own layer or any
/// lower one, never a higher one. See README "Proje yapısı".
const _layers = [
  'shared', // constants, projection math
  'data', // pure definitions
  'services', // platform IO: assets, saving, audio
  'entities', // drawable/movable game objects
  'systems', // gameplay rules
  'core', // game loop, state, rendering, input
  'ui', // Flutter overlays
];

void main() {
  test('lib/ imports only point to the same or a lower layer', () {
    final libDir = Directory('lib');
    final importPattern = RegExp(r"^import '([^']+)';", multiLine: true);
    final violations = <String>[];

    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      final relative =
          entity.path.replaceAll(r'\', '/').replaceFirst('lib/', '');
      final fromLayer = relative.split('/').first;
      final fromRank = _layers.indexOf(fromLayer);
      if (fromRank < 0) {
        continue; // lib/main.dart is the app entry and may import anything.
      }

      for (final match in importPattern.allMatches(entity.readAsStringSync())) {
        final target = match.group(1)!;
        if (target.startsWith('package:') || target.startsWith('dart:')) {
          continue;
        }
        final resolved = Uri.parse('lib/$relative').resolve(target).path;
        final toLayer = resolved.replaceFirst('lib/', '').split('/').first;
        final toRank = _layers.indexOf(toLayer);
        if (toRank > fromRank) {
          violations.add('$relative -> $resolved ($fromLayer -> $toLayer)');
        }
      }
    }

    expect(violations, isEmpty, reason: violations.join('\n'));
  });
}
