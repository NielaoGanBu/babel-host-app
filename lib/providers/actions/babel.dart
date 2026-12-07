part of '../action.dart';

const _babelTokenKey = 'babel.token';
const _babelUsernameKey = 'babel.username';
const _babelProfileIdKey = 'babel.profileId';

/// Domestic apps kept outside the Android VPN. Carriers zero-rate their video
/// only when it reaches the carrier's own CDN nodes over the carrier's DNS
/// and IPv6, and their P2P acceleration fails behind a proxy exit.
const babelVpnBypassPackages = [
  'tv.danmaku.bili',
  'com.bilibili.app.blue',
  'tv.danmaku.bilibilihd',
];

/// The signed-in Babel Host account and the one profile it manages: the
/// subscription the server hands out, kept current and selected.
@Riverpod(keepAlive: true)
class BabelAccount extends _$BabelAccount {
  String? _token;
  Future<void>? _restoring;
  Future<void>? _syncing;

  @override
  BabelAccountState build() {
    _restoring = _restore();
    return const BabelAccountState.restoring();
  }

  Future<void> _restore() async {
    final preferences = await SharedPreferences.getInstance();
    final token = preferences.getString(_babelTokenKey);
    if (token == null || token.isEmpty) {
      state = const BabelAccountState.loggedOut();
      return;
    }
    _token = token;
    state = BabelAccountState(
      status: BabelAccountStatus.loggedIn,
      username: preferences.getString(_babelUsernameKey) ?? '',
    );
  }

  Future<void> login(String username, String password) async {
    await _restoring;
    final session = await BabelApi.instance.login(
      username: username,
      password: password,
    );
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_babelTokenKey, session.token);
    await preferences.setString(_babelUsernameKey, session.username);
    _token = session.token;
    state = BabelAccountState(
      status: BabelAccountStatus.loggedIn,
      username: session.username,
      syncing: true,
    );
    unawaited(sync());
  }

  /// Joins a sync already in flight instead of starting a second download.
  Future<void> sync({bool userInitiated = false}) {
    return _syncing ??= _sync(userInitiated).whenComplete(() {
      _syncing = null;
    });
  }

  Future<void> _sync(bool userInitiated) async {
    await _restoring;
    final token = _token;
    if (token == null) return;
    state = state.copyWith(syncing: true, syncError: () => null);
    try {
      final profile = await BabelApi.instance.profile(token);
      if (_token != token) return;
      await _ensureProfile(profile, refresh: userInitiated);
      state = state.copyWith(
        profile: profile,
        lastSync: DateTime.now(),
        syncing: false,
      );
    } on BabelApiException catch (error) {
      if (_token != token) return;
      if (error.unauthorized) {
        await _clearSession();
        unawaited(
          dialogs.showAlert(
            title: '需要重新登录',
            message: TextSpan(text: error.message),
          ),
        );
        return;
      }
      state = state.copyWith(syncing: false, syncError: () => error.message);
    } catch (error) {
      commonPrint.log(
        'babel sync failed: ${compactError(error)}',
        logLevel: LogLevel.warning,
      );
      if (_token != token) return;
      state = state.copyWith(syncing: false, syncError: () => '订阅更新失败，请稍后重试');
    }
  }

  Future<void> _ensureProfile(
    BabelProfile remote, {
    required bool refresh,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    final duration = Duration(hours: remote.updateIntervalHours.clamp(1, 168));
    var profile = ref
        .read(profilesProvider)
        .getProfile(preferences.getInt(_babelProfileIdKey));
    if (profile == null) {
      final core = ref.read(coreHandlerProvider);
      profile =
          await Profile.normal(label: babelProfileLabel, url: remote.subUrl)
              .copyWith(autoUpdateDuration: duration)
              .update(validate: (path, key) => core.validateProfile(path, key));
      ref.read(profilesProvider.notifier).put(profile);
      await preferences.setInt(_babelProfileIdKey, profile.id);
    } else if (profile.url != remote.subUrl ||
        profile.autoUpdateDuration != duration) {
      profile = profile.copyWith(
        url: remote.subUrl,
        autoUpdateDuration: duration,
      );
      await ref.read(profilesActionProvider.notifier).updateProfile(profile);
    } else if (refresh) {
      await ref
          .read(profilesActionProvider.notifier)
          .updateProfile(profile, showLoading: true);
    }
    if (ref.read(currentProfileIdProvider) != profile.id) {
      ref.read(currentProfileIdProvider.notifier).value = profile.id;
    }
  }

  /// The server's measurement for [names], or an empty map whenever it
  /// cannot answer, so the caller tests those nodes itself.
  Future<Map<String, int>> remoteDelays(Iterable<String> names) async {
    final list = names.toSet().toList();
    if (list.isEmpty) return const {};
    try {
      await _restoring;
      final token = _token;
      if (token == null) return const {};
      return await BabelApi.instance.delays(token, list);
    } catch (error) {
      commonPrint.log(
        'remote delay test failed: ${compactError(error)}',
        logLevel: LogLevel.warning,
      );
      return const {};
    }
  }

  Future<void> logout() async {
    final token = _token;
    await _clearSession();
    if (token == null) return;
    try {
      await BabelApi.instance.logout(token);
    } catch (error) {
      commonPrint.log(
        'babel logout failed: ${compactError(error)}',
        logLevel: LogLevel.warning,
      );
    }
  }

  /// Stops the proxy and drops the managed profile so nothing keeps routing
  /// through an account that is no longer signed in here.
  Future<void> _clearSession() async {
    _token = null;
    if (ref.read(isStartProvider)) {
      await ref.read(setupActionProvider.notifier).setRunning(false);
    }
    final preferences = await SharedPreferences.getInstance();
    final profileId = preferences.getInt(_babelProfileIdKey);
    if (profileId != null &&
        ref.read(profilesProvider).getProfile(profileId) != null) {
      await ref.read(profilesActionProvider.notifier).deleteProfile(profileId);
    }
    await preferences.remove(_babelTokenKey);
    await preferences.remove(_babelUsernameKey);
    await preferences.remove(_babelProfileIdKey);
    state = const BabelAccountState.loggedOut();
  }
}

