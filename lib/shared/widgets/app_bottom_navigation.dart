import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/app_responsive.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/bloc/auth_state.dart';

class AppBottomNavigation extends StatelessWidget {
  const AppBottomNavigation({
    super.key,
    required this.currentIndex,
    this.onItemSelected,
    this.showFabGap = true,
  });

  final int currentIndex;
  final ValueChanged<int>? onItemSelected;
  final bool showFabGap;

  @override
  Widget build(BuildContext context) {
    final r = AppResponsive.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: r.bottomNavHeight,
          child: Row(
            children: [
              Expanded(
                child: _NavItem(
                  index: 0,
                  currentIndex: currentIndex,
                  icon: Icons.grid_view_rounded,
                  label: l10n?.translate('nav_dashboard') ?? 'Dashboard',
                  onTap: onItemSelected,
                  iconSize: r.appBarIconSize,
                ),
              ),
              Expanded(
                child: _NavItem(
                  index: 1,
                  currentIndex: currentIndex,
                  icon: Icons.chat_bubble_outline_rounded,
                  activeIcon: Icons.chat_bubble_rounded,
                  label: l10n?.translate('nav_chat') ?? 'Chat',
                  onTap: onItemSelected,
                  iconSize: r.appBarIconSize,
                ),
              ),
              // Centre gap for FAB
              if (showFabGap) SizedBox(width: r.isTablet ? 88 : 72),
              Expanded(
                child: _NavItem(
                  index: 2,
                  currentIndex: currentIndex,
                  icon: Icons.calendar_today_outlined,
                  activeIcon: Icons.calendar_month_rounded,
                  label: l10n?.translate('nav_calendar') ?? 'Calendar',
                  onTap: onItemSelected,
                  iconSize: r.appBarIconSize,
                ),
              ),
              Expanded(
                child: _AlertsNavItem(
                  currentIndex: currentIndex,
                  onTap: onItemSelected,
                  iconSize: r.appBarIconSize,
                  label: l10n?.translate('nav_alerts') ?? 'Alerts',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.index,
    required this.currentIndex,
    required this.icon,
    required this.label,
    this.activeIcon,
    this.onTap,
    this.iconSize = 24,
  });

  final int index;
  final int currentIndex;
  final IconData icon;
  final IconData? activeIcon;
  final String label;
  final ValueChanged<int>? onTap;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final isSelected = currentIndex == index;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap?.call(index),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.primary.withValues(alpha: 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isSelected ? (activeIcon ?? icon) : icon,
              color: isSelected ? AppColors.primary : const Color(0xFF9AA5B4),
              size: iconSize,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
              color: isSelected ? AppColors.primary : const Color(0xFF9AA5B4),
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _AlertsNavItem extends StatelessWidget {
  const _AlertsNavItem({
    required this.currentIndex,
    this.onTap,
    this.iconSize = 24,
    this.label = 'Alerts',
  });

  final int currentIndex;
  final ValueChanged<int>? onTap;
  final double iconSize;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isSelected = currentIndex == 3;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap?.call(3),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ValueListenableBuilder(
            valueListenable: Hive.box('notifications_box').listenable(),
            builder: (context, Box box, _) {
              final authState = context.read<AuthBloc>().state;
              bool hasUnread = false;
              if (authState is Authenticated) {
                final orgId = authState.user.orgId ?? 'default_org';
                final settingsBox = Hive.box('settings_box');
                final workspaceId = settingsBox.get(
                        'current_user_workspaceId_${authState.user.id}')
                    as String? ??
                    'default_workspace';
                for (final key in box.keys) {
                  final map = box.get(key) as Map?;
                  if (map != null) {
                    final notifOrgId = map['organizationId'] as String? ?? '';
                    final notifWsId = map['workspaceId'] as String? ?? '';
                    final isRead = map['isRead'] as bool? ?? false;
                    if (notifOrgId == orgId &&
                        notifWsId == workspaceId &&
                        !isRead) {
                      hasUnread = true;
                      break;
                    }
                  }
                }
              }
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primary.withValues(alpha: 0.12)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      isSelected
                          ? Icons.notifications_rounded
                          : Icons.notifications_none_rounded,
                      color: isSelected
                          ? AppColors.primary
                          : const Color(0xFF9AA5B4),
                      size: iconSize,
                    ),
                    if (hasUnread)
                      Positioned(
                        top: -2,
                        right: -2,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.danger,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
              color: isSelected ? AppColors.primary : const Color(0xFF9AA5B4),
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
