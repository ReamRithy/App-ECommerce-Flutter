import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../shared/widgets/app_back_button.dart';
import '../providers/customer_auth_provider.dart';

enum AuthMode { login, register, verify }

const Color _kAuthOrange = Color(0xFFF95620);
const Color _kAuthOrangeDeep = Color(0xFFC9390C);
const Color _kFieldFill = Color(0xFFF4F4F6);
const Color _kTextDark = Color(0xFF1A1A1A);
const Color _kTextMuted = Color(0xFF8E929B);

class AuthScreen extends ConsumerStatefulWidget {
  final AuthMode initialMode;

  const AuthScreen({
    super.key,
    this.initialMode = AuthMode.login,
  });

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  late AuthMode _mode;

  // Login controllers
  final _loginEmailController = TextEditingController();
  final _loginPasswordController = TextEditingController();
  final ValueNotifier<bool> _showLoginPasswordNotifier = ValueNotifier<bool>(false);

  // Register controllers (3 fields: name, email, password)
  final _registerNameController = TextEditingController();
  final _registerEmailController = TextEditingController();
  final _registerPasswordController = TextEditingController();
  final ValueNotifier<bool> _showRegisterPasswordNotifier =
      ValueNotifier<bool>(false);
  final ValueNotifier<bool> _agreeToTermsNotifier = ValueNotifier<bool>(true);

