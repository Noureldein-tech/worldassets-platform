import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/theme/app_colors.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/rbac/role_permissions.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/bloc/auth_event.dart';
import '../../features/auth/presentation/bloc/auth_state.dart';

class AppNavigationDrawer extends StatefulWidget {
  const AppNavigationDrawer({
    super.key,
    this.onAssets,
    this.onAnalytics,
    this.onReports,
    this.onScanQr,
    this.onRegisterAsset,
    this.onMaintenance,
    this.onFiles,
    this.onSettings,
    this.onContactSupport,
    this.onAssetCategorySelected,
  });

  final VoidCallback? onAssets;
  final VoidCallback? onAnalytics;
  final VoidCallback? onReports;
  final VoidCallback? onScanQr;
  final VoidCallback? onRegisterAsset;
  final VoidCallback? onMaintenance;
  final VoidCallback? onFiles;
  final VoidCallback? onSettings;
  final VoidCallback? onContactSupport;
  final ValueChanged<String>? onAssetCategorySelected;

  @override
  State<AppNavigationDrawer> createState() => _AppNavigationDrawerState();
}

class _AppNavigationDrawerState extends State<AppNavigationDrawer> {
  static const _assetCategories = [
    'Intangible assets',
    'Machinery',
    'Vehicles',
    'Computer Hardware',
    'Computer Software',
    'Furniture',
    'Fixed assets',
    'Contracts',
  ];

  bool _assetsExpanded = false;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final authState = context.watch<AuthBloc>().state;
    String userRole = '';
    if (authState is Authenticated) {
      userRole = authState.user.role?.toLowerCase() ?? '';
    }

    final bool showAnalytics = RolePermissions.canViewAnalytics(userRole);
    final bool showReports = RolePermissions.canViewReports(userRole);
    final bool showRegisterAsset = RolePermissions.canRegisterAssets(userRole);
    final bool showMaintenance = RolePermissions.canManageMaintenance(userRole);

