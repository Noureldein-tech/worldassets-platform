import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import 'bloc/auth_bloc.dart';
import 'bloc/auth_event.dart';
import 'bloc/auth_state.dart';
import 'widgets/premium_loading_overlay.dart';
import 'widgets/auth_layout.dart';
import 'widgets/auth_provider_config.dart';
import 'widgets/auth_provider_detector.dart';
import 'package:get_it/get_it.dart';
import '../domain/repositories/auth_repository.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({
    super.key,
    this.onSignUp,
    this.onSignIn,
    this.onContinueWithEmail,
  });

  final VoidCallback? onSignUp;
  final VoidCallback? onSignIn;
  final ValueChanged<String>? onContinueWithEmail;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _emailController = TextEditingController();
  bool _isSending = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _performSignUp() async {
    final email = _emailController.text.replaceAll(RegExp(r'[\u200e\u200f\u200b\u200c\u200d\u00a0\u2007\u202f\s]'), '').trim();
    final localizations = AppLocalizations.of(context)!;

    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(localizations.translate('email_field_required')),
        backgroundColor: AppColors.danger,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
      return;
    }
    if (!RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$')
        .hasMatch(email)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(localizations.translate('email_invalid')),
        backgroundColor: AppColors.danger,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
      return;
    }

    setState(() => _isSending = true);

    try {
      final authRepository = GetIt.instance<AuthRepository>();
      final result = await authRepository.sendEmailOtp(email);
      await result.fold(
        (failure) async {
          throw FirebaseAuthException(
            code: 'send-otp-failed',
            message: failure.message,
          );
        },
        (_) async {
          if (!mounted) return;
          widget.onContinueWithEmail?.call(email);
        },
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.message ?? localizations.translate('otp_send_failed')),
        backgroundColor: AppColors.danger,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(localizations.translate('otp_send_failed')),
        backgroundColor: AppColors.danger,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is Authenticated) {
          widget.onSignUp?.call();
        } else if (state is AuthSocialSignedIn) {
          // After Google/Apple sign-in always show set-password prompt
          Navigator.of(context).pushNamedAndRemoveUntil(
            AppRoutes.secureAccount,
            (route) => false,
          );
        } else if (state is AuthError) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(state.message),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ));
        }
      },
      builder: (context, state) {
        final isLoading = state is AuthLoading || _isSending;
        final localizations = AppLocalizations.of(context)!;
        return PremiumLoadingOverlay(
          isLoading: isLoading,
          message: localizations.translate('sending_verification'),
          child: AuthLayout(
            title: localizations.translate('signup_title'),
            subtitle: localizations.translate('create_account_title'),
            children: [
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _performSignUp(),
                decoration: InputDecoration(
                  labelText: localizations.translate('email'),
                  prefixIcon: const Icon(Icons.mail_outline),
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: isLoading ? null : _performSignUp,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.black,
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  localizations.translate('signup'),
                ),
              ),
              _buildSocialSection(context, isLoading, localizations, theme),
              const SizedBox(height: 32),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    localizations.translate('already_have_account'),
                    style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white70),
                  ),
                  TextButton(
                    onPressed: widget.onSignIn,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      textStyle: const TextStyle(fontWeight: FontWeight.bold),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      localizations.translate('sign_in_caps'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSocialSection(
    BuildContext context,
    bool isLoading,
    AppLocalizations localizations,
    ThemeData theme,
  ) {
    final providers = AuthProviderDetector.getAvailableProviders();
    if (providers.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.2))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                localizations.translate('or'),
                style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white70),
              ),
            ),
            Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.2))),
          ],
        ),
        const SizedBox(height: 24),
        ...providers.map((AuthProviderConfig provider) {
          final isApple = provider.name == 'Apple';
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _SocialButton(
              iconAsset: provider.iconAsset,
              label: isApple
                  ? localizations.translate('signup_apple')
                  : localizations.translate('signup_google'),
              backgroundColor: isApple ? Colors.black : Colors.white,
              textColor: isApple ? Colors.white : AppColors.textPrimary,
              borderColor: isApple ? Colors.transparent : AppColors.border,
              onPressed: () async {
                if (isLoading) return;
                try {
                  await provider.initialize();
                  if (!context.mounted) return;
                  if (provider.name == 'Google') {
                    context.read<AuthBloc>().add(AuthGoogleSignInRequested());
                  } else if (provider.name == 'Apple') {
                    context.read<AuthBloc>().add(AuthAppleSignInRequested());
                  }
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(provider.errorMessage),
                      backgroundColor: AppColors.danger,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  );
                }
              },
            ),
          );
        }),
      ],
    );
  }
}

class _SocialButton extends StatelessWidget {
  const _SocialButton({
    required this.iconAsset,
    required this.label,
    required this.onPressed,
    this.backgroundColor,
    this.textColor,
    this.borderColor,
  });

  final String iconAsset;
  final String label;
  final VoidCallback onPressed;
  final Color? backgroundColor;
  final Color? textColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        decoration: BoxDecoration(
          color: backgroundColor ?? Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: borderColor ?? AppColors.border,
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.asset(iconAsset, width: 22, height: 22),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                color: textColor ?? AppColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
