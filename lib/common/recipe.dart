import 'package:flutter/foundation.dart';

enum PatchOp { replace, merge, delete, fill, prepend, append }

String pointerOf(List<String> segments) => segments
    .map((segment) => '/${segment.replaceAll('~', '~0').replaceAll('/', '~1')}')
    .join();

/// The Core reads a missing value as null.
@immutable
final class PatchCondition {
  const PatchCondition.equals(this.path, this.value) : equal = true;

  const PatchCondition.isNot(this.path, this.value) : equal = false;

  final List<String> path;
  final Object? value;
  final bool equal;

  Map<String, Object?> toJson() => {
    'path': pointerOf(path),
    equal ? 'is' : 'is-not': value,
  };
}

@immutable
final class PatchEntry {
  const PatchEntry.replace(this.path, this.value, {this.condition})
    : op = PatchOp.replace;

  const PatchEntry.merge(this.path, Map<String, Object?> this.value)
    : op = PatchOp.merge,
      condition = null;

  const PatchEntry.delete(this.path, {this.condition})
    : op = PatchOp.delete,
      value = null;

  const PatchEntry.fill(this.path, {this.condition})
    : op = PatchOp.fill,
      value = null;

  const PatchEntry.prepend(this.path, List<Object?> this.value)
    : op = PatchOp.prepend,
      condition = null;

  const PatchEntry.append(this.path, List<Object?> this.value, {this.condition})
    : op = PatchOp.append;

  final PatchOp op;
  final List<String> path;
  final Object? value;
  final PatchCondition? condition;

  Map<String, Object?> toJson() => {
    'op': op.name,
    'path': pointerOf(path),
    if (op != PatchOp.delete && op != PatchOp.fill) 'value': value,
    'if': ?condition?.toJson(),
  };
}

/// With no candidate defined and no [otherwise], the Core drops the rule or
/// key that holds it.
Map<String, Object?> outboundRef(
  List<String> candidates, {
  String? otherwise,
}) => {'outbound': candidates, 'otherwise': ?otherwise};

const matchOutbound = 'match';

@immutable
final class Recipe {
  const Recipe({
    required this.source,
    this.inbounds = true,
    this.system = true,
    this.script,
    this.providers,
    this.hostEffects = true,
    this.patch = const [],
  });

  final String source;
  final bool inbounds;
  final bool system;
  final String? script;
  final String? providers;
  final bool hostEffects;
  final List<PatchEntry> patch;

  Map<String, Object?> toJson() => {
    'source': {
      'path': source,
      if (!inbounds) 'inbounds': false,
      if (!system) 'system': false,
    },
    'script': ?script,
    'providers': ?providers,
    if (!hostEffects) 'host-effects': false,
    if (patch.isNotEmpty) 'patch': [for (final entry in patch) entry.toJson()],
  };
  Recipe withPatch(List<PatchEntry> patch, {required bool hostEffects}) =>
      Recipe(
        source: source,
        inbounds: inbounds,
        system: system,
        script: script,
        providers: providers,
        hostEffects: hostEffects,
        patch: patch,
      );
}
