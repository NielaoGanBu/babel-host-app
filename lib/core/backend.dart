import 'dart:async';

import 'api/core_api.dart';
import 'desktop/model.dart';

abstract class CoreBackend {
  CoreApi get api;

  Stream<String> get crashes => const Stream.empty();

  int get lifecycleRevision;

  DesktopCoreSession? get session => null;

  /// Session-bound writes must fail when the desktop session is absent.
  bool get bindsSessions => false;

  Object? Function() helperDemand = _none;

  static Object? _none() => null;

  Future<CoreLifecycleResult> start();

  Future<CoreLifecycleResult> restart();

  Future<CoreLifecycleResult> close();
}
