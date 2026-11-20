import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import 'config.dart';
import 'models.dart';

class BabelApiException implements Exception {
  final String message;
  final bool unauthorized;

  const BabelApiException(this.message, {this.unauthorized = false});

  @override
  String toString() => message;
}

class BabelApi {
  BabelApi._();

  static final instance = BabelApi._();

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      responseType: ResponseType.json,
      headers: {'Accept': 'application/json'},
    ),
  );

  @visibleForTesting
  Dio get dio => _dio;

  Options _auth(String token) =>
      Options(headers: {'Authorization': 'Bearer $token'});

  Future<({String token, String username})> login({
    required String username,
    required String password,
  }) async {
    final data = await _send(
      () => _dio.postUri<Map<String, dynamic>>(
        babelUri('/api/client/login'),
        data: {
          'username': username,
          'password': password,
          'device': _deviceName(),
          'platform': Platform.operatingSystem,
        },
      ),
      loginRequest: true,
    );
    final token = data['token'];
    if (token is! String || token.isEmpty) {
      throw const BabelApiException('服务器返回的数据不完整，请稍后再试');
    }
    return (token: token, username: data['username'] as String? ?? username);
  }

  Future<BabelProfile> profile(String token) async {
    final data = await _send(
      () => _dio.getUri<Map<String, dynamic>>(
        babelUri('/api/client/profile'),
        options: _auth(token),
      ),
    );
    final profile = BabelProfile.fromJson(data);
    if (profile.subUrl.isEmpty) {
      throw const BabelApiException('服务器没有返回订阅地址');
    }
    return profile;
  }

  /// Latency measured by the server's checkers (Shanghai, then Beijing),
  /// keyed by node name. Nodes neither checker reached are absent.
  Future<Map<String, int>> delays(String token, List<String> names) async {
    final data = await _send(
      () => _dio.postUri<Map<String, dynamic>>(
        babelUri('/api/client/delay'),
        data: {'names': names},
        options: _auth(
          token,
        ).copyWith(receiveTimeout: const Duration(seconds: 40)),
      ),
    );
    final raw = data['delays'];
    return {
      if (raw is Map)
        for (final entry in raw.entries)
          if (entry.value case {'delay': final num delay} when delay > 0)
            '${entry.key}': delay.toInt(),
    };
  }

  Future<void> logout(String token) async {
    await _send(
      () => _dio.postUri<Map<String, dynamic>>(
        babelUri('/api/client/logout'),
        options: _auth(token),
      ),
    );
  }

  Future<BabelRelease?> latestRelease() async {
    final data = await _send(
      () => _dio.getUri<Map<String, dynamic>>(babelUri('/api/client/version')),
    );
    return BabelRelease.fromJson(data);
  }

  Future<Map<String, dynamic>> _send(
    Future<Response<Map<String, dynamic>>> Function() call, {
    bool loginRequest = false,
  }) async {
    if (!babelServerConfigured) {
      throw const BabelApiException('此版本没有配置服务器地址');
    }
    try {
      final response = await call();
      return response.data ?? const {};
    } on DioException catch (error) {
      throw _translate(error, loginRequest: loginRequest);
    }
  }

  BabelApiException _translate(
    DioException error, {
    required bool loginRequest,
  }) {
    final status = error.response?.statusCode;
    final body = error.response?.data;
    final detail = body is Map && body['detail'] is String
        ? body['detail'] as String
        : null;
    if (status == 401) {
      return BabelApiException(
        detail ?? (loginRequest ? '用户名或密码错误' : '登录已失效，请重新登录'),
        unauthorized: !loginRequest,
      );
    }
    if (status == 429) {
      return BabelApiException(detail ?? '尝试次数过多，请稍后再试');
    }
    if (status != null && status >= 500) {
      return const BabelApiException('服务器暂时不可用，请稍后再试');
    }
    if (detail != null) return BabelApiException(detail);
    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.sendTimeout => const BabelApiException('连接服务器超时，请检查网络'),
      _ => const BabelApiException('无法连接服务器，请检查网络'),
    };
  }

  String _deviceName() {
    try {
      final host = Platform.localHostname.trim();
      if (host.isNotEmpty && host != 'localhost') return host;
    } catch (_) {}
    return switch (Platform.operatingSystem) {
      'android' => 'Android 设备',
      'macos' => 'Mac',
      'windows' => 'Windows 电脑',
      final other => other,
    };
  }
}