/// Keeps every connection inside the tunnel so WebRTC cannot reach the
/// network around the proxy. The screens that changed these settings are
/// gone; [enforce] also overrides whatever an earlier install saved.
@Riverpod(keepAlive: true)
class BabelGuard extends _$BabelGuard {
  @override
  void build() {
    if (!system.isDesktop) return;
    ref.listen(patchClashConfigProvider.select((state) => state.tun.enable), (
      _,
      enabled,
    ) {
      if (!enabled) unawaited(_tunRefused());
    });
  }

  void enforce() {
    ref
        .read(vpnSettingProvider.notifier)
        .update(
          (state) => state.copyWith(
            enable: true,
            ipv6: false,
            allowBypass: false,
            dnsHijacking: true,
            accessControlProps: const AccessControlProps(
              enable: true,
              rejectList: babelVpnBypassPackages,
            ),
          ),
        );
    ref
        .read(networkSettingProvider.notifier)
        .update((state) => state.copyWith(systemProxy: false));
    ref
        .read(patchClashConfigProvider.notifier)
        .update(
          (state) => state.copyWith(
            ipv6: false,
            allowLan: false,
            findProcessMode: FindProcessMode.always,
            tun: state.tun.copyWith(
              enable: system.isDesktop || state.tun.enable,
              device: appSlug,
            ),
            tunOverride: state.tunOverride.copyWith(strictRoute: true),
            tunOverrideKeys: {
              ...state.tunOverrideKeys,
              TunOverrideKey.strictRoute,
            },
            dnsOverrideKeys: const {},
          ),
        );
  }

  /// A refused TUN authorization turns TUN off, and running on without it
  /// would leave browser UDP outside the proxy: stop instead, and keep TUN
  /// on so the next start asks again.
  Future<void> _tunRefused() async {
    if (ref.read(isStartProvider)) {
      await ref.read(setupActionProvider.notifier).setRunning(false);
    }
    ref
        .read(patchClashConfigProvider.notifier)
        .update((state) => state.copyWith.tun(enable: true));
  }
}
