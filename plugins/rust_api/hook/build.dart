import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:flutter_rust_bridge_hooks/flutter_rust_bridge_hooks.dart';

void main(List<String> args) async {
  await build(args, (input, output) async {
    if (input.userDefines['build_assets'] == false) {
      stdout.writeln('Skipping the Rust build: user-define build_assets=false');
      return;
    }
    await FlutterRustBridgeNativeAssetsBuilder(
      cratePath: 'rust',
      extraCargoEnvironmentVariables: {
        ..._bindgenEnvironment(input),
        for (final key in ['CARGO_HOME', 'RUSTUP_HOME', 'RUSTC'])
          if (input.userDefines[key] case final String path) key: path,
      },
    ).run(input: input, output: output);
    // native_toolchain_rust 1.0.6 splits Cargo's escaped spaces into separate paths.
    if (input.packageRoot.toFilePath().contains(' ')) {
      output.json.remove('dependencies');
      final crate = input.packageRoot.resolve('rust/');
      output.dependencies.addAll([
        for (final file in ['Cargo.toml', 'Cargo.lock', 'rust-toolchain.toml'])
          crate.resolve(file),
        ...Directory.fromUri(
          crate.resolve('src/'),
        ).listSync(recursive: true).map((entry) => entry.uri),
      ]);
    }
  });
}

// rquickjs runs bindgen on Android, which must load the NDK's libclang; Linux
// NDKs before r26 keep it under lib64, later ones and every macOS NDK under lib.
Map<String, String> _bindgenEnvironment(BuildInput input) {
  if (!input.config.buildCodeAssets ||
      input.config.code.targetOS != OS.android) {
    return const {};
  }
  final configured =
      input.userDefines['LIBCLANG_PATH'] as String? ??
      Platform.environment['LIBCLANG_PATH'];
  if (configured != null &&
      Directory(configured).existsSync() &&
      Directory(configured).listSync().any(_isLibclang)) {
    return {'LIBCLANG_PATH': configured};
  }
  final compiler = input.config.code.cCompiler?.compiler;
  if (compiler == null) {
    return const {};
  }
  final llvmRoot = File.fromUri(compiler).parent.parent;
  for (final name in const ['lib', 'lib64', 'bin']) {
    final directory = Directory(
      '${llvmRoot.path}${Platform.pathSeparator}$name',
    );
    if (directory.existsSync() && directory.listSync().any(_isLibclang)) {
      return {'LIBCLANG_PATH': directory.path};
    }
  }
  throw StateError(
    'No libclang under ${llvmRoot.path} (lib, lib64 or bin); the NDK Flutter '
    'passed cannot run bindgen for rquickjs',
  );
}

bool _isLibclang(FileSystemEntity entity) {
  return entity.path.split(Platform.pathSeparator).last.startsWith('libclang.');
}
