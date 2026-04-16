import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

const String _androidBannerTestId = 'ca-app-pub-3940256099942544/9214589741';
const String _iosBannerTestId = 'ca-app-pub-3940256099942544/2435281174';
const String _androidInterstitialTestId = 'ca-app-pub-9678380581323736/7708209057';
const String _iosInterstitialTestId = 'ca-app-pub-3940256099942544/4411468910';

String get bannerTestAdUnitId {
  if (Platform.isAndroid) return _androidBannerTestId;
  if (Platform.isIOS) return _iosBannerTestId;
  return _androidBannerTestId;
}

String get interstitialTestAdUnitId {
  if (Platform.isAndroid) return _androidInterstitialTestId;
  if (Platform.isIOS) return _iosInterstitialTestId;
  return _androidInterstitialTestId;
}

class InlineTestBanner extends StatefulWidget {
  const InlineTestBanner({super.key});

  @override
  State<InlineTestBanner> createState() => _InlineTestBannerState();
}

class _InlineTestBannerState extends State<InlineTestBanner> {
  BannerAd? _banner;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final banner = BannerAd(
      adUnitId: bannerTestAdUnitId,
      request: const AdRequest(),
      size: AdSize.banner,
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted) {
            ad.dispose();
            return;
          }
          setState(() {
            _banner = ad as BannerAd;
            _loaded = true;
          });
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
        },
      ),
    );

    await banner.load();
  }

  @override
  void dispose() {
    _banner?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || _banner == null) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(top: 12),
      alignment: Alignment.center,
      child: SizedBox(
        width: _banner!.size.width.toDouble(),
        height: _banner!.size.height.toDouble(),
        child: AdWidget(ad: _banner!),
      ),
    );
  }
}

class BottomTestBanner extends StatefulWidget {
  const BottomTestBanner({super.key});

  @override
  State<BottomTestBanner> createState() => _BottomTestBannerState();
}

class _BottomTestBannerState extends State<BottomTestBanner> {
  BannerAd? _banner;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final banner = BannerAd(
      adUnitId: bannerTestAdUnitId,
      request: const AdRequest(),
      size: AdSize.banner,
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted) {
            ad.dispose();
            return;
          }
          setState(() {
            _banner = ad as BannerAd;
            _loaded = true;
          });
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
        },
      ),
    );

    await banner.load();
  }

  @override
  void dispose() {
    _banner?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || _banner == null) {
      return const SizedBox.shrink();
    }

    return SafeArea(
      top: false,
      child: Container(
        color: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 6),
        alignment: Alignment.center,
        child: SizedBox(
          width: _banner!.size.width.toDouble(),
          height: _banner!.size.height.toDouble(),
          child: AdWidget(ad: _banner!),
        ),
      ),
    );
  }
}

class SaveInterstitialAdController {
  static InterstitialAd? _ad;

  static Future<void> preload() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    if (_ad != null) return;

    await InterstitialAd.load(
      adUnitId: interstitialTestAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _ad = ad;
        },
        onAdFailedToLoad: (error) {
          _ad = null;
        },
      ),
    );
  }

  static Future<void> showIfAvailable() async {
    final ad = _ad;
    if (ad == null) {
      await preload();
      return;
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _ad = null;
        preload();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _ad = null;
        preload();
      },
    );

    ad.show();
    _ad = null;
  }
}


