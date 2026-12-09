import 'package:flutter/material.dart';
import '../firebase/auth_service.dart';
import '../i18n/translations.dart';
import '../services/analytics_service.dart';
import '../theme/tokens.dart';

enum AuthMode { signin, signup, forgot }

class AuthFormContent extends StatefulWidget {
  final bool isRTL;
  final AppStrings strings;
  final AuthMode initialMode;
  final VoidCallback onSuccess;

  const AuthFormContent({
    super.key,
    required this.isRTL,
    required this.strings,
    this.initialMode = AuthMode.signup,
    required this.onSuccess,
  });

  @override
  State<AuthFormContent> createState() => _AuthFormContentState();
}

class _AuthFormContentState extends State<AuthFormContent> {
  late AuthMode _mode;
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _showPassword = false;
  bool _loading = false;
  bool _googleLoading = false;
  String? _errorMsg;
  String? _infoMsg;

  Future<void> _signInGoogle() async {
    setState(() {
      _errorMsg = null;
      _infoMsg = null;
      _googleLoading = true;
    });
    final isAr = widget.isRTL;
    try {
      final user = await AuthService.signInGoogle();
      if (user != null) {
        await AnalyticsService.trackEvent(
          'auth_signin_google',
          userId: user.uid,
        );
        widget.onSuccess();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMsg = AuthService.mapError(e, isAr));
      }
    } finally {
      if (mounted) setState(() => _googleLoading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _errorMsg = null;
      _infoMsg = null;
    });

    final isAr = widget.isRTL;
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;

    if (_mode == AuthMode.forgot) {
      if (email.isEmpty || !email.contains('@')) {
        setState(() {
          _errorMsg = isAr
              ? 'أدخل بريدك الإلكتروني أولاً لاستعادة كلمة المرور.'
              : 'Enter your email address first.';
        });
        return;
      }
      setState(() => _loading = true);
      try {
        await AuthService.resetPasswordEmail(email);
        setState(() {
          _infoMsg = isAr
              ? 'تم إرسال رابط إعادة تعيين كلمة المرور إلى بريدك الإلكتروني.'
              : 'Password reset link sent to your email.';
        });
      } catch (e) {
        setState(() => _errorMsg = AuthService.mapError(e, isAr));
      } finally {
        if (mounted) setState(() => _loading = false);
      }
      return;
    }

