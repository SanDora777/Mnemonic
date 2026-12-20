import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../premium/premium_service.dart';

/// AdMob: GDPR consent, a rewarded "double XP" video and a rare interstitial
/// after training results. Android only; no ads for Premium users.
///
/// Interstitial rules (see docs/GOOGLE_PLAY_RELEASE.md):
/// - none in the first [kAdFreeDays] days after install;
/// - at most once per [kTrainingsPerInterstitial] finished trainings;
/// - at least [kMinGap] between two interstitials;
/// - at most [kMaxInterstitialsPerDay] per day;
/// - none on a day the user already watched a rewarded video.
class AdsService {
  AdsService._();
  static final AdsService instance = AdsService._();

  static const String _kInterstitialProd =
      'ca-app-pub-4111727304363435/7347310733';
  static const String _kRewardedProd = 'ca-app-pub-4111727304363435/7123436108';
  // Google's official test units: debug builds must never request real ads.
  static const String _kInterstitialTest =
      'ca-app-pub-3940256099942544/1033173712';
  static const String _kRewardedTest = 'ca-app-pub-3940256099942544/5224354917';

  static const int kAdFreeDays = 2;
  static const int kTrainingsPerInterstitial = 3;
  static const Duration kMinGap = Duration(minutes: 4);
  static const int kMaxInterstitialsPerDay = 4;

  static const String _kInstallAt = 'ads_install_at_ms';
  static const String _kTrainingsSince = 'ads_trainings_since_interstitial';
  static const String _kLastInterstitialAt = 'ads_last_interstitial_ms';
  static const String _kDayKey = 'ads_day_key';
  static const String _kDayInterstitials = 'ads_day_interstitials';
  static const String _kDayRewarded = 'ads_day_rewarded';

  bool get _platformSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool _initialized = false;
  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;

  /// True while a rewarded video is loaded and can be offered.
  final ValueNotifier<bool> rewardedReady = ValueNotifier<bool>(false);

  /// True when the user must be offered a way to change ad consent (EU).
  final ValueNotifier<bool> privacyOptionsRequired = ValueNotifier<bool>(false);

  bool get adsAllowed =>
      _platformSupported && _initialized && !PremiumService.instance.hasPremium;

  String get _interstitialUnit =>
      kReleaseMode ? _kInterstitialProd : _kInterstitialTest;
  String get _rewardedUnit => kReleaseMode ? _kRewardedProd : _kRewardedTest;

  /// Collects GDPR consent when required, then starts the SDK. Never throws.
  Future<void> init() async {
    if (!_platformSupported || _initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      prefs.getInt(_kInstallAt) ??
          await prefs.setInt(
              _kInstallAt, DateTime.now().millisecondsSinceEpoch);

      await _gatherConsent();
      if (!await ConsentInformation.instance.canRequestAds()) return;
      await MobileAds.instance.initialize();
      _initialized = true;
      PremiumService.instance.active.addListener(_onPremiumChanged);
      _onPremiumChanged();
    } catch (e) {
      debugPrint('Ads init skipped: $e');
    }
  }

  Future<void> _gatherConsent() async {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        await ConsentForm.loadAndShowConsentFormIfRequired((_) {});
        privacyOptionsRequired.value = await ConsentInformation.instance
                .getPrivacyOptionsRequirementStatus() ==
            PrivacyOptionsRequirementStatus.required;
        if (!done.isCompleted) done.complete();
      },
      (_) {
        if (!done.isCompleted) done.complete();
      },
    );
    await done.future.timeout(const Duration(seconds: 15), onTimeout: () {});
  }

  /// Opens the consent form again (Settings → Ad privacy).
  Future<void> showPrivacyOptions() async {
    if (!_platformSupported) return;
    await ConsentForm.showPrivacyOptionsForm((_) {});
  }

  void _onPremiumChanged() {
    if (PremiumService.instance.hasPremium) {
      _interstitial?.dispose();
      _interstitial = null;
      _rewarded?.dispose();
      _rewarded = null;
      rewardedReady.value = false;
    } else {
      _loadInterstitial();
      _loadRewarded();
    }
  }

  void _loadInterstitial() {
    if (!adsAllowed || _interstitial != null) return;
    InterstitialAd.load(
      adUnitId: _interstitialUnit,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitial = ad,
        onAdFailedToLoad: (_) => _interstitial = null,
      ),
    );
  }

  void _loadRewarded() {
    if (!adsAllowed || _rewarded != null) return;
    RewardedAd.load(
      adUnitId: _rewardedUnit,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewarded = ad;
          rewardedReady.value = true;
        },
        onAdFailedToLoad: (_) {
          _rewarded = null;
          rewardedReady.value = false;
        },
      ),
    );
  }

  String _today() {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  Future<void> _rollDay(SharedPreferences prefs) async {
    if (prefs.getString(_kDayKey) == _today()) return;
    await prefs.setString(_kDayKey, _today());
    await prefs.setInt(_kDayInterstitials, 0);
    await prefs.setBool(_kDayRewarded, false);
  }

  /// Call when the user leaves a finished training's results screen.
  /// Shows an interstitial only if every rule allows it; [onDone] always runs
  /// once (after the ad closes, or right away).
  Future<void> onTrainingResultsClosed(VoidCallback onDone) async {
    if (!adsAllowed) {
      onDone();
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await _rollDay(prefs);
    final trainings = (prefs.getInt(_kTrainingsSince) ?? 0) + 1;
    await prefs.setInt(_kTrainingsSince, trainings);

    final now = DateTime.now().millisecondsSinceEpoch;
    final installAt = prefs.getInt(_kInstallAt) ?? now;
    final lastAt = prefs.getInt(_kLastInterstitialAt) ?? 0;
    final allowed = now - installAt >= kAdFreeDays * Duration.millisecondsPerDay &&
        trainings >= kTrainingsPerInterstitial &&
        now - lastAt >= kMinGap.inMilliseconds &&
        (prefs.getInt(_kDayInterstitials) ?? 0) < kMaxInterstitialsPerDay &&
        !(prefs.getBool(_kDayRewarded) ?? false);

    final ad = _interstitial;
    if (!allowed || ad == null) {
      _loadInterstitial();
      onDone();
      return;
    }
    _interstitial = null;
    var finished = false;
    void finish() {
      if (finished) return;
      finished = true;
      ad.dispose();
      _loadInterstitial();
      onDone();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (_) => finish(),
      onAdFailedToShowFullScreenContent: (_, __) => finish(),
    );
    await prefs.setInt(_kTrainingsSince, 0);
    await prefs.setInt(_kLastInterstitialAt, now);
    await prefs.setInt(
        _kDayInterstitials, (prefs.getInt(_kDayInterstitials) ?? 0) + 1);
    await ad.show();
  }

  /// Shows the rewarded video. Returns true if the user earned the reward.
  Future<bool> showRewarded() async {
    final ad = _rewarded;
    if (!adsAllowed || ad == null) return false;
    _rewarded = null;
    rewardedReady.value = false;
    final result = Completer<bool>();
    var earned = false;
    void finish() {
      ad.dispose();
      _loadRewarded();
      if (!result.isCompleted) result.complete(earned);
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (_) => finish(),
      onAdFailedToShowFullScreenContent: (_, __) => finish(),
    );
    await ad.show(onUserEarnedReward: (_, __) async {
      earned = true;
      final prefs = await SharedPreferences.getInstance();
      await _rollDay(prefs);
      await prefs.setBool(_kDayRewarded, true);
    });
    return result.future;
  }
}
