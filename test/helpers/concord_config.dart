import 'dart:convert';
import 'dart:io';

import '../../tool/src/concord_schema.dart';

final _schema = ConcordSchema.load();

final _defaults =
    jsonDecode(
          File(
            'concord/crates/config/tests/golden/empty.json',
          ).readAsStringSync(),
        )
        as Map<String, Object?>;

Set<String> concordKeys(String section) => _schema.keys(section);

/// Excludes keys that Concord only warns about or reads without applying.
Set<String> concordSupportedKeys(String section) =>
    _schema.keys(section, concordAppliedTiers);

Map<String, Object?> concordDefaults(String section) =>
    _defaults[section]! as Map<String, Object?>;

Set<String> concordProxyTypes() => concordKeys('proxy-types');
