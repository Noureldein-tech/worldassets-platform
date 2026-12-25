import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive/hive.dart';

import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../auth/presentation/bloc/auth_event.dart';
import '../../auth/presentation/bloc/auth_state.dart';
import '../../../app/routes/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/services/security/biometric_service.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../injection_container.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  bool _delayComplete = false;
  bool _navigated = false;
  bool _biometricFailed = false;

  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeInOut);
    _scaleAnim = Tween<double>(begin: 0.9, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );

    _animController.forward();

    Future.delayed(const Duration(milliseconds: 3500), () {
      if (!mounted) return;
      setState(() => _delayComplete = true);
      _tryNavigate(context.read<AuthBloc>().state);
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _tryNavigate(AuthState state) async {
    if (_navigated || !_delayComplete) return;
    if (state is Authenticated) {
      final box = Hive.box('settings_box');
      final biometricEnabled = box.get('biometric_lock', defaultValue: false) as bool;
      
      final user = state.user;
      String targetRoute = AppRoutes.dashboard;
      if (!user.profileComplete) {
        targetRoute = AppRoutes.accountDetails;
      } else if (!user.passwordConfigured && !user.passwordPromptCompleted) {
        targetRoute = AppRoutes.secureAccount;
      }

      if (biometricEnabled && !_biometricFailed) {
        final success = await _authenticateBiometrics();
        if (success) {
          _navigated = true;
          if (mounted) {
            Navigator.of(context).pushReplacementNamed(targetRoute);
          }
        } else {
          if (mounted) {
            setState(() {
              _biometricFailed = true;
            });
          }
        }
      } else if (!biometricEnabled) {
        _navigated = true;
        if (mounted) {
          Navigator.of(context).pushReplacementNamed(targetRoute);
        }
      }
    } else if (state is Unauthenticated || state is AuthError) {
      _navigated = true;
      final box = Hive.box('settings_box');
      final onboardingCompleted = box.get('onboarding_completed', defaultValue: false) as bool;
      if (mounted) {
        if (onboardingCompleted) {
          Navigator.of(context).pushReplacementNamed(AppRoutes.login);
        } else {
          Navigator.of(context).pushReplacementNamed(AppRoutes.onboarding);
        }
      }
    }
  }

  Future<bool> _authenticateBiometrics() async {
    final bioService = sl<BiometricService>();
    final localizations = AppLocalizations.of(context);
    final success = await bioService.authenticate(
      localizedReason: localizations?.translate('biometric_reason') ?? 'Authenticate to access WorldAssets',
    );
    return success;
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) => _tryNavigate(state),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FadeTransition(
                  opacity: _fadeAnim,
                  child: ScaleTransition(
                    scale: _scaleAnim,
                    child: Image.asset(
                      'assets/logo.png',
                      width: 220,
                      height: 220,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                if (_biometricFailed) ...[
                  const SizedBox(height: 32),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 24),
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.15),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.lock_outline_rounded, size: 48, color: AppColors.primary),
                        const SizedBox(height: 12),
                        Text(
                          AppLocalizations.of(context)?.translate('app_locked') ?? 'Application Locked',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          AppLocalizations.of(context)?.translate('verify_identity_unlock') ?? 'Verify your identity to unlock.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: () async {
                            final authBloc = context.read<AuthBloc>();
                            final success = await _authenticateBiometrics();
                            if (success) {
                              setState(() => _biometricFailed = false);
                              _tryNavigate(authBloc.state);
                            }
                          },
                          icon: const Icon(Icons.fingerprint_rounded, color: Colors.white),
                          label: Text(
                            AppLocalizations.of(context)?.translate('unlock_button') ?? 'Unlock',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () {
                            context.read<AuthBloc>().add(AuthLogoutRequested());
                            setState(() {
                              _biometricFailed = false;
                              _navigated = false;
                            });
                          },
                          child: Text(
                            AppLocalizations.of(context)?.translate('logout_switch_account') ?? 'Log Out / Switch Account',
                            style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
