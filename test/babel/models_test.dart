import 'package:fl_clash/babel/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BabelProfile.fromJson', () {
    test('reads the profile the server returns', () {
      final profile = BabelProfile.fromJson({
        'username': 'alice',
        'sub_url': 'https://example.com/s/token',
        'update_interval_hours': 6,
        'node_count': 12,
        'notice': '维护通知',
      });
      expect(profile.username, 'alice');
      expect(profile.subUrl, 'https://example.com/s/token');
      expect(profile.updateIntervalHours, 6);
      expect(profile.nodeCount, 12);
      expect(profile.notice, '维护通知');
    });

    test('falls back when optional fields are missing', () {
      final profile = BabelProfile.fromJson({'sub_url': 'https://example.com'});
      expect(profile.updateIntervalHours, 12);
      expect(profile.nodeCount, 0);
      expect(profile.notice, '');
    });
  });

  group('BabelRelease.fromJson', () {
    test('is null before anything is published', () {
      expect(BabelRelease.fromJson({'version': null, 'files': {}}), isNull);
    });

    test('keeps only string file entries', () {
      final release = BabelRelease.fromJson({
        'version': '1.2.0',
        'notes': 'fixes',
        'files': {'android-arm64': '/download/a.apk', 'bad': 3},
      })!;
      expect(release.version, '1.2.0');
      expect(release.notes, 'fixes');
      expect(release.files, {'android-arm64': '/download/a.apk'});
    });
  });

  test('copyWith can clear the sync error', () {
    const state = BabelAccountState(
      status: BabelAccountStatus.loggedIn,
      username: 'alice',
      syncError: 'boom',
    );
    final cleared = state.copyWith(syncError: () => null, syncing: true);
    expect(cleared.syncError, isNull);
    expect(cleared.syncing, isTrue);
    expect(cleared.username, 'alice');
    expect(state.copyWith(syncing: false).syncError, 'boom');
  });
}
