import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive/hive.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/services/security/biometric_service.dart';
import '../../../injection_container.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../auth/presentation/bloc/auth_state.dart';

class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  bool _biometricEnabled = false;
  bool _biometricHardwareSupported = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadSecuritySettings();
  }

  void _loadSecuritySettings() {
    final box = Hive.box('settings_box');
    _biometricEnabled = box.get('biometric_lock', defaultValue: false) as bool;
    _checkBiometricSupport();
  }

  Future<void> _checkBiometricSupport() async {
    final bioService = sl<BiometricService>();
    final supported = await bioService.isBiometricsAvailable();
    if (mounted) {
      setState(() {
        _biometricHardwareSupported = supported;
        if (!supported && _biometricEnabled) {
          _biometricEnabled = false;
          Hive.box('settings_box').put('biometric_lock', false);
        }
      });
    }
  }

  Future<void> _toggleBiometrics(bool value) async {
    final localizations = AppLocalizations.of(context)!;
    if (value) {
      final bioService = sl<BiometricService>();
      final success = await bioService.authenticate(
        localizedReason: localizations.translate('enable_biometric_lock'),
      );
      if (success) {
        setState(() => _biometricEnabled = true);
        Hive.box('settings_box').put('biometric_lock', true);
      } else {
        setState(() => _biometricEnabled = false);
        Hive.box('settings_box').put('biometric_lock', false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(localizations.translate('biometric_failed_disabled')),
              backgroundColor: AppColors.danger,
            ),
          );
        }
      }
    } else {
      setState(() => _biometricEnabled = false);
      Hive.box('settings_box').put('biometric_lock', false);
    }
  }

  Future<void> _sendPasswordReset() async {
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      final email = authState.user.email;
      final localizations = AppLocalizations.of(context)!;
      setState(() => _isLoading = true);
      try {
        await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(localizations.translate('password_reset_sent')),
              backgroundColor: AppColors.success,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${localizations.translate('error_unknown')} (${e.toString()})'),
              backgroundColor: AppColors.danger,
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          localizations.translate('security_settings'),
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFF2F4F7)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.02),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Material(
                      color: Colors.transparent,
                      child: SwitchListTile(
                        activeThumbColor: AppColors.primary,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          localizations.translate('biometric_lock'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                            fontSize: 16,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            _biometricHardwareSupported
                                ? localizations.translate('enable_biometric_lock')
                                : localizations.translate('biometric_not_supported'),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        value: _biometricEnabled,
                        onChanged: _biometricHardwareSupported ? _toggleBiometrics : null,
                      ),
                    ),
                    const Divider(height: 32, color: AppColors.divider),
                    ElevatedButton.icon(
                      onPressed: _isLoading ? null : _sendPasswordReset,
                      icon: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                              ),
                            )
                          : const Icon(Icons.lock_reset_rounded, color: AppColors.primary),
                      label: Text(
                        localizations.translate('change_password'),
                        style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryLight,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
