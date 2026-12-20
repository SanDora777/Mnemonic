import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'premium_service.dart';

/// Premium subscriptions through Google Play Billing (Android only).
///
/// Play Console → Monetize → Subscriptions must contain products with these
/// ids, each with one auto-renewing base plan.
class BillingService {
  BillingService._();
  static final BillingService instance = BillingService._();

  static const String kMonthlyId = 'premium_monthly';
  static const String kYearlyId = 'premium_yearly';
  static const Set<String> _ids = {kMonthlyId, kYearlyId};

  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Store products by id, with localized prices. Empty until loaded.
  final ValueNotifier<Map<String, ProductDetails>> products =
      ValueNotifier<Map<String, ProductDetails>>(const {});

  /// Last purchase error to show the user, or null.
  final ValueNotifier<String?> lastError = ValueNotifier<String?>(null);
  final ValueNotifier<bool> busy = ValueNotifier<bool>(false);

  StreamSubscription<List<PurchaseDetails>>? _sub;
  bool _started = false;

  Future<void> init() async {
    if (!supported || _started) return;
    _started = true;
    try {
      final iap = InAppPurchase.instance;
      if (!await iap.isAvailable()) return;
      _sub = iap.purchaseStream.listen(_onPurchases, onError: (Object e) {
        lastError.value = e.toString();
        busy.value = false;
      });
      final resp = await iap.queryProductDetails(_ids);
      products.value = {for (final p in resp.productDetails) p.id: p};
      await syncEntitlement();
    } catch (e) {
      debugPrint('Billing init skipped: $e');
    }
  }

  /// Sets Premium from the subscriptions Google Play reports as active.
  Future<void> syncEntitlement() async {
    if (!supported) return;
    final addition = InAppPurchase.instance
        .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
    final resp = await addition.queryPastPurchases();
    if (resp.error != null) return; // keep the cached state when offline
    final active = resp.pastPurchases.any((p) =>
        _ids.contains(p.productID) &&
        (p.status == PurchaseStatus.purchased ||
            p.status == PurchaseStatus.restored));
    for (final p in resp.pastPurchases) {
      if (p.pendingCompletePurchase) {
        await InAppPurchase.instance.completePurchase(p);
      }
    }
    await PremiumService.instance.setActive(active);
  }

  Future<void> buy(String productId) async {
    lastError.value = null;
    final product = products.value[productId];
    if (product == null) {
      lastError.value = 'unavailable';
      return;
    }
    busy.value = true;
    try {
      await InAppPurchase.instance
          .buyNonConsumable(purchaseParam: PurchaseParam(productDetails: product));
    } catch (e) {
      lastError.value = e.toString();
      busy.value = false;
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      if (!_ids.contains(p.productID)) continue;
      switch (p.status) {
        case PurchaseStatus.pending:
          busy.value = true;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await PremiumService.instance.setActive(true);
          busy.value = false;
        case PurchaseStatus.error:
          lastError.value = p.error?.message ?? 'error';
          busy.value = false;
        case PurchaseStatus.canceled:
          busy.value = false;
      }
      if (p.pendingCompletePurchase) {
        await InAppPurchase.instance.completePurchase(p);
      }
    }
  }

  void dispose() => _sub?.cancel();
}