    return SafeArea(
      child: Container(
        width: 280,
        decoration: const BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.only(
            topRight: Radius.circular(32),
            bottomRight: Radius.circular(32),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ProfileHeader(onTap: widget.onSettings),
            const SizedBox(height: 24),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                children: [
                  _SectionLabel(localizations.translate('workspace')),
                  const SizedBox(height: 12),
                  _AssetsSection(
                    expanded: _assetsExpanded,
                    highlighted: _assetsExpanded,
                    onToggle: () {
                      setState(() => _assetsExpanded = !_assetsExpanded);
                    },
                    categories: _assetCategories,
                    onCategorySelected:
                        widget.onAssetCategorySelected ?? (_) {},
                  ),
                  const SizedBox(height: 18),
                  if (showAnalytics) ...[
                    _DrawerItem(
                      icon: Icons.insert_chart_outlined_rounded,
                      label: localizations.translate('analytics'),
                      onTap: widget.onAnalytics,
                    ),
                    const SizedBox(height: 18),
                  ],
                  if (showReports) ...[
                    _DrawerItem(
                      icon: Icons.description_outlined,
                      label: localizations.translate('reports'),
                      onTap: widget.onReports,
                    ),
                    const SizedBox(height: 18),
                  ],
                  if (showRegisterAsset) ...[
                    _DrawerItem(
                      icon: Icons.add_circle_outline_rounded,
                      label: localizations.translate('register_asset'),
                      onTap: widget.onRegisterAsset,
                    ),
                    const SizedBox(height: 18),
                  ],
                  if (showMaintenance) ...[
                    _DrawerItem(
                      icon: Icons.build_rounded,
                      label: localizations.translate('maintenance'),
                      onTap: widget.onMaintenance,
                    ),
                    const SizedBox(height: 18),
                  ],
                  _SectionLabel(localizations.translate('general_label')),
                  const SizedBox(height: 18),
                  _DrawerItem(
                    icon: Icons.folder_open_rounded,
                    label: localizations.translate('files'),
                    onTap: widget.onFiles,
                  ),
                  const SizedBox(height: 18),
                  _DrawerItem(
                    icon: Icons.settings_rounded,
                    label: localizations.translate('settings'),
                    onTap: widget.onSettings,
                  ),
                  const SizedBox(height: 18),
                  _DrawerItem(
                    icon: Icons.logout_rounded,
                    label: localizations.translate('logout'),
                    iconColor: const Color(0xFFFF8A8A),
                    textColor: const Color(0xFFFF8A8A),
                    onTap: () {
                      context.read<AuthBloc>().add(AuthLogoutRequested());
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: widget.onContactSupport,
                  icon: const Icon(
                    Icons.headset_mic_rounded,
                    color: AppColors.primary,
                  ),
                  label: Text(
                    localizations.translate('contact_support'),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    backgroundColor: Colors.white.withValues(alpha: 0.9),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AssetsSection extends StatelessWidget {
  const _AssetsSection({
    required this.expanded,
    required this.onToggle,
    required this.categories,
    required this.onCategorySelected,
    this.highlighted = false,
  });

  final bool expanded;
  final VoidCallback onToggle;
  final List<String> categories;
  final ValueChanged<String> onCategorySelected;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localizations = AppLocalizations.of(context);
    final backgroundGradient = highlighted
        ? LinearGradient(
            colors: [
              Colors.white.withValues(alpha: 0.18),
              Colors.white.withValues(alpha: 0.08),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          )
        : null;
    final Color accentColor = highlighted ? AppColors.secondary : Colors.white;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: onToggle,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: backgroundGradient,
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    color: Colors.white.withValues(alpha: 0.24),
                  ),
                  child: Icon(Icons.search, color: accentColor),
                ),
                const SizedBox(width: 12),
                Expanded(  
                  child: Text(
                    localizations?.translate('assets_nav') ?? 'Assets',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: accentColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                AnimatedRotation(
                  turns: expanded ? 0 : 0.25,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(Icons.expand_more, color: accentColor),
                ),
              ],
            ),
          ),
        ),
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 220),
          sizeCurve: Curves.easeInOut,
          firstChild: const SizedBox.shrink(),
          secondChild: Padding(
            padding: const EdgeInsets.only(top: 18, left: 10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 2,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final category in categories) ...[
                          _SubItem(
                            label: category,
                            onTap: () => onCategorySelected(category),
                          ),
                          if (category != categories.last)
                            const SizedBox(height: 12),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          crossFadeState: expanded
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
        ),
      ],
    );
  }
}

class _SubItem extends StatelessWidget {
  const _SubItem({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final translationKey = 'category_${label.replaceAll(' ', '_')}';
    final translatedLabel = AppLocalizations.of(context)?.translate(translationKey) ?? label;
    return GestureDetector(
      onTap: onTap,
      child: Text(
        translatedLabel,
        style: theme.textTheme.titleSmall?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 36, 24, 0),
      child: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, state) {
          String displayName = 'User';
          String displayJob = 'Staff';
          String? photoUrl;

          if (state is Authenticated) {
            final user = state.user;
            if (user.firstName != null && user.firstName!.isNotEmpty) {
              displayName = '${user.firstName} ${user.lastName ?? ''}'.trim();
            } else {
              displayName = user.email.split('@').first;
            }
            final rawJob = user.jobTitle ?? user.role ?? 'Staff';
            final jobKey = 'job_$rawJob';
            final translatedJob = AppLocalizations.of(context)?.translate(jobKey);
            displayJob = (translatedJob != null && translatedJob != jobKey) ? translatedJob : rawJob;
            photoUrl = user.photoUrl;
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white.withValues(alpha: 0.18),
                  backgroundImage: (photoUrl != null && photoUrl.isNotEmpty)
                      ? NetworkImage(photoUrl)
                      : null,
                  child: (photoUrl == null || photoUrl.isEmpty)
                      ? const Icon(
                          Icons.person_rounded,
                          size: 32,
                          color: Colors.white,
                        )
                      : null,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        displayName,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        displayJob,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.72),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: Colors.white.withValues(alpha: 0.74),
        letterSpacing: 0.2,
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.label,
    required this.icon,
    this.onTap,
    this.iconColor = Colors.white,
    this.textColor = Colors.white,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final Color iconColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        splashColor: Colors.white.withValues(alpha: 0.08),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18)),
          child: Row(
            children: [
              Icon(icon, color: iconColor, size: 22),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: textColor,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

            ],
          ),
        ),
      ),
    );
  }
}
