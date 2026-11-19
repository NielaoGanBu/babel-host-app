import 'package:flutter/foundation.dart';

enum BabelAccountStatus { restoring, loggedOut, loggedIn }

@immutable
class BabelProfile {
  final String username;
  final String subUrl;
  final int updateIntervalHours;
  final int nodeCount;
  final String notice;

  const BabelProfile({
    required this.username,
    required this.subUrl,
    required this.updateIntervalHours,
    required this.nodeCount,
    required this.notice,
  });

  factory BabelProfile.fromJson(Map<String, dynamic> json) {
    return BabelProfile(
      username: json['username'] as String? ?? '',
      subUrl: json['sub_url'] as String? ?? '',
      updateIntervalHours:
          (json['update_interval_hours'] as num?)?.toInt() ?? 12,
      nodeCount: (json['node_count'] as num?)?.toInt() ?? 0,
      notice: json['notice'] as String? ?? '',
    );
  }
}

@immutable
class BabelRelease {
  final String version;
  final String notes;
  final Map<String, String> files;

  const BabelRelease({
    required this.version,
    required this.notes,
    required this.files,
  });

  static BabelRelease? fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    if (version is! String || version.isEmpty) return null;
    final files = json['files'];
    return BabelRelease(
      version: version,
      notes: json['notes'] as String? ?? '',
      files: {
        if (files is Map)
          for (final entry in files.entries)
            if (entry.value is String) '${entry.key}': entry.value as String,
      },
    );
  }
}

@immutable
class BabelAccountState {
  final BabelAccountStatus status;
  final String username;
  final BabelProfile? profile;
  final DateTime? lastSync;
  final bool syncing;
  final String? syncError;

  const BabelAccountState({
    required this.status,
    this.username = '',
    this.profile,
    this.lastSync,
    this.syncing = false,
    this.syncError,
  });

  const BabelAccountState.restoring()
    : this(status: BabelAccountStatus.restoring);

  const BabelAccountState.loggedOut()
    : this(status: BabelAccountStatus.loggedOut);

  bool get isLoggedIn => status == BabelAccountStatus.loggedIn;

  BabelAccountState copyWith({
    BabelProfile? profile,
    DateTime? lastSync,
    bool? syncing,
    String? Function()? syncError,
  }) {
    return BabelAccountState(
      status: status,
      username: username,
      profile: profile ?? this.profile,
      lastSync: lastSync ?? this.lastSync,
      syncing: syncing ?? this.syncing,
      syncError: syncError != null ? syncError() : this.syncError,
    );
  }
}