  // Verify controllers (6 digits)
  final List<TextEditingController> _otpControllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes = List.generate(6, (_) => FocusNode());

  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    for (int i = 0; i < 6; i++) {
      _otpFocusNodes[i].onKeyEvent = (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.backspace &&
            _otpControllers[i].text.isEmpty &&
            i > 0) {
          _otpControllers[i - 1].clear();
          _otpFocusNodes[i - 1].requestFocus();
          setState(() {});
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      };
    }
  }

  @override
  void dispose() {
    _loginEmailController.dispose();
    _loginPasswordController.dispose();
    _registerNameController.dispose();
    _registerEmailController.dispose();
    _registerPasswordController.dispose();
    _showLoginPasswordNotifier.dispose();
    _showRegisterPasswordNotifier.dispose();
    _agreeToTermsNotifier.dispose();
    for (final c in _otpControllers) {
      c.dispose();
    }
    for (final f in _otpFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _switchMode(AuthMode newMode) {
    setState(() {
      _mode = newMode;
    });
    ref.read(customerAuthProvider.notifier).clearMessages();
  }

  Future<void> _handleLogin() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final email = _loginEmailController.text.trim();
    final password = _loginPasswordController.text.trim();

    final success = await ref
        .read(customerAuthProvider.notifier)
        .login(email, password);

    if (mounted && success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🎉 ចូលប្រើប្រាស់ដោយជោគជ័យ!'),
          backgroundColor: Color(0xFF15803D),
        ),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/profile');
      }
    }
  }

  Future<void> _handleRegister() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (!_agreeToTermsNotifier.value) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('សូមយល់ព្រមតាមលក្ខខណ្ឌប្រើប្រាស់ជាមុនសិន'),
          backgroundColor: _kAuthOrange,
        ),
      );
      return;
    }

    final name = _registerNameController.text.trim();
    final email = _registerEmailController.text.trim();
    final password = _registerPasswordController.text.trim();

    final success = await ref
        .read(customerAuthProvider.notifier)
        .register(
          name: name,
          email: email,
          password: password,
        );

    if (mounted && success) {
      setState(() {
        _mode = AuthMode.verify;
      });
    }
  }

  Future<void> _handleVerify() async {
    final code = _otpControllers.map((c) => c.text).join();
    if (code.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('សូមបញ្ចូលលេខកូដសម្ងាត់ ៦ ខ្ទង់ឱ្យបានគ្រប់ចំនួន'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final email = ref.read(customerAuthProvider).unverifiedEmail ??
        _registerEmailController.text.trim();

    final success = await ref
        .read(customerAuthProvider.notifier)
        .verifyCode(email, code);

    if (mounted && success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🎉 គណនីរបស់អ្នកត្រូវបានផ្ទៀងផ្ទាត់ដោយជោគជ័យ!'),
          backgroundColor: Color(0xFF15803D),
        ),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/profile');
      }
    }
  }

  void _fillDevCode(String code) {
    final digits = code.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;
    final len = digits.length.clamp(0, 6);
    for (int i = 0; i < 6; i++) {
      _otpControllers[i].text = i < len ? digits[i] : '';
    }
    final focusIdx = (len < 6 ? len : 5);
    if (_otpFocusNodes[focusIdx].canRequestFocus) {
      _otpFocusNodes[focusIdx].requestFocus();
    }
    setState(() {});
  }

  void _handleOtpChanged(int index, String rawValue) {
    final digits = rawValue.replaceAll(RegExp(r'\D'), '');

    if (digits.isEmpty) {
      _otpControllers[index].clear();
      if (index > 0) {
        _otpFocusNodes[index - 1].requestFocus();
      }
      setState(() {});
      return;
    }

    if (digits.length > 1) {
      // Support pasting full 6-digit OTP into any box (even if box already had 1 digit)
      final pasted = digits.length > 6 ? digits.substring(digits.length - 6) : digits;
      final startIdx = pasted.length >= 6 ? 0 : index;
      int lastFilled = startIdx;
      for (int offset = 0;
          offset < pasted.length && (startIdx + offset) < 6;
          offset++) {
        final targetIdx = startIdx + offset;
        _otpControllers[targetIdx].value = TextEditingValue(
          text: pasted[offset],
          selection: const TextSelection.collapsed(offset: 1),
        );
        lastFilled = targetIdx;
      }
      final nextIdx = lastFilled < 5 ? lastFilled + 1 : 5;
      _otpFocusNodes[nextIdx].requestFocus();
      setState(() {});
      return;
    }

    // Single digit typed cleanly
    _otpControllers[index].value = TextEditingValue(
      text: digits,
      selection: const TextSelection.collapsed(offset: 1),
    );
    if (index < 5) {
      _otpFocusNodes[index + 1].requestFocus();
    } else {
      _otpFocusNodes[index].unfocus();
    }
    setState(() {});
  }

  Future<void> _pasteOtpFromClipboard() async {
    final clip = await Clipboard.getData(Clipboard.kTextPlain);
    final digits = (clip?.text ?? '').replaceAll(RegExp(r'\D'), '');
    if (!mounted) return;
    if (digits.length < 6) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('មិនទាន់មានលេខកូដ ៦ ខ្ទង់ក្នុង Clipboard ទេ'),
          backgroundColor: _kAuthOrange,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    _fillDevCode(digits.substring(0, 6));
    HapticFeedback.selectionClick();
  }

  void _showForgotPasswordDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('ភ្លេចពាក្យសម្ងាត់?', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text(
          'សូមទាក់ទងផ្នែកបម្រើអតិថិជនតាមរយៈ Telegram: @phum_yeung_support ឬទូរស័ព្ទ 012 345 678 ដើម្បីកំណត់ពាក្យសម្ងាត់ឡើងវិញ។',
          style: TextStyle(fontSize: 13, height: 1.5),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _kAuthOrange),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('យល់ព្រម'),
          ),
        ],
      ),
    );
  }

  void _showTermsDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('លក្ខខណ្ឌប្រើប្រាស់', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text(
          'ដោយការចុះឈ្មោះគណនី អ្នកយល់ព្រមផ្តល់ព័ត៌មានត្រឹមត្រូវសម្រាប់ការដឹកជញ្ជូនម្ហូបអាហារ និងការទំនាក់ទំនងពីភោជនីយដ្ឋាន ភូមិយើង។',
          style: TextStyle(fontSize: 13, height: 1.5),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _kAuthOrange),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('យល់ព្រម'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Follow Riverpod ref.listen rule for side effects without triggering rebuilds
    ref.listen<CustomerAuthState>(customerAuthProvider, (previous, next) {
      if (previous?.unverifiedEmail == null &&
          next.unverifiedEmail != null &&
          _mode == AuthMode.login &&
          mounted) {
        setState(() {
          _mode = AuthMode.verify;
        });
      }
    });

    final authState = ref.watch(customerAuthProvider);
    final isLogin = _mode == AuthMode.login;
    final headerHeight = isLogin ? 320.0 : 240.0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF9F9FB),
        body: SingleChildScrollView(
          child: Stack(
            children: [
              // 1. Top Orange-Tinted Culinary Backdrop matching reference
              _AuthHeroBackdrop(
                height: headerHeight,
                mode: _mode,
                unverifiedEmail:
                    authState.unverifiedEmail ?? _registerEmailController.text,
                onBack: () {
                  if (_mode == AuthMode.verify) {
                    setState(() => _mode = AuthMode.login);
                  } else if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/profile');
                  }
                },
              ),

              // 2. Overlapping White Rounded Card
              Padding(
                padding: EdgeInsets.fromLTRB(
                  18,
                  isLogin ? 250 : 180,
                  18,
                  28,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.07),
                            blurRadius: 22,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Alert Banners
                            if (authState.errorMessage != null)
                              _AuthAlertBanner(
                                message: authState.errorMessage!,
                                isError: true,
                              ),
                            if (authState.successMessage != null)
                              _AuthAlertBanner(
                                message: authState.successMessage!,
                                isError: false,
                              ),

                            // Dev Code Auto-Fill Card
                            if (_mode == AuthMode.verify && authState.devCode != null)
                              _AuthDevCodeCard(
                                devCode: authState.devCode!,
                                onAutoFill: () => _fillDevCode(authState.devCode!),
                              ),

                            // Active Form Body
                            switch (_mode) {
                              AuthMode.login => _buildLoginForm(authState),
                              AuthMode.register => _buildRegisterForm(authState),
                              AuthMode.verify => _buildVerifyForm(authState),
                            },
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 1. Login Form matching Reference Image 2
  Widget _buildLoginForm(CustomerAuthState authState) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AuthCleanField(
          controller: _loginEmailController,
          label: 'អ៊ីមែល',
          hintText: 'example@gmail.com',
          prefixIcon: const Icon(Icons.email_outlined, size: 19, color: _kTextMuted),
          keyboardType: TextInputType.emailAddress,
          validator: (value) {
            final v = value?.trim() ?? '';
            if (v.isEmpty) return 'សូមបញ្ចូលអ៊ីមែលរបស់អ្នក';
            if (!v.contains('@') || !v.contains('.')) {
              return 'ទម្រង់អ៊ីមែលមិនត្រឹមត្រូវទេ';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        ValueListenableBuilder<bool>(
          valueListenable: _showLoginPasswordNotifier,
          builder: (_, showPassword, _) {
            return _AuthCleanField(
              controller: _loginPasswordController,
              label: 'ពាក្យសម្ងាត់',
              hintText: '••••••••••••',
              prefixIcon: const Icon(Icons.lock_outline, size: 19, color: _kTextMuted),
              keyboardType: TextInputType.visiblePassword,
              obscureText: !showPassword,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'សូមបញ្ចូលពាក្យសម្ងាត់របស់អ្នក';
                }
                if (value.length < 6) {
                  return 'ពាក្យសម្ងាត់ត្រូវមានយ៉ាងតិច ៦ តួអក្សរ';
                }
                return null;
              },
              suffixIcon: IconButton(
                icon: Icon(
                  showPassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                  color: _kTextDark,
                ),
                onPressed: () {
                  _showLoginPasswordNotifier.value = !showPassword;
                },
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: GestureDetector(
            onTap: _showForgotPasswordDialog,
            child: const Text(
              'ភ្លេចពាក្យសម្ងាត់?',
              style: TextStyle(
                color: _kAuthOrange,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
                decorationColor: _kAuthOrange,
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        _PrimaryPillButton(
          label: 'ចូលគណនី',
          isLoading: authState.isLoading,
          onPressed: _handleLogin,
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'មិនទាន់មានគណនីមែនទេ? ',
              style: TextStyle(color: _kTextDark, fontSize: 12.5),
            ),
            GestureDetector(
              onTap: () => _switchMode(AuthMode.register),
              child: const Text(
                'ចុះឈ្មោះ',
                style: TextStyle(
                  color: _kAuthOrange,
                  fontWeight: FontWeight.bold,
                  fontSize: 12.5,
                  decoration: TextDecoration.underline,
                  decorationColor: _kAuthOrange,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // 2. Register Form matching Reference Image 1
  Widget _buildRegisterForm(CustomerAuthState authState) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AuthCleanField(
          controller: _registerNameController,
          label: 'ឈ្មោះពេញ',
          hintText: 'ឧ. សុខ សាន',
          prefixIcon: const Icon(Icons.person_outline, size: 19, color: _kTextMuted),
          validator: (value) {
            if (value == null || value.trim().length < 2) {
              return 'សូមបញ្ចូលឈ្មោះពេញ (យ៉ាងតិច ២ តួអក្សរ)';
            }
            return null;
          },
        ),
        const SizedBox(height: 14),
        _AuthCleanField(
          controller: _registerEmailController,
          label: 'អ៊ីមែល',
          hintText: 'example@gmail.com',
          prefixIcon: const Icon(Icons.email_outlined, size: 19, color: _kTextMuted),
          keyboardType: TextInputType.emailAddress,
          validator: (value) {
            final v = value?.trim() ?? '';
            if (v.isEmpty) return 'សូមបញ្ចូលអ៊ីមែលរបស់អ្នក';
            if (!v.contains('@') || !v.contains('.')) {
              return 'ទម្រង់អ៊ីមែលមិនត្រឹមត្រូវទេ';
            }
            return null;
          },
        ),
        const SizedBox(height: 14),
        ValueListenableBuilder<bool>(
          valueListenable: _showRegisterPasswordNotifier,
          builder: (_, showPassword, _) {
            return _AuthCleanField(
              controller: _registerPasswordController,
              label: 'ពាក្យសម្ងាត់',
              hintText: '••••••••••••',
              prefixIcon: const Icon(Icons.lock_outline, size: 19, color: _kTextMuted),
              keyboardType: TextInputType.visiblePassword,
              obscureText: !showPassword,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'សូមបញ្ចូលពាក្យសម្ងាត់';
                }
                if (value.length < 6) {
                  return 'ពាក្យសម្ងាត់ត្រូវមានយ៉ាងតិច ៦ តួអក្សរ';
                }
                return null;
              },
              suffixIcon: IconButton(
                icon: Icon(
                  showPassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                  color: _kTextDark,
                ),
                onPressed: () {
                  _showRegisterPasswordNotifier.value = !showPassword;
                },
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: ValueListenableBuilder<bool>(
                valueListenable: _agreeToTermsNotifier,
                builder: (_, agreed, _) {
                  return Checkbox(
                    value: agreed,
                    activeColor: _kAuthOrange,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5)),
                    side: const BorderSide(color: Color(0xFFD1D5DB), width: 1.5),
                    onChanged: (val) =>
                        _agreeToTermsNotifier.value = val ?? false,
                  );
                },
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'យល់ព្រមតាម ',
              style: TextStyle(fontSize: 12.5, color: _kTextDark),
            ),
            Flexible(
              child: GestureDetector(
                onTap: _showTermsDialog,
                child: const Text(
                  'លក្ខខណ្ឌប្រើប្រាស់',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: _kAuthOrange,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.underline,
                    decorationColor: _kAuthOrange,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _PrimaryPillButton(
          label: 'ចុះឈ្មោះ',
          isLoading: authState.isLoading,
          onPressed: _handleRegister,
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'មានគណនីរួចហើយ? ',
              style: TextStyle(color: _kTextDark, fontSize: 12.5),
            ),
            GestureDetector(
              onTap: () => _switchMode(AuthMode.login),
              child: const Text(
                'ចូលគណនី',
                style: TextStyle(
                  color: _kAuthOrange,
                  fontWeight: FontWeight.bold,
                  fontSize: 12.5,
                  decoration: TextDecoration.underline,
                  decorationColor: _kAuthOrange,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // 3. Verify OTP Form (Clean 6-Digit Boxes + Full Paste Support)
  Widget _buildVerifyForm(CustomerAuthState authState) {
    final targetEmail =
        authState.unverifiedEmail ?? _registerEmailController.text.trim();
    final filledCount = _otpControllers.where((c) => c.text.isNotEmpty).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF8F9FB),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFECEEF2)),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFF1EB),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.mark_email_read_outlined,
                  size: 18,
                  color: _kAuthOrange,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'បញ្ចូល ឬបិទភ្ជាប់លេខកូដ ៦ ខ្ទង់',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: _kTextDark,
                      ),
                    ),
                    if (targetEmail.isNotEmpty)
                      Text(
                        targetEmail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: _kTextMuted,
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                '$filledCount/6',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: filledCount == 6 ? const Color(0xFF16A34A) : _kTextMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: List.generate(6, (index) {
            final isFilled = _otpControllers[index].text.isNotEmpty;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: index < 5 ? 8 : 0),
                child: SizedBox(
                  height: 54,
                  child: TextField(
                    controller: _otpControllers[index],
                    focusNode: _otpFocusNodes[index],
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    autofillHints: index == 0 ? const [AutofillHints.oneTimeCode] : null,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: _kAuthOrange,
                    ),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: isFilled
                          ? const Color(0xFFFFF6F2)
                          : const Color(0xFFF5F6F8),
                      contentPadding: EdgeInsets.zero,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: isFilled
                              ? _kAuthOrange.withValues(alpha: 0.45)
                              : const Color(0xFFE5E7EB),
                          width: 1.2,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            const BorderSide(color: _kAuthOrange, width: 1.8),
                      ),
                    ),
                    onChanged: (value) => _handleOtpChanged(index, value),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.center,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: _kAuthOrange,
              backgroundColor: const Color(0xFFFFF7F3),
              side: BorderSide(color: _kAuthOrange.withValues(alpha: 0.3)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            onPressed: _pasteOtpFromClipboard,
            icon: const Icon(Icons.content_paste_rounded, size: 15),
            label: const Text(
              'បិទភ្ជាប់លេខកូដទាំងអស់ (Paste)',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 20),
        _PrimaryPillButton(
          label: 'ផ្ទៀងផ្ទាត់',
          isLoading: authState.isLoading,
          onPressed: _handleVerify,
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'មិនទាន់ទទួលបានលេខកូដ? ',
              style: TextStyle(color: _kTextMuted, fontSize: 12.5),
            ),
            InkWell(
              onTap: () {
                final email =
                    authState.unverifiedEmail ?? _registerEmailController.text;
                if (email.isNotEmpty) {
                  ref.read(customerAuthProvider.notifier).resendCode(email);
                }
              },
              borderRadius: BorderRadius.circular(6),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  'ផ្ញើឡើងវិញ',
                  style: TextStyle(
                    color: _kAuthOrange,
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                    decoration: TextDecoration.underline,
                    decorationColor: _kAuthOrange,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Center(
          child: TextButton(
            onPressed: () => _switchMode(AuthMode.login),
            child: const Text(
              '← ត្រឡប់ទៅចូលគណនី',
              style: TextStyle(color: _kTextMuted, fontSize: 12.5),
            ),
          ),
        ),
      ],
    );
  }
}

class _AuthAlertBanner extends StatelessWidget {
  final String message;
  final bool isError;

  const _AuthAlertBanner({required this.message, required this.isError});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isError ? const Color(0xFFFEE2E2) : const Color(0xFFDCFCE7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isError ? const Color(0xFFFCA5A5) : const Color(0xFF86EFAC),
        ),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            size: 18,
            color: isError ? const Color(0xFFB91C1C) : const Color(0xFF15803D),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                color:
                    isError ? const Color(0xFFB91C1C) : const Color(0xFF15803D),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthDevCodeCard extends StatelessWidget {
  final String devCode;
  final VoidCallback onAutoFill;

  const _AuthDevCodeCard({required this.devCode, required this.onAutoFill});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        children: [
          const Text(
            '⚠️ លេខកូដផ្ទៀងផ្ទាត់សាកល្បង',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Color(0xFF92400E),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Dev Code: $devCode',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: _kAuthOrange,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(width: 10),
              InkWell(
                onTap: onAutoFill,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Text(
                    '(បំពេញស្វ័យប្រវត្តិ)',
                    style: TextStyle(
                      fontSize: 12,
                      color: _kAuthOrange,
                      decoration: TextDecoration.underline,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AuthCleanField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hintText;
  final bool obscureText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final TextInputType keyboardType;
  final FormFieldValidator<String>? validator;

  const _AuthCleanField({
    required this.controller,
    required this.label,
    required this.hintText,
    this.obscureText = false,
    this.prefixIcon,
    this.suffixIcon,
    this.keyboardType = TextInputType.text,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: _kTextDark,
          ),
        ),
        const SizedBox(height: 7),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: validator,
          style: const TextStyle(fontSize: 13.5, color: _kTextDark),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 13),
            prefixIcon: prefixIcon,
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: _kFieldFill,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _kAuthOrange, width: 1.4),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide:
                  const BorderSide(color: Colors.redAccent, width: 1.2),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide:
                  const BorderSide(color: Colors.redAccent, width: 1.4),
            ),
          ),
        ),
      ],
    );
  }
}

class _AuthHeroBackdrop extends StatelessWidget {
  final double height;
  final AuthMode mode;
  final String unverifiedEmail;
  final VoidCallback onBack;

  const _AuthHeroBackdrop({
    required this.height,
    required this.mode,
    required this.unverifiedEmail,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final isLogin = mode == AuthMode.login;
    final title = isLogin
        ? 'សូមស្វាគមន៍ត្រឡប់មកវិញ!'
        : mode == AuthMode.register
            ? 'បង្កើតគណនីថ្មី'
            : 'ផ្ទៀងផ្ទាត់លេខកូដ';
    final subtitle = isLogin
        ? 'សូមបញ្ចូលអ៊ីមែល និងពាក្យសម្ងាត់ដើម្បីចូលគណនី'
        : mode == AuthMode.register
            ? 'សូមបំពេញព័ត៌មានខាងក្រោមដើម្បីបង្កើតគណនី'
            : 'សូមបញ្ចូលលេខកូដ ៦ ខ្ទង់ដែលបានផ្ញើទៅកាន់ $unverifiedEmail';

    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Culinary background photo with warm orange gradient overlay
          CachedNetworkImage(
            imageUrl:
                'https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=900&q=75',
            fit: BoxFit.cover,
            memCacheWidth: 720,
            memCacheHeight: 540,
            fadeInDuration: const Duration(milliseconds: 120),
            errorWidget: (_, _, _) => Container(color: _kAuthOrangeDeep),
          ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  _kAuthOrange.withValues(alpha: 0.84),
                  _kAuthOrangeDeep.withValues(alpha: 0.90),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: AppBackButton(onPressed: onBack),
                  ),
                  if (isLogin) ...[
                    Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(color: Colors.white, width: 2.5),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.16),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/images/phum_yeung_logo.jpg',
                          fit: BoxFit.cover,
                          cacheWidth: 198,
                          cacheHeight: 198,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.restaurant_rounded,
                            color: _kAuthOrange,
                            size: 32,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ] else
                    const SizedBox(height: 4),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 12.5,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryPillButton extends StatelessWidget {
  final String label;
  final bool isLoading;
  final VoidCallback onPressed;

  const _PrimaryPillButton({
    required this.label,
    required this.isLoading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: _kAuthOrange,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
        ),
        onPressed: isLoading ? null : onPressed,
        child: isLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
              )
            : Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
      ),
    );
  }
}
