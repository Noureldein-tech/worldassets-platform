import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive/hive.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:assets_management/core/theme/app_colors.dart';
import 'package:assets_management/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:assets_management/features/auth/presentation/bloc/auth_state.dart';
import '../../../../core/localization/app_localizations.dart';
import '../domain/entities/notification_entity.dart';
import '../domain/repositories/notification_repository.dart';
import 'package:assets_management/injection_container.dart';
import '../../../../core/utils/app_responsive.dart';

class NotificationsScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  final bool isDrawerVisible;

  const NotificationsScreen({
    super.key,
    this.onOpenDrawer,
    this.isDrawerVisible = false,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final NotificationRepository _notificationRepository = sl<NotificationRepository>();
  List<NotificationEntity> _notifications = [];
  bool _isLoading = true;
  String _orgId = '';
  String _workspaceId = '';

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      _orgId = authState.user.orgId ?? 'default_org';
      // Load workspaceId from settings box
      final box = Hive.box('settings_box');
      _workspaceId = box.get('current_user_workspaceId_${authState.user.id}') as String? ?? 'default_workspace';

      final result = await _notificationRepository.getNotifications(_orgId, _workspaceId);
      result.fold(
        (failure) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(failure.message), backgroundColor: AppColors.danger),
            );
            setState(() => _isLoading = false);
          }
        },
        (notifications) {
          if (mounted) {
            setState(() {
              _notifications = notifications;
              _isLoading = false;
            });
          }
        },
      );
    } else {
      setState(() => _isLoading = false);
    }
  }

  Color _getCategoryColor(String type) {
    switch (type.toLowerCase()) {
      case 'maintenance':
        return Colors.orange;
      case 'warranty':
        return Colors.blue;
      case 'impairment':
        return Colors.red;
      case 'verification':
        return Colors.purple;
      case 'sync':
        return Colors.green;
      default:
        return AppColors.primary;
    }
  }

  IconData _getCategoryIcon(String type) {
    switch (type.toLowerCase()) {
      case 'maintenance':
        return Icons.build_circle_outlined;
      case 'warranty':
        return Icons.verified_user_outlined;
      case 'impairment':
        return Icons.trending_down_rounded;
      case 'verification':
        return Icons.qr_code_scanner_rounded;
      case 'sync':
        return Icons.sync_rounded;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  Future<void> _markAsRead(String id) async {
    final result = await _notificationRepository.markAsRead(id);
    result.fold(
      (failure) {},
      (_) {
        setState(() {
          final index = _notifications.indexWhere((n) => n.id == id);
          if (index != -1) {
            final n = _notifications[index];
            _notifications[index] = NotificationEntity(
              id: n.id,
              title: n.title,
              message: n.message,
              type: n.type,
              timestamp: n.timestamp,
              isRead: true,
              organizationId: n.organizationId,
              workspaceId: n.workspaceId,
            );
          }
        });
      },
    );
  }

  Future<void> _deleteNotification(String id) async {
    final result = await _notificationRepository.deleteNotification(id);
    result.fold(
      (failure) {},
      (_) {
        setState(() {
          _notifications.removeWhere((n) => n.id == id);
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final r = AppResponsive.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: widget.onOpenDrawer != null
            ? IconButton(
                icon: Icon(
                  widget.isDrawerVisible ? Icons.arrow_back_ios_new_rounded : Icons.menu,
                  color: AppColors.textPrimary,
                ),
                onPressed: widget.onOpenDrawer,
              )
            : IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textPrimary),
                onPressed: () => Navigator.of(context).pop(),
              ),
        title: Text(
          l10n?.translate('notifications') ?? 'Notifications',
          style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 20),
        ),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: _loadNotifications,
        color: AppColors.primary,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : _notifications.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.only(
                      left: 16,
                      right: 16,
                      top: 12,
                      bottom: r.bottomNavHeight + r.bottomPadding + 80.0,
                    ),
                    children: [
                      SizedBox(height: MediaQuery.of(context).size.height * 0.25),
                      Center(
                        child: Column(
                          children: [
                            const Icon(Icons.notifications_off_outlined, size: 64, color: AppColors.textSecondary),
                            const SizedBox(height: 16),
                            Text(
                              l10n?.translate('all_caught_up') ?? 'All caught up!',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              l10n?.translate('no_pending_notifications') ?? 'No pending notifications for this workspace.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.only(
                      left: 16,
                      right: 16,
                      top: 12,
                      bottom: r.bottomNavHeight + r.bottomPadding + 80.0,
                    ),
                    itemCount: _notifications.length,
                    itemBuilder: (context, index) {
                      final item = _notifications[index];
                      final catColor = _getCategoryColor(item.type);
                      final catIcon = _getCategoryIcon(item.type);

                      return Dismissible(
                        key: Key(item.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 24),
                          decoration: BoxDecoration(
                            color: AppColors.danger,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                        ),
                        onDismissed: (_) => _deleteNotification(item.id),
                        child: GestureDetector(
                          onTap: () {
                            if (!item.isRead) {
                              _markAsRead(item.id);
                            }
                          },
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: item.isRead ? Colors.white : const Color(0xFFF8F9FA),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: item.isRead ? const Color(0xFFF2F4F7) : catColor.withValues(alpha: 0.3),
                                width: item.isRead ? 1 : 1.5,
                              ),
                              boxShadow: item.isRead
                                  ? []
                                  : [
                                      BoxShadow(
                                        color: catColor.withValues(alpha: 0.05),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: catColor.withValues(alpha: 0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(catIcon, color: catColor, size: 22),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                item.title,
                                                style: TextStyle(
                                                  fontWeight: item.isRead ? FontWeight.bold : FontWeight.w900,
                                                  fontSize: 15,
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                            ),
                                            if (!item.isRead)
                                              Container(
                                                width: 8,
                                                height: 8,
                                                decoration: BoxDecoration(color: catColor, shape: BoxShape.circle),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          item.message,
                                          style: TextStyle(
                                            color: item.isRead ? AppColors.textSecondary : AppColors.textPrimary,
                                            fontSize: 13.5,
                                            height: 1.3,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          _formatTime(item.timestamp),
                                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }

  String _formatTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
    return 'Just now';
  }
}
