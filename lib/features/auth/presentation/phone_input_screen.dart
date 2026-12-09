import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/brand_logo_widget.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/custom_text_field.dart';
import 'auth_notifier.dart';

class PhoneInputScreen extends ConsumerStatefulWidget {
  const PhoneInputScreen({super.key});

  @override
  ConsumerState<PhoneInputScreen> createState() => _PhoneInputScreenState();
}

class _PhoneInputScreenState extends ConsumerState<PhoneInputScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _phoneController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);
    final isNeedRegistration = authState.status == AuthStatus.needRegistration;
    final isLoading = authState.status == AuthStatus.loading;

    ref.listen<AuthState>(authNotifierProvider, (previous, next) {
      if (ModalRoute.of(context)?.isCurrent != true) return;
      if (previous?.status != next.status) {
        if (next.status == AuthStatus.otpSent) {
          context.push('/auth/otp');
        } else if (next.status == AuthStatus.authenticated) {
          context.go('/home');
        }
      }
    });

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 32),
                // Logo & Header Dinamis
                const Center(
                  child: BrandLogoWidget(
                    size: 72,
                    showText: true,
                  ),
                ),
                const SizedBox(height: 32),

                Text(
                  'Masuk atau daftar',
                  style: AppTypography.displayMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Masukkan nomor WhatsApp untuk menerima kode verifikasi.',
                  style: AppTypography.bodyMedium,
                ),
                const SizedBox(height: 24),

                // Error Banner
                if (authState.errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.errorBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: AppColors.error, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            authState.errorMessage!,
                            style: AppTypography.bodySmall.copyWith(color: AppColors.error),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // Input Nomor Telepon
                CustomTextField(
                  controller: _phoneController,
                  label: 'Nomor WhatsApp',
                  hint: '812 3456 7890',
                  keyboardType: TextInputType.phone,
                  inputFormatters: const [_IndonesianPhoneInputFormatter()],
                  maxLength: 13,
                  readOnly: isNeedRegistration,
                  prefix: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                    child: Text(
                      '+62',
                      style: AppTypography.bodyLarge.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryNavy,
                      ),
                    ),
                  ),
                  validator: (value) {
                    final digits = value?.replaceAll(RegExp(r'\D'), '') ?? '';
                    if (!RegExp(r'^8\d{8,12}$').hasMatch(digits)) {
                      return 'Masukkan 9–13 digit nomor setelah +62';
                    }
                    return null;
                  },
                ),

                // Form Registrasi (Animasi jika nomor belum terdaftar)
                AnimatedCrossFade(
                  duration: const Duration(milliseconds: 300),
                  crossFadeState: isNeedRegistration ? CrossFadeState.showSecond : CrossFadeState.showFirst,
                  firstChild: const SizedBox.shrink(),
                  secondChild: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.infoBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.info_outline, color: AppColors.info, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Nomor Anda belum terdaftar. Lengkapi nama untuk membuat akun baru.',
                                style: AppTypography.bodySmall.copyWith(color: AppColors.info),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      CustomTextField(
                        controller: _nameController,
                        label: 'Nama Lengkap',
                        hint: 'Masukkan nama lengkap',
                        validator: (value) {
                          if (isNeedRegistration && (value == null || value.trim().isEmpty)) {
                            return 'Nama lengkap wajib diisi';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      CustomTextField(
                        controller: _emailController,
                        label: 'Email (Opsional)',
                        hint: 'Masukkan email',
                        keyboardType: TextInputType.emailAddress,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                // Tombol Lanjut
                CustomButton(
                  text: isNeedRegistration ? 'Daftar Sekarang' : 'Lanjut',
                  isLoading: isLoading,
                  backgroundColor: AppColors.primaryNavy,
                  onPressed: () {
                    if (_formKey.currentState?.validate() ?? false) {
                      if (isNeedRegistration) {
                        ref.read(authNotifierProvider.notifier).submitRegistration(
                              name: _nameController.text.trim(),
                              email: _emailController.text.trim(),
                            );
                      } else {
                        ref.read(authNotifierProvider.notifier).submitPhone(_phoneController.text.trim());
                      }
                    }
                  },
                ),

                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IndonesianPhoneInputFormatter extends TextInputFormatter {
  const _IndonesianPhoneInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0062')) {
      digits = digits.substring(4);
    } else if (digits.startsWith('62')) {
      digits = digits.substring(2);
    }
    if (digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (digits.length > 13) {
      digits = digits.substring(0, 13);
    }

    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
      composing: TextRange.empty,
    );
  }
}
