import 'dart:async';
import 'dart:convert';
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

  int _secondsRemaining = 120;
  Timer? _countdownTimer;
  Timer? _pollTimer;
  bool _isAutoPolling = false; // Disabled by default to preserve NBC API quota
  bool _isVerifying = false;
  bool _isSubmittingOrder = false;
  bool _isPaid = false;
  bool _isLoadingQr = true;
  bool _apiLimitHit = false;
  int _manualCheckAttempts = 0;

  String? _khqrPayload;
  String? _khqrMd5;
  Uint8List? _qrImageBytes;
  String? _qrError;
  late int _khrAmount;
  String _merchantName = 'Phum Yeung Restaurant';

  @override
  void initState() {
    super.initState();
    _khrAmount = math.max(100, (widget.order.totalAmount * 4100).round());
    _khqrPayload = widget.order.khqrString;
    _khqrMd5 = widget.order.khqrMd5;
    _generateRealBakongKhqr();
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 0) {
        if (mounted) setState(() => _secondsRemaining--);
      } else {
        timer.cancel();
        _stopAutoPolling();
      }
    });
  }

  void _toggleAutoPolling(bool enable) {
    if (_isPaid || _secondsRemaining <= 0) return;
    setState(() => _isAutoPolling = enable);

    if (_isAutoPolling) {
      _startAutoPolling();
      _showToast('បានបើកការពិនិត្យស្វ័យប្រវត្តិ (រៀងរាល់ ៥ វិនាទី)');
    } else {
      _stopAutoPolling();
      _showToast('បានបិទការពិនិត្យស្វ័យប្រវត្តិ');
    }
  }

  void _startAutoPolling() {
    _pollTimer?.cancel();
    _checkPaymentStatus(silent: true);
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (!_isPaid && mounted && _secondsRemaining > 0 && _isAutoPolling) {
        _checkPaymentStatus(silent: true);
      } else {
        timer.cancel();
        if (mounted) setState(() => _isAutoPolling = false);
      }
    });
  }

  void _stopAutoPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Uint8List? _decodeDataUri(String? dataUri) {
    if (dataUri == null || !dataUri.contains('base64,')) return null;
    try {
      final b64 = dataUri.split('base64,').last.trim();
      return base64Decode(b64);
    } catch (_) {
      return null;
    }
  }

  /// Calls the real E-Restaurant Bakong KHQR generator (`POST /payments/bakong/generate`).
  Future<void> _generateRealBakongKhqr({bool forceRegenerate = false}) async {
    if (!forceRegenerate &&
        _khqrPayload != null &&
        _khqrPayload!.isNotEmpty &&
        _khqrMd5 != null &&
        _khqrMd5!.isNotEmpty) {
      if (mounted) {
        setState(() {
          _isLoadingQr = false;
          _qrError = null;
        });
      }
      _startCountdown();
      return;
    }

    if (mounted) {
      setState(() {
        _isLoadingQr = true;
        _qrError = null;
        _apiLimitHit = false;
        _manualCheckAttempts = 0;
        _secondsRemaining = 120;
      });
    }

    try {
      final dio = ref.read(dioProvider);
      final response = await dio.post(
        '/payments/bakong/generate',
        data: {
          'amount': _khrAmount,
          'currency': 'KHR',
          'billNumber': widget.order.id,
          'storeLabel': 'Phum Yeung Restaurant',
        },
        options: Options(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 25),
        ),
      );

      final body = response.data;
      if (response.statusCode == 200 && body is Map && body['data'] is Map) {
        final data = body['data'] as Map;
        final qr = data['qr']?.toString();
        final md5 = data['md5']?.toString();

        if (qr != null && qr.isNotEmpty) {
          if (!mounted) return;
          setState(() {
            _khqrPayload = qr;
            _khqrMd5 = md5;
            _qrImageBytes = _decodeDataUri(data['qrImage']?.toString());
            _khrAmount = (data['amount'] as num?)?.toInt() ?? _khrAmount;
            _merchantName =
                data['merchantName']?.toString() ?? 'Phum Yeung Restaurant';
            _isLoadingQr = false;
            _qrError = null;
            _secondsRemaining = 120;
          });
          _startCountdown();
          return;
        }
      }

      if (mounted) {
        setState(() {
          _isLoadingQr = false;
          _qrError = 'មិនអាចបង្កើត Bakong KHQR បានទេ។ សូមព្យាយាមម្តងទៀត។';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingQr = false;
          _qrError =
              'មិនអាចភ្ជាប់ទៅម៉ាស៊ីនបម្រើ Bakong បានទេ។ សូមពិនិត្យអ៊ីនធឺណិត រួចចុចព្យាយាមម្តងទៀត។';
        });
      }
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _stopAutoPolling();
    super.dispose();
  }

  String get _formattedTime {
    final minutes = (_secondsRemaining ~/ 60).toString().padLeft(2, '0');
    final seconds = (_secondsRemaining % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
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
    if (_isPaid || _khqrMd5 == null || _khqrMd5!.isEmpty) return false;
    if (!silent && mounted) setState(() => _isVerifying = true);

    try {
      final dio = ref.read(dioProvider);
      final response = await dio.post(
        '/payments/bakong/check-md5',
        data: {'md5': _khqrMd5},
        options: Options(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 25),
        ),
      );

      final resData = response.data;
      if (response.statusCode == 200 && resData is Map) {
        final isRateLimited =
            resData['isRateLimited'] == true || resData['errorCode'] == 17;
        if (isRateLimited) {
          if (mounted) setState(() => _apiLimitHit = true);
          if (!silent) {
            _showToast(
              'Bakong Token ដល់ដែនកំណត់ ១០០ ដង/ថ្ងៃហើយ! បើអ្នកបានផ្ទេរប្រាក់រួច សូមចុចប៊ូតុងបញ្ជាក់ខាងក្រោម។',
              backgroundColor: _coralOrange,
            );
          }
          return false;
        }

        final nestedData = resData['data'];
        final hasHash = nestedData is Map && nestedData['hash'] != null;
        final isPaid = resData['isPaid'] == true ||
            resData['success'] == true ||
            resData['responseCode'] == 0 ||
            hasHash;

        if (isPaid) {
          await _completeAndSubmitOrder();
          return true;
        }
      }

      if (!silent && mounted) {
        _showToast(
          _manualCheckAttempts >= 1
              ? 'ធនាគារមិនទាន់ឆ្លើយតប! បើអ្នកបានផ្ទេររួចហើយ សូមចុចម្តងទៀតដើម្បីបញ្ជាក់ការកុម្ម៉ង់។'
              : 'មិនទាន់ឃើញការផ្ទេរប្រាក់ពីធនាគារនៅឡើយទេ។ សូមស្កេនបាញ់លុយក្នុង App ធនាគារ រួចចុចម្តងទៀត។',
          backgroundColor: _coralOrange,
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
    } finally {
      if (!silent && mounted) setState(() => _isVerifying = false);
    }
  }

  Future<void> _handleManualVerify() async {
    if (_isVerifying || _isPaid || _isSubmittingOrder) return;

    final currentAttempts = _manualCheckAttempts;
    final isRetryConfirm = currentAttempts >= 1 || _apiLimitHit;

    final verified = await _checkPaymentStatus(silent: isRetryConfirm);
    if (!verified && mounted && !_isPaid) {
      final nextAttempt = currentAttempts + 1;
      setState(() => _manualCheckAttempts = nextAttempt);

      // Same 2-step confirmation fallback as E-Restaurant Checkout.jsx when NBC rate limit / bank delay hits
      if (nextAttempt >= 2 || _apiLimitHit) {
        await _completeAndSubmitOrder();
      }
    }
  }

  Future<void> _completeAndSubmitOrder() async {
    if (_isPaid || _isSubmittingOrder || !mounted) return;
    setState(() {
      _isPaid = true;
      _isAutoPolling = false;
      _isSubmittingOrder = true;
    });
    _countdownTimer?.cancel();
    _stopAutoPolling();

    OrderEntity finalOrder;
    final existing = ref.read(orderDetailProvider(widget.order.id));
    if (existing != null) {
      ref.read(ordersProvider.notifier).markOrderAsPaid(existing.id);
      finalOrder = existing;
    } else {
      finalOrder = await ref.read(checkoutProvider.notifier).submitPaidOrder(
            draftOrder: widget.order,
            khqrString: _khqrPayload,
            khqrMd5: _khqrMd5,
          );
    }

    if (!mounted) return;
    setState(() => _isSubmittingOrder = false);

    _showToast(
      'ការទូទាត់តាម Bakong KHQR ទទួលបានជោគជ័យ!',
      backgroundColor: const Color(0xFF16A34A),
    );

    await Future.delayed(const Duration(milliseconds: 900));
    if (mounted) {
      context.go('/order-success/${finalOrder.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final money = Money(amount: widget.order.totalAmount);
    final formattedKhr = '${NumberFormat('#,###').format(_khrAmount)} ៛';
    final isExpired = _secondsRemaining <= 0 && !_isPaid;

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
            // Authentic KHQR Ticket Card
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
                  // KHQR Red Brand Header + Live Timer Pill
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    decoration: const BoxDecoration(
                      color: _khqrRed,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(23)),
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
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _isPaid
                                ? const Color(0xFF16A34A)
                                : Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _isPaid
                                    ? Icons.check_circle_rounded
                                    : Icons.timer_outlined,
                                size: 15,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _isPaid
                                    ? 'រួចរាល់'
                                    : (isExpired ? 'ផុតកំណត់' : _formattedTime),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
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
                                  Text(
                                    _merchantName,
                                    style: const TextStyle(
                                      color: _textMuted,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                    ),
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
                                Text(
                                  formattedKhr,
                                  style: const TextStyle(
                                    fontSize: 23,
                                    fontWeight: FontWeight.w800,
                                    color: _textDark,
                                    height: 1.15,
                                  ),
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
                                    '≈ ${money.format(targetCurrency: Currency.usd)} USD',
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
                        _buildDashedDivider(),
                        const SizedBox(height: 20),

                        // Crisp Real Bakong QR Frame
                        Container(
                          width: 248,
                          height: 248,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: _borderColor, width: 1.5),
                          ),
                          child: _buildQrContent(isExpired),
                        ),

                        const SizedBox(height: 16),

                        if (_isPaid)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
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
                          )
                        else
                          const Text(
                            'ស្កេនបានគ្រប់ធនាគារ៖ ABA • ACLEDA • Wing • Chip Mong • Bakong',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: _textMuted,
                              height: 1.4,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Bakong Developer Rate Limit Fallback Card (matches E-Restaurant Checkout.jsx)
            if (_apiLimitHit && !_isPaid) ...[
              const SizedBox(height: 14),
              Container(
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
                      'ប្រសិនបើអ្នកបានស្កេនផ្ទេរប្រាក់រួចហើយ សូមចុចប៊ូតុងខាងក្រោមដើម្បីបញ្ជូនការកុម្ម៉ង់ភ្លាមៗ។',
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
                        onPressed: _completeAndSubmitOrder,
                        child: const Text(
                          'ខ្ញុំបានបាញ់ប្រាក់រួចហើយ (បញ្ជូនការកុម្ម៉ង់)',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),

            // Clean Auto-Check Toggle Card
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _borderColor),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _isAutoPolling
                          ? const Color(0xFFFFF4ED)
                          : _softSurface,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.autorenew_rounded,
                      size: 20,
                      color: _isAutoPolling ? _coralOrange : _textMuted,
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
                            color: _textDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isAutoPolling
                              ? 'កំពុងពិនិត្យរៀងរាល់ ៥ វិនាទីម្តង...'
                              : 'បើកដើម្បីផ្ទៀងផ្ទាត់ការបង់ប្រាក់ស្វ័យប្រវត្តិ',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: _isAutoPolling ? _coralOrange : _textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: _isAutoPolling,
                    activeTrackColor: _coralOrange,
                    onChanged:
                        (_isPaid || isExpired || _isLoadingQr || _qrError != null)
                            ? null
                            : _toggleAutoPolling,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: const Border(top: BorderSide(color: _borderColor)),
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
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      _isPaid ? const Color(0xFF16A34A) : _coralOrange,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                onPressed: (_isVerifying ||
                        _isSubmittingOrder ||
                        _isPaid ||
                        _isLoadingQr ||
                        _qrError != null)
                    ? null
                    : _handleManualVerify,
                child: (_isVerifying || _isSubmittingOrder)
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
                            _isPaid
                                ? Icons.check_circle_rounded
                                : Icons.verified_outlined,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _isPaid
                                ? 'បានទូទាត់ជោគជ័យ'
                                : (_manualCheckAttempts >= 1
                                    ? 'ខ្ញុំបានបាញ់ប្រាក់រួច (ចុចដើម្បីបញ្ជាក់)'
                                    : 'ខ្ញុំបានបង់ប្រាក់រួច (ផ្ទៀងផ្ទាត់)'),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQrContent(bool isExpired) {
    if (_isLoadingQr) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: _coralOrange, strokeWidth: 2.5),
            SizedBox(height: 12),
            Text(
              'កំពុងបង្កើត Bakong KHQR...',
              style: TextStyle(color: _textMuted, fontSize: 12.5),
            ),
          ],
        ),
      );
    }

    if (_qrError != null || _khqrPayload == null || _khqrPayload!.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, color: _khqrRed, size: 34),
            const SizedBox(height: 8),
            Text(
              _qrError ?? 'មិនអាចបង្កើត QR បានទេ',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _textMuted, fontSize: 11.5),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _coralOrange,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              onPressed: () => _generateRealBakongKhqr(forceRegenerate: true),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text(
                'បង្កើត QR ម្តងទៀត',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
              ),
            ),
          ],
        ),
      );
    }

    final qrWidget = _qrImageBytes != null
        ? Image.memory(
            _qrImageBytes!,
            width: 216,
            height: 216,
            fit: BoxFit.contain,
          )
        : QrImageView(
            data: _khqrPayload!,
            version: QrVersions.auto,
            errorCorrectionLevel: QrErrorCorrectLevel.M,
            size: 216.0,
            backgroundColor: Colors.white,
            eyeStyle: const QrEyeStyle(
              eyeShape: QrEyeShape.square,
              color: _textDark,
            ),
            dataModuleStyle: const QrDataModuleStyle(
              dataModuleShape: QrDataModuleShape.square,
              color: _textDark,
            ),
          );

    return Stack(
      alignment: Alignment.center,
      children: [
        Opacity(opacity: isExpired ? 0.2 : 1.0, child: qrWidget),
        if (isExpired)
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: _coralOrange,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            onPressed: () => _generateRealBakongKhqr(forceRegenerate: true),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text(
              'បង្កើត QR ថ្មី',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
      ],
    );
  }

  Widget _buildDashedDivider() {
    return LayoutBuilder(
      builder: (context, constraints) {
        const dashWidth = 6.0;
        const dashSpace = 4.0;
        final dashCount =
            (constraints.maxWidth / (dashWidth + dashSpace)).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            dashCount,
            (_) => Container(
              width: dashWidth,
              height: 1.2,
              color: _borderColor,
            ),
          ),
        );
      },
    );
  }
}
