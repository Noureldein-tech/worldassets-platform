import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/rbac/role_permissions.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../auth/presentation/bloc/auth_state.dart';
import 'qr_scan_screen.dart';
import 'asset_registration_screen.dart';

class AssetOperationsScreen extends StatelessWidget {
  const AssetOperationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authState = context.watch<AuthBloc>().state;
    final role = authState is Authenticated ? authState.user.role : null;
    final canVerifyQr = RolePermissions.canVerifyQr(role);
    final canRegisterAsset = RolePermissions.canRegisterAssets(role);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.primary,
          ),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text(
          'Asset Operations',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPadding = constraints.maxWidth < 360 ? 16.0 : 24.0;
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: 16,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 12),
                    Text(
                      'Select Operation',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Perform physical inventory verification or register new company equipment and software assets in the system.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 32),

                    _OperationCard(
                      title: 'Scan Asset',
                      subtitle: 'Physical Verification & Audits',
                      description:
                          'Scan barcodes or QR codes to verify asset existence, check assets in/out, clear ghost flags, and automatically create audit logs.',
                      icon: Icons.qr_code_scanner_rounded,
                      iconColor: const Color(0xFF2196F3),
                      enabled: canVerifyQr,
                      disabledReason:
                          'Your role can view assets but cannot perform QR verification.',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => const QrScanScreen(),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 20),

                    _OperationCard(
                      title: 'Register Asset',
                      subtitle: 'New Asset Onboarding',
                      description:
                          'Register brand new assets. Snaps/uploads photo proof, records exact GPS location (with offline fallback), links invoices, and assigns stakeholders.',
                      icon: Icons.app_registration_rounded,
                      iconColor: const Color(0xFFFF9800),
                      enabled: canRegisterAsset,
                      disabledReason:
                          'Only Owner, Admin, and Asset Manager roles can register new assets.',
                      onTap: () {
                        if (!canRegisterAsset) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Access denied: your role cannot register new assets.',
                              ),
                              backgroundColor: AppColors.danger,
                            ),
                          );
                          return;
                        }
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) =>
                                const AssetRegistrationScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _OperationCard extends StatelessWidget {
  const _OperationCard({
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.iconColor,
    required this.onTap,
    this.enabled = true,
    this.disabledReason,
  });

  final String title;
  final String subtitle;
  final String description;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;
  final bool enabled;
  final String? disabledReason;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled
            ? onTap
            : () {
                final reason = disabledReason;
                if (reason == null) return;
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(content: Text(reason)));
              },
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 360 ? 18 : 24),
          decoration: BoxDecoration(
            color: enabled ? Colors.white : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Icon container
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: enabled ? 0.1 : 0.04),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  icon,
                  color: enabled ? iconColor : AppColors.textSecondary,
                  size: 32,
                ),
              ),
              const SizedBox(width: 20),
              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: enabled ? iconColor : AppColors.textSecondary,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      description,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Padding(
                padding: EdgeInsets.only(top: 28),
                child: Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: AppColors.textSecondary,
                  size: 16,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
