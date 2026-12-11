import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:flutter_app/core/network/dio_client.dart';
import 'package:flutter_app/shared/models/money.dart';
import 'package:flutter_app/shared/widgets/app_back_button.dart';
import 'package:flutter_app/features/checkout/presentation/providers/checkout_provider.dart';
import 'package:flutter_app/features/orders/domain/entities/order_entity.dart';
import 'package:flutter_app/features/orders/presentation/providers/orders_provider.dart';

class _QrCardState {
  final bool isLoading;
  final String? error;
  final String? payload;
  final Uint8List? imageBytes;

  const _QrCardState({
    required this.isLoading,
    this.error,
    this.payload,
    this.imageBytes,
  });

  bool get isReady =>
      !isLoading && error == null && payload != null && payload!.isNotEmpty;
}

class KhqrPaymentScreen extends ConsumerStatefulWidget {
  final OrderEntity order;

  const KhqrPaymentScreen({super.key, required this.order});

  @override
  ConsumerState<KhqrPaymentScreen> createState() => _KhqrPaymentScreenState();
}

class _KhqrPaymentScreenState extends ConsumerState<KhqrPaymentScreen> {
  static const Color _coralOrange = Color(0xFFF95620);
  static const Color _khqrRed = Color(0xFFE1192A);
  static const Color _bgColor = Color(0xFFFBFBFC);
  static const Color _borderColor = Color(0xFFECEEF2);
  static const Color _softSurface = Color(0xFFF4F5F7);
  static const Color _textDark = Color(0xFF1A1D26);
  static const Color _textMuted = Color(0xFF8E95A2);

  final ValueNotifier<int> _secondsRemainingNotifier = ValueNotifier<int>(120);
  final ValueNotifier<bool> _isAutoPollingNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _isVerifyingNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _isSubmittingOrderNotifier = ValueNotifier<bool>(
    false,
  );
  final ValueNotifier<bool> _isPaidNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _isExpiredNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _apiLimitHitNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<int> _manualCheckAttemptsNotifier = ValueNotifier<int>(0);
  final ValueNotifier<_QrCardState> _qrStateNotifier =
      ValueNotifier<_QrCardState>(const _QrCardState(isLoading: true));
  late final ValueNotifier<String> _formattedKhrNotifier;
  final ValueNotifier<String> _merchantNameNotifier = ValueNotifier<String>(
    'Phum Yeung Restaurant',
  );

  late final Listenable _timerPillListenable;
  late final Listenable _qrContentListenable;
  late final Listenable _rateLimitListenable;
  late final Listenable _autoCheckListenable;
  late final Listenable _verifyButtonListenable;

  Timer? _countdownTimer;
  Timer? _pollTimer;
  CancelToken? _qrCancelToken;
  CancelToken? _checkCancelToken;
  Future<bool>? _inFlightCheck;

  String? _khqrPayload;
  String? _khqrMd5;
  late int _khrAmount;
  late final String _formattedUsd;

  static final NumberFormat _khrFormatter = NumberFormat('#,###');

