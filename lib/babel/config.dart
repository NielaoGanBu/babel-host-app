import 'package:flutter/foundation.dart';

/// Injected at build time with `--dart-define=BABEL_SERVER=https://…`, so the
/// repository never carries the real address.
const babelServer = String.fromEnvironment('BABEL_SERVER');

@visibleForTesting
String? babelServerOverride;

String get _server => babelServerOverride ?? babelServer;

bool get babelServerConfigured {
  final uri = Uri.tryParse(_server);
  if (uri == null || uri.host.isEmpty) return false;
  if (uri.scheme == 'https') return true;
  return kDebugMode &&
      uri.scheme == 'http' &&
      (uri.host == '127.0.0.1' || uri.host == 'localhost');
}

Uri babelUri(String path) => Uri.parse(_server).resolve(path);

const babelProfileLabel = 'Babel Host';