    if (_mode == AuthMode.signup && _nameCtrl.text.trim().length < 2) {
      setState(() {
        _errorMsg = isAr
            ? 'أدخل اسمك الكامل (حرفين على الأقل).'
            : 'Please enter your name (at least 2 characters).';
      });
      return;
    }

    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _errorMsg = isAr
            ? 'أدخل بريداً إلكترونياً صحيحاً.'
            : 'Enter a valid email address.';
      });
      return;
    }

    if (pass.length < 6) {
      setState(() {
        _errorMsg = isAr
            ? 'كلمة المرور يجب أن تكون 6 أحرف على الأقل.'
            : 'Password must be at least 6 characters.';
      });
      return;
    }

    if (_mode == AuthMode.signup && pass != _confirmCtrl.text) {
      setState(() {
        _errorMsg =
            isAr ? 'كلمتا المرور غير متطابقتين.' : 'Passwords do not match.';
      });
      return;
    }

    setState(() => _loading = true);
    try {
      final user = _mode == AuthMode.signup
          ? await AuthService.signUpEmail(email, pass, _nameCtrl.text)
          : await AuthService.signInEmail(email, pass);
      await AnalyticsService.trackEvent(
        'auth_signed_in',
        params: {'mode': _mode.name},
        userId: user.uid,
      );
      widget.onSuccess();
    } catch (e) {
      setState(() => _errorMsg = AuthService.mapError(e, isAr));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _buildField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    required String hint,
    bool obscure = false,
    bool isPassword = false,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFDFB),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.borderStrong),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: AppColors.textSecondary),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: controller,
                  obscureText: obscure,
                  keyboardType: keyboardType,
                  style: const TextStyle(
                      color: AppColors.textPrimary, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: const TextStyle(color: AppColors.textMuted),
                    border: InputBorder.none,
                    isDense: true,
                  ),
                ),
              ),
              if (isPassword)
                GestureDetector(
                  onTap: () => setState(() => _showPassword = !_showPassword),
                  child: Icon(
                    _showPassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isRTL;
    final title = _mode == AuthMode.signup
        ? (isAr ? 'أنشئ حسابك في ضِل' : 'Create Your Account')
        : _mode == AuthMode.forgot
            ? (isAr ? 'استعادة كلمة المرور' : 'Reset Password')
            : (isAr ? 'تسجيل الدخول' : 'Sign In');

    final subtitle = _mode == AuthMode.signup
        ? (isAr
            ? 'احفظ رحلاتك المفضلة وتنبيهات الشمس على حسابك السحابي.'
            : 'Save your favorite routes and sun alerts in the cloud.')
        : _mode == AuthMode.forgot
            ? (isAr
                ? 'سنرسل لك رابطاً آمنًا على بريدك الإلكتروني لإعادة تعيين كلمة المرور.'
                : 'We will email you a secure link to reset your password.')
            : (isAr
                ? 'سجّل الدخول لحسابك لمزامنة رحلاتك وتفضيلاتك فوراً.'
                : 'Sign in to sync your saved trips and preferences.');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_mode != AuthMode.forgot) ...[
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF0E2),
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: AppColors.borderStrong),
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _mode = AuthMode.signup;
                      _errorMsg = null;
                      _infoMsg = null;
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _mode == AuthMode.signup
                            ? Colors.white
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: _mode == AuthMode.signup
                            ? Border.all(color: AppColors.borderSubtle)
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        isAr ? 'إنشاء حساب' : 'Create Account',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: _mode == AuthMode.signup
                              ? FontWeight.w800
                              : FontWeight.w700,
                          color: _mode == AuthMode.signup
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _mode = AuthMode.signin;
                      _errorMsg = null;
                      _infoMsg = null;
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _mode == AuthMode.signin
                            ? Colors.white
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: _mode == AuthMode.signin
                            ? Border.all(color: AppColors.borderSubtle)
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        isAr ? 'تسجيل الدخول' : 'Sign In',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: _mode == AuthMode.signin
                              ? FontWeight.w800
                              : FontWeight.w700,
                          color: _mode == AuthMode.signin
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.cardWhite,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.borderSubtle),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF784614).withValues(alpha: 0.06),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              if (_mode == AuthMode.signup) ...[
                _buildField(
                  label: isAr ? 'الاسم الكامل' : 'Full Name',
                  controller: _nameCtrl,
                  icon: Icons.person_outline,
                  hint: isAr ? 'مثال: أنس منير' : 'e.g. Anas Monier',
                ),
                const SizedBox(height: 12),
              ],
              _buildField(
                label: widget.strings.email,
                controller: _emailCtrl,
                icon: Icons.mail_outline,
                hint: 'name@example.com',
                keyboardType: TextInputType.emailAddress,
              ),
              if (_mode != AuthMode.forgot) ...[
                const SizedBox(height: 12),
                _buildField(
                  label: widget.strings.password,
                  controller: _passCtrl,
                  icon: Icons.lock_outline,
                  hint: '••••••••',
                  obscure: !_showPassword,
                  isPassword: true,
                ),
              ],
              if (_mode == AuthMode.signup) ...[
                const SizedBox(height: 12),
                _buildField(
                  label: isAr ? 'تأكيد كلمة المرور' : 'Confirm Password',
                  controller: _confirmCtrl,
                  icon: Icons.check_circle_outline,
                  hint: '••••••••',
                  obscure: !_showPassword,
                ),
              ],
              if (_mode == AuthMode.signin) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _mode = AuthMode.forgot;
                      _errorMsg = null;
                      _infoMsg = null;
                    }),
                    child: Text(
                      isAr ? 'نسيت كلمة المرور؟' : 'Forgot password?',
                      style: const TextStyle(
                        color: AppColors.accentDim,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
              if (_errorMsg != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDECEC),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: const Color(0xFFF3B4B4)),
                  ),
                  child: Text(
                    _errorMsg!,
                    style: const TextStyle(
                      color: AppColors.error,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              if (_infoMsg != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE9F7EF),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: const Color(0xFFA9DFBF)),
                  ),
                  child: Text(
                    _infoMsg!,
                    style: const TextStyle(
                      color: AppColors.ok,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                height: 54,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.btnDark,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                    elevation: 0,
                  ),
                  onPressed: _loading ? null : _submit,
                  child: _loading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2),
                        )
                      : Text(
                          _mode == AuthMode.signup
                              ? (isAr
                                  ? 'إنشاء الحساب والبدء'
                                  : 'Create Account & Start')
                              : _mode == AuthMode.forgot
                                  ? (isAr
                                      ? 'إرسال رابط الاستعادة'
                                      : 'Send Reset Link')
                                  : (isAr
                                      ? 'تسجيل الدخول والبدء'
                                      : 'Sign In & Start'),
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                ),
              ),
              if (_mode != AuthMode.forgot) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(child: Divider(color: AppColors.borderSubtle)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        isAr ? 'أو' : 'or',
                        style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w700),
                      ),
                    ),
                    const Expanded(child: Divider(color: AppColors.borderSubtle)),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AppColors.borderStrong),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: (_loading || _googleLoading)
                        ? null
                        : _signInGoogle,
                    child: _googleLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: AppColors.textPrimary),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFF3F4F6),
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: const Text(
                                  'G',
                                  style: TextStyle(
                                    color: Color(0xFFDB4437),
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                isAr
                                    ? 'المتابعة عبر Google'
                                    : 'Continue with Google',
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
              if (_mode == AuthMode.forgot)
                TextButton(
                  onPressed: () => setState(() {
                    _mode = AuthMode.signin;
                    _errorMsg = null;
                    _infoMsg = null;
                  }),
                  child: Text(
                    isAr ? 'العودة لتسجيل الدخول' : 'Back to Sign In',
                    style: const TextStyle(
                        color: AppColors.accentDim,
                        fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
  }
}