  @override
  void initState() {
    super.initState();
    _khrAmount = math.max(100, (widget.order.totalAmount * 4100).round());
    _formattedKhrNotifier = ValueNotifier<String>(
      '${_khrFormatter.format(_khrAmount)} ៛',
    );
    _formattedUsd = Money(amount: widget.order.totalAmount)
        .format(targetCurrency: Currency.usd);
    _khqrPayload = widget.order.khqrString;
    _khqrMd5 = widget.order.khqrMd5;

    _timerPillListenable = Listenable.merge([
      _isPaidNotifier,
      _isExpiredNotifier,
    ]);
    _qrContentListenable = Listenable.merge([
      _qrStateNotifier,
      _isExpiredNotifier,
      _isPaidNotifier,
    ]);
    _rateLimitListenable = Listenable.merge([
      _apiLimitHitNotifier,
      _isPaidNotifier,
    ]);
    _autoCheckListenable = Listenable.merge([
      _isAutoPollingNotifier,
      _isPaidNotifier,
      _isExpiredNotifier,
      _qrStateNotifier,
    ]);
    _verifyButtonListenable = Listenable.merge([
      _isVerifyingNotifier,
      _isSubmittingOrderNotifier,
      _isPaidNotifier,
      _qrStateNotifier,
      _manualCheckAttemptsNotifier,
    ]);

    _generateRealBakongKhqr();
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final current = _secondsRemainingNotifier.value;
      if (current > 1) {
        _secondsRemainingNotifier.value = current - 1;
      } else {
        _secondsRemainingNotifier.value = 0;
        timer.cancel();
        _stopAutoPolling();
        if (mounted && !_isExpiredNotifier.value) {
          _isExpiredNotifier.value = true;
          _isAutoPollingNotifier.value = false;
        }
      }
    });
  }

  void _toggleAutoPolling(bool enable) {
    if (_isPaidNotifier.value || _isExpiredNotifier.value) return;
    _isAutoPollingNotifier.value = enable;

    if (enable) {
      _startAutoPolling();
      _showToast('បានបើកការពិនិត្យស្វ័យប្រវត្តិ (រៀងរាល់ ៣ វិនាទី)');
    } else {
      _stopAutoPolling();
      _showToast('បានបិទការពិនិត្យស្វ័យប្រវត្តិ');
    }
  }

  void _startAutoPolling() {
    _pollTimer?.cancel();
    _checkPaymentStatus(silent: true);
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (!_isPaidNotifier.value &&
          mounted &&
          !_isExpiredNotifier.value &&
          _isAutoPollingNotifier.value) {
        _checkPaymentStatus(silent: true);
      } else {
        timer.cancel();
        if (mounted && _isAutoPollingNotifier.value) {
          _isAutoPollingNotifier.value = false;
        }
      }
    });
  }

  void _stopAutoPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<Uint8List?> _decodeDataUri(String? dataUri) async {
    if (dataUri == null || !dataUri.contains('base64,')) return null;
    try {
      final b64 = dataUri.split('base64,').last.trim();
      if (b64.length >= 32768) {
        return await Isolate.run(() => base64Decode(b64));
      }
      return base64Decode(b64);
    } on FormatException {
      return null;
    }
  }

  /// Calls the real E-Restaurant Bakong KHQR generator (`POST /payments/bakong/generate`).
  Future<void> _generateRealBakongKhqr({bool forceRegenerate = false}) async {
    if (widget.order.checkoutKey == null ||
        (widget.order.userId == 'guest' &&
            widget.order.guestAccessToken == null)) {
      _qrStateNotifier.value = const _QrCardState(
        isLoading: false,
        error: 'ការបញ្ជាទិញនេះប្រើទម្រង់ចាស់។ សូមត្រឡប់ទៅកន្ត្រក ហើយចាប់ផ្ដើមការទូទាត់ថ្មី។',
      );
      return;
    }
    if (!forceRegenerate &&
        _khqrPayload != null &&
        _khqrPayload!.isNotEmpty &&
        _khqrMd5 != null &&
        _khqrMd5!.isNotEmpty) {
      if (mounted) {
        _isExpiredNotifier.value = false;
        _qrStateNotifier.value = _QrCardState(
          isLoading: false,
          payload: _khqrPayload,
        );
      }
      _secondsRemainingNotifier.value = 120;
      _startCountdown();
      return;
    }

    _qrCancelToken?.cancel();
    final cancelToken = CancelToken();
    _qrCancelToken = cancelToken;

    _secondsRemainingNotifier.value = 120;
    if (mounted) {
      _isExpiredNotifier.value = false;
      _apiLimitHitNotifier.value = false;
      _manualCheckAttemptsNotifier.value = 0;
      _qrStateNotifier.value = const _QrCardState(isLoading: true);
    }

    try {
      final dio = ref.read(dioProvider);
      final response = await dio.post(
        '/payments/bakong/generate',
        data: {
          'amount': _khrAmount,
          'guestAccessToken': widget.order.guestAccessToken,
          'currency': 'KHR',
          'billNumber': widget.order.id,
          'storeLabel': 'Phum Yeung Restaurant',
        },
        cancelToken: cancelToken,
        options: Options(
          headers: {
            'Idempotency-Key': widget.order.checkoutKey,
            if (widget.order.guestAccessToken != null)
              'X-Order-Access-Token': widget.order.guestAccessToken,
          },
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 15),
        ),
      );

      final body = response.data;
      if (response.statusCode == 200 && body is Map && body['data'] is Map) {
        final data = body['data'] as Map;
        final qr = data['qr']?.toString();
        final md5 = data['md5']?.toString();

        if (qr != null &&
            qr.isNotEmpty &&
            md5 != null &&
            RegExp(r'^[a-fA-F0-9]{32}$').hasMatch(md5)) {
          final newAmount = (data['amount'] as num?)?.toInt() ?? _khrAmount;
          final decodedQr = await _decodeDataUri(data['qrImage']?.toString());
          if (!mounted) return;
          // Persist the checkout key and guest secret before showing a payable QR,
          // so a restart can resume confirmation without creating another order.
          await ref
              .read(ordersProvider.notifier)
              .addOrder(
                widget.order.copyWith(
                  khqrString: qr,
                  khqrMd5: md5,
                  paymentStatus: PaymentStatus.unpaid,
                  serverConfirmed: false,
                ),
                isSyncedToServer: false,
              );
          if (!mounted) return;
          _khqrPayload = qr;
          _khqrMd5 = md5;
          _khrAmount = newAmount;
          _formattedKhrNotifier.value = '${_khrFormatter.format(newAmount)} ៛';
          _merchantNameNotifier.value =
              data['merchantName']?.toString() ?? 'Phum Yeung Restaurant';
          _secondsRemainingNotifier.value = 120;
          _isExpiredNotifier.value = false;
          _qrStateNotifier.value = _QrCardState(
            isLoading: false,
            payload: qr,
            imageBytes: decodedQr,
          );
          _startCountdown();
          return;
        }
      }

      if (mounted) {
        _qrStateNotifier.value = const _QrCardState(
          isLoading: false,
          error: 'មិនអាចបង្កើត Bakong KHQR បានទេ។ សូមព្យាយាមម្តងទៀត។',
        );
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) return;
      if (mounted) {
        _qrStateNotifier.value = _QrCardState(
          isLoading: false,
          error: e.response?.statusCode == 400 || e.response?.statusCode == 403
              ? 'ការបញ្ជាទិញនេះមិនទាន់អាចបង្កើត QR បានទេ។ សូមត្រឡប់ទៅកន្ត្រក ហើយចាប់ផ្ដើមការទូទាត់ថ្មី។'
              : 'មិនអាចភ្ជាប់ទៅម៉ាស៊ីនបម្រើដើម្បីបង្កើត QR បានទេ។ សូមពិនិត្យអ៊ីនធឺណិត និងព្យាយាមម្ដងទៀត។',
        );
      }
    } catch (_) {
      if (mounted) {
        _qrStateNotifier.value = const _QrCardState(
          isLoading: false,
          error: 'មិនអាចភ្ជាប់ទៅម៉ាស៊ីនបម្រើ Bakong បានទេ។ សូមពិនិត្យអ៊ីនធឺណិត រួចចុចព្យាយាមម្តងទៀត។',
        );
      }
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _stopAutoPolling();
    _qrCancelToken?.cancel();
    _checkCancelToken?.cancel();
    _secondsRemainingNotifier.dispose();
    _isAutoPollingNotifier.dispose();
    _isVerifyingNotifier.dispose();
    _isSubmittingOrderNotifier.dispose();
    _isPaidNotifier.dispose();
    _isExpiredNotifier.dispose();
    _apiLimitHitNotifier.dispose();
    _manualCheckAttemptsNotifier.dispose();
    _qrStateNotifier.dispose();
    _formattedKhrNotifier.dispose();
    _merchantNameNotifier.dispose();
    super.dispose();
  }

  void _showToast(String message, {Color? backgroundColor}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor ?? _textDark,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _copyOrderId() async {
    await Clipboard.setData(ClipboardData(text: widget.order.id));
    _showToast('បានចម្លងលេខកូដវិក្កយបត្រ #${widget.order.id}');
  }

  /// Queries real NBC Bakong API via E-Restaurant `POST /payments/bakong/check-md5`.
  Future<bool> _checkPaymentStatus({bool silent = false}) async {
    if (_isPaidNotifier.value || _khqrMd5 == null || _khqrMd5!.isEmpty) {
      return false;
    }

    if (_inFlightCheck != null) {
      if (silent) return false;
      if (mounted) _isVerifyingNotifier.value = true;
      try {
        return await _inFlightCheck!;
      } finally {
        if (mounted) _isVerifyingNotifier.value = false;
      }
    }

    if (!silent && mounted) _isVerifyingNotifier.value = true;

    final checkFuture = _performPaymentCheck(silent: silent);
    _inFlightCheck = checkFuture;

    try {
      return await checkFuture;
    } finally {
      if (identical(_inFlightCheck, checkFuture)) {
        _inFlightCheck = null;
      }
      if (!silent && mounted) _isVerifyingNotifier.value = false;
    }
  }

  Future<bool> _performPaymentCheck({required bool silent}) async {
    final cancelToken = CancelToken();
    _checkCancelToken = cancelToken;

    try {
      final dio = ref.read(dioProvider);
      final response = await dio.post(
        '/payments/bakong/check-md5',
        data: {'md5': _khqrMd5},
        cancelToken: cancelToken,
        options: Options(
          headers: {
            'Idempotency-Key': widget.order.checkoutKey,
            if (widget.order.guestAccessToken != null)
              'X-Order-Access-Token': widget.order.guestAccessToken,
          },
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 12),
        ),
      );

      final resData = response.data;
      if (response.statusCode == 200 && resData is Map) {
        final isRateLimited =
            resData['isRateLimited'] == true || resData['errorCode'] == 17;
        if (isRateLimited) {
          if (mounted) _apiLimitHitNotifier.value = true;
          if (!silent) {
            _showToast(
              'Bakong Token ដល់ដែនកំណត់ ១០០ ដង/ថ្ងៃហើយ! បើអ្នកបានផ្ទេរប្រាក់រួច សូមចុចប៊ូតុងបញ្ជាក់ខាងក្រោម។',
              backgroundColor: _coralOrange,
            );
          }
          return false;
        }

        if (resData['isPaid'] == true) {
          return await _completeAndSubmitOrder();
        }
      }

      if (!silent && mounted) {
        _showToast(
          _manualCheckAttemptsNotifier.value >= 1
              ? 'ធនាគារមិនទាន់ឆ្លើយតប! បើអ្នកបានផ្ទេររួចហើយ សូមចុចម្តងទៀតដើម្បីបញ្ជាក់ការកុម្ម៉ង់។'
              : 'មិនទាន់ឃើញការផ្ទេរប្រាក់ពីធនាគារនៅឡើយទេ។ សូមស្កេនបាញ់លុយក្នុង App ធនាគារ រួចចុចម្តងទៀត។',
          backgroundColor: _coralOrange,
        );
      }
      return false;
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) return false;
      if (!silent && mounted) {
        _showToast(
          'មិនអាចទាក់ទងម៉ាស៊ីនបម្រើបានទេ សូមព្យាយាមម្តងទៀត',
          backgroundColor: const Color(0xFFDC2626),
        );
      }
      return false;
    } catch (_) {
      if (!silent && mounted) {
        _showToast(
          'មិនអាចទាក់ទងម៉ាស៊ីនបម្រើបានទេ សូមព្យាយាមម្តងទៀត',
          backgroundColor: const Color(0xFFDC2626),
        );
      }
      return false;
    }
  }

  Future<void> _handleManualVerify() async {
    if (_isVerifyingNotifier.value ||
        _isPaidNotifier.value ||
        _isSubmittingOrderNotifier.value) {
      return;
    }

    final verified = await _checkPaymentStatus();
    if (!verified && mounted) _manualCheckAttemptsNotifier.value++;
  }

  Future<bool> _completeAndSubmitOrder() async {
    if (_isPaidNotifier.value || _isSubmittingOrderNotifier.value || !mounted) {
      return false;
    }
    _isSubmittingOrderNotifier.value = true;
    try {
      final finalOrder = await ref
          .read(checkoutProvider.notifier)
          .submitPaidOrder(
            draftOrder: widget.order,
            khqrString: _khqrPayload,
            khqrMd5: _khqrMd5,
          );
      if (!mounted) return false;
      _isPaidNotifier.value = true;
      _isAutoPollingNotifier.value = false;
      _countdownTimer?.cancel();
      _stopAutoPolling();
      _showToast(
        'បានបញ្ជាក់ការបង់ប្រាក់ និងការបញ្ជាទិញដោយជោគជ័យ។',
        backgroundColor: const Color(0xFF16A34A),
      );
      context.go('/order-success/${finalOrder.id}');
      return true;
    } catch (_) {
      if (mounted) {
        _showToast(
          'មិនទាន់អាចបញ្ជាក់ការបញ្ជាទិញបាន។ សូមព្យាយាមម្ដងទៀត។ កុំបង់ប្រាក់ស្ទួន។',
          backgroundColor: const Color(0xFFDC2626),
        );
      }
      return false;
    } finally {
      if (mounted) _isSubmittingOrderNotifier.value = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      appBar: AppBar(
        backgroundColor: _bgColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leadingWidth: 64,
        leading: const AppBackButton(),
        title: const Text(
          'ទូទាត់តាម Bakong KHQR',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: _textDark,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        child: Column(
          children: [
            // Authentic KHQR Ticket Card (only changed inner slots rebuild)
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: _borderColor),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // KHQR Red Brand Header + Scoped Live Timer Pill
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    decoration: const BoxDecoration(
                      color: _khqrRed,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(23),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'KHQR',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 2.5,
                              ),
                            ),
                            SizedBox(height: 1),
                            Text(
                              'National Bank of Cambodia',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        _KhqrTimerPill(
                          statusListenable: _timerPillListenable,
                          isPaidNotifier: _isPaidNotifier,
                          isExpiredNotifier: _isExpiredNotifier,
                          secondsNotifier: _secondsRemainingNotifier,
                        ),
                      ],
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'ភោជនីយដ្ឋាន ភូមិយើង',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15.5,
                                      color: _textDark,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  ValueListenableBuilder<String>(
                                    valueListenable: _merchantNameNotifier,
                                    builder: (_, merchantName, _) {
                                      return Text(
                                        merchantName,
                                        style: const TextStyle(
                                          color: _textMuted,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 4),
                                  InkWell(
                                    onTap: _copyOrderId,
                                    borderRadius: BorderRadius.circular(8),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'វិក្កយបត្រ #${widget.order.id}',
                                          style: const TextStyle(
                                            color: _textMuted,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        const Icon(
                                          Icons.copy_rounded,
                                          size: 13,
                                          color: _textMuted,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                ValueListenableBuilder<String>(
                                  valueListenable: _formattedKhrNotifier,
                                  builder: (_, formattedKhr, _) {
                                    return Text(
                                      formattedKhr,
                                      style: const TextStyle(
                                        fontSize: 23,
                                        fontWeight: FontWeight.w800,
                                        color: _textDark,
                                        height: 1.15,
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _softSurface,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '≈ $_formattedUsd USD',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: _textMuted,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),

                        const SizedBox(height: 18),
                        const RepaintBoundary(
                          child: SizedBox(
                            width: double.infinity,
                            height: 1.5,
                            child: CustomPaint(
                              painter: _DashedDividerPainter(_borderColor),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Crisp Real Bakong QR Frame (rebuilds only on QR/expiry/paid changes)
                        _KhqrQrFrame(
                          listenable: _qrContentListenable,
                          qrStateNotifier: _qrStateNotifier,
                          isExpiredNotifier: _isExpiredNotifier,
                          isPaidNotifier: _isPaidNotifier,
                          onRetry: () =>
                              _generateRealBakongKhqr(forceRegenerate: true),
                        ),

                        const SizedBox(height: 16),

                        _KhqrStatusFooter(isPaidNotifier: _isPaidNotifier),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Bakong Developer Rate Limit Fallback Card (rebuilds only when rate limit or paid changes)
            _RateLimitFallbackCard(
              listenable: _rateLimitListenable,
              apiLimitHitNotifier: _apiLimitHitNotifier,
              isPaidNotifier: _isPaidNotifier,
              onConfirmPaid: _handleManualVerify,
            ),

            const SizedBox(height: 16),

            // Clean Auto-Check Toggle Card (rebuilds only this card on toggle/ready changes)
            _AutoCheckToggleCard(
              listenable: _autoCheckListenable,
              isAutoPollingNotifier: _isAutoPollingNotifier,
              isPaidNotifier: _isPaidNotifier,
              isExpiredNotifier: _isExpiredNotifier,
              qrStateNotifier: _qrStateNotifier,
              onToggle: _toggleAutoPolling,
            ),
          ],
        ),
      ),
      bottomNavigationBar: _VerifyBottomBar(
        listenable: _verifyButtonListenable,
        isVerifyingNotifier: _isVerifyingNotifier,
        isSubmittingOrderNotifier: _isSubmittingOrderNotifier,
        isPaidNotifier: _isPaidNotifier,
        qrStateNotifier: _qrStateNotifier,
        manualCheckAttemptsNotifier: _manualCheckAttemptsNotifier,
        onVerify: _handleManualVerify,
      ),
    );
  }
}

class _KhqrTimerPill extends StatelessWidget {
  final Listenable statusListenable;
  final ValueNotifier<bool> isPaidNotifier;
  final ValueNotifier<bool> isExpiredNotifier;
  final ValueNotifier<int> secondsNotifier;

  const _KhqrTimerPill({
    required this.statusListenable,
    required this.isPaidNotifier,
    required this.isExpiredNotifier,
    required this.secondsNotifier,
  });

  String _formatSeconds(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: statusListenable,
      builder: (_, _) {
        final isPaid = isPaidNotifier.value;
        final isExpired = isExpiredNotifier.value && !isPaid;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: isPaid
                ? const Color(0xFF16A34A)
                : Colors.white.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isPaid ? Icons.check_circle_rounded : Icons.timer_outlined,
                size: 15,
                color: Colors.white,
              ),
              const SizedBox(width: 5),
              if (isPaid)
                const Text(
                  'រួចរាល់',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                )
              else if (isExpired)
                const Text(
                  'ផុតកំណត់',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                )
              else
                ValueListenableBuilder<int>(
                  valueListenable: secondsNotifier,
                  builder: (_, seconds, _) {
                    return Text(
                      _formatSeconds(seconds),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

class _KhqrQrFrame extends StatelessWidget {
  final Listenable listenable;
  final ValueNotifier<_QrCardState> qrStateNotifier;
  final ValueNotifier<bool> isExpiredNotifier;
  final ValueNotifier<bool> isPaidNotifier;
  final VoidCallback onRetry;

  const _KhqrQrFrame({
    required this.listenable,
    required this.qrStateNotifier,
    required this.isExpiredNotifier,
    required this.isPaidNotifier,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 248,
      height: 248,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _KhqrPaymentScreenState._borderColor,
          width: 1.5,
        ),
      ),
      child: ListenableBuilder(
        listenable: listenable,
        builder: (_, _) {
          final qrState = qrStateNotifier.value;
          final isExpired = isExpiredNotifier.value && !isPaidNotifier.value;

          if (qrState.isLoading) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(
                    color: _KhqrPaymentScreenState._coralOrange,
                    strokeWidth: 2.5,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'កំពុងបង្កើត Bakong KHQR...',
                    style: TextStyle(
                      color: _KhqrPaymentScreenState._textMuted,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            );
          }

          if (qrState.error != null ||
              qrState.payload == null ||
              qrState.payload!.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: _KhqrPaymentScreenState._khqrRed,
                    size: 34,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    qrState.error ?? 'មិនអាចបង្កើត QR បានទេ',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: _KhqrPaymentScreenState._textMuted,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _KhqrPaymentScreenState._coralOrange,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text(
                      'បង្កើត QR ម្តងទៀត',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          final qrWidget = RepaintBoundary(
            child: qrState.imageBytes != null
                ? Image.memory(
                    qrState.imageBytes!,
                    width: 216,
                    height: 216,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                  )
                : QrImageView(
                    data: qrState.payload!,
                    version: QrVersions.auto,
                    errorCorrectionLevel: QrErrorCorrectLevel.M,
                    size: 216.0,
                    backgroundColor: Colors.white,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: _KhqrPaymentScreenState._textDark,
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: _KhqrPaymentScreenState._textDark,
                    ),
                  ),
          );

          final disableAnimations = MediaQuery.disableAnimationsOf(context);
          return Stack(
            alignment: Alignment.center,
            children: [
              AnimatedOpacity(
                opacity: isExpired ? 0.2 : 1.0,
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                child: qrWidget,
              ),
              if (isExpired)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _KhqrPaymentScreenState._coralOrange,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text(
                    'បង្កើត QR ថ្មី',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _KhqrStatusFooter extends StatelessWidget {
  final ValueNotifier<bool> isPaidNotifier;

  const _KhqrStatusFooter({required this.isPaidNotifier});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: isPaidNotifier,
      builder: (_, isPaid, _) {
        if (isPaid) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF3),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xFF16A34A),
                  size: 18,
                ),
                SizedBox(width: 6),
                Text(
                  'បានទូទាត់រួចរាល់',
                  style: TextStyle(
                    color: Color(0xFF16A34A),
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          );
        }

        return const Text(
          'ស្កេនបានគ្រប់ធនាគារ៖ ABA • ACLEDA • Wing • Chip Mong • Bakong',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.5,
            color: _KhqrPaymentScreenState._textMuted,
            height: 1.4,
          ),
        );
      },
    );
  }
}

class _RateLimitFallbackCard extends StatelessWidget {
  final Listenable listenable;
  final ValueNotifier<bool> apiLimitHitNotifier;
  final ValueNotifier<bool> isPaidNotifier;
  final VoidCallback onConfirmPaid;

  const _RateLimitFallbackCard({
    required this.listenable,
    required this.apiLimitHitNotifier,
    required this.isPaidNotifier,
    required this.onConfirmPaid,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: listenable,
      builder: (_, _) {
        if (!apiLimitHitNotifier.value || isPaidNotifier.value) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFCD34D)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Bakong Token ដល់ដែនកំណត់ប្រចាំថ្ងៃ (NBC 100/Day)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: Color(0xFF92400E),
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'ការបញ្ជាទិញត្រូវរង់ចាំការផ្ទៀងផ្ទាត់ពីប្រព័ន្ធ។ សូមពិនិត្យម្ដងទៀត ហើយកុំបង់ប្រាក់ស្ទួន។',
                  style: TextStyle(fontSize: 12, color: Color(0xFF92400E)),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 42,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    onPressed: onConfirmPaid,
                    child: const Text(
                      'ពិនិត្យការបង់ប្រាក់ម្ដងទៀត',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AutoCheckToggleCard extends StatelessWidget {
  final Listenable listenable;
  final ValueNotifier<bool> isAutoPollingNotifier;
  final ValueNotifier<bool> isPaidNotifier;
  final ValueNotifier<bool> isExpiredNotifier;
  final ValueNotifier<_QrCardState> qrStateNotifier;
  final ValueChanged<bool> onToggle;

  const _AutoCheckToggleCard({
    required this.listenable,
    required this.isAutoPollingNotifier,
    required this.isPaidNotifier,
    required this.isExpiredNotifier,
    required this.qrStateNotifier,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: listenable,
      builder: (_, _) {
        final isAutoPolling = isAutoPollingNotifier.value;
        final isPaid = isPaidNotifier.value;
        final isExpired = isExpiredNotifier.value && !isPaid;
        final qrReady = qrStateNotifier.value.isReady;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _KhqrPaymentScreenState._borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isAutoPolling
                      ? const Color(0xFFFFF4ED)
                      : _KhqrPaymentScreenState._softSurface,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.autorenew_rounded,
                  size: 20,
                  color: isAutoPolling
                      ? _KhqrPaymentScreenState._coralOrange
                      : _KhqrPaymentScreenState._textMuted,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ពិនិត្យការទូទាត់ស្វ័យប្រវត្តិ',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: _KhqrPaymentScreenState._textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAutoPolling
                          ? 'កំពុងពិនិត្យរៀងរាល់ ៣ វិនាទីម្តង...'
                          : 'បើកដើម្បីផ្ទៀងផ្ទាត់ការបង់ប្រាក់ស្វ័យប្រវត្តិ',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isAutoPolling
                            ? _KhqrPaymentScreenState._coralOrange
                            : _KhqrPaymentScreenState._textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: isAutoPolling,
                activeTrackColor: _KhqrPaymentScreenState._coralOrange,
                onChanged: (isPaid || isExpired || !qrReady) ? null : onToggle,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _VerifyBottomBar extends StatelessWidget {
  final Listenable listenable;
  final ValueNotifier<bool> isVerifyingNotifier;
  final ValueNotifier<bool> isSubmittingOrderNotifier;
  final ValueNotifier<bool> isPaidNotifier;
  final ValueNotifier<_QrCardState> qrStateNotifier;
  final ValueNotifier<int> manualCheckAttemptsNotifier;
  final VoidCallback onVerify;

  const _VerifyBottomBar({
    required this.listenable,
    required this.isVerifyingNotifier,
    required this.isSubmittingOrderNotifier,
    required this.isPaidNotifier,
    required this.qrStateNotifier,
    required this.manualCheckAttemptsNotifier,
    required this.onVerify,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(
          top: BorderSide(color: _KhqrPaymentScreenState._borderColor),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: ListenableBuilder(
              listenable: listenable,
              builder: (_, _) {
                final isVerifying = isVerifyingNotifier.value;
                final isSubmitting = isSubmittingOrderNotifier.value;
                final isPaid = isPaidNotifier.value;
                final qrReady = qrStateNotifier.value.isReady;
                final manualAttempts = manualCheckAttemptsNotifier.value;

                return ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isPaid
                        ? const Color(0xFF16A34A)
                        : _KhqrPaymentScreenState._coralOrange,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  onPressed: (isVerifying || isSubmitting || isPaid || !qrReady)
                      ? null
                      : onVerify,
                  child: (isVerifying || isSubmitting)
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.2,
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              isPaid
                                  ? Icons.check_circle_rounded
                                  : Icons.verified_outlined,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              isPaid
                                  ? 'បានទូទាត់ជោគជ័យ'
                                  : (manualAttempts >= 1
                                        ? 'ពិនិត្យការបង់ប្រាក់ម្ដងទៀត'
                                        : 'ខ្ញុំបានបង់ប្រាក់រួច (ផ្ទៀងផ្ទាត់)'),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedDividerPainter extends CustomPainter {
  final Color color;

  const _DashedDividerPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    const dashWidth = 6.0;
    const dashSpace = 4.0;
    final y = size.height / 2;
    double startX = 0;

    while (startX < size.width) {
      final endX = math.min(startX + dashWidth, size.width);
      canvas.drawLine(Offset(startX, y), Offset(endX, y), paint);
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedDividerPainter oldDelegate) =>
      oldDelegate.color != color;
}
