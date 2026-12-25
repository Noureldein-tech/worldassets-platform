import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/theme/app_colors.dart';
import '../../../app/routes/app_routes.dart';
import '../../../injection_container.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../auth/presentation/bloc/auth_state.dart';
import '../../auth/domain/entities/user_entity.dart';
import '../../auth/data/models/user_model.dart';
import '../domain/entities/chat_entities.dart';
import 'bloc/chat_bloc.dart';
import 'bloc/chat_event.dart';
import 'bloc/chat_state.dart';
import '../../settings/domain/repositories/organization_repository.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/rbac/role_permissions.dart';
import '../../../core/utils/app_responsive.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({
    super.key,
    this.onTapChat,
    this.onOpenDrawer,
    this.isDrawerVisible = false,
  });

  final void Function(ChatSummary summary)? onTapChat;
  final VoidCallback? onOpenDrawer;
  final bool isDrawerVisible;

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  String _searchQuery = '';

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.05),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.chat_bubble_outline_rounded,
                color: AppColors.primary,
                size: 64,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              AppLocalizations.of(context)?.translate('no_conversations') ?? 'No active conversations',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              AppLocalizations.of(context)?.translate('start_conversation') ?? 'Start a conversation with a team member.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showTeammatesSelector(BuildContext parentContext) {
    final chatBloc = parentContext.read<ChatBloc>();
    final authState = parentContext.read<AuthBloc>().state;
    final currentUserId = authState is Authenticated ? authState.user.id : '';

    List<UserEntity> initialTeammates = [];
    if (chatBloc.state is ChatsLoadedState) {
      initialTeammates = (chatBloc.state as ChatsLoadedState).teammates.where((t) => t.id != currentUserId).toList();
    }

    showModalBottomSheet(
      context: parentContext,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _NewChatBottomSheet(
          chatBloc: chatBloc,
          currentUserId: currentUserId,
          initialTeammates: initialTeammates,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocProvider<ChatBloc>(
      create: (context) {
        final bloc = sl<ChatBloc>();
        final authState = context.read<AuthBloc>().state;
        // Only load chats when user is fully authenticated
        if (authState is Authenticated) {
          bloc.add(LoadChatsEvent());
          bloc.add(FetchTeammatesEvent(authState.user.orgId ?? 'default_org'));
        }
        return bloc;
      },
      child: BlocListener<ChatBloc, ChatState>(
        listener: (context, state) {
          if (state is ChatStartedState) {
            Navigator.of(context).pushNamed(
              AppRoutes.chatDetail,
              arguments: ChatSummary(
                id: state.chatId,
                name: state.contactName,
                lastMessagePreview: '',
                timestamp: '',
                isPinned: false,
                status: ChatStatus.online,
                avatarUrl: '',
                isTyping: false,
                unreadCount: 0,
              ),
            );
          }
        },
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: Icon(
                widget.isDrawerVisible ? Icons.close_rounded : Icons.menu_rounded,
                color: AppColors.primary,
                size: 26,
              ),
              onPressed: widget.onOpenDrawer,
            ),
            title: Text(l10n?.translate('chat') ?? 'Chat'),
            actions: [
              Builder(
                builder: (ctx) => Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: InkWell(
                    onTap: () => _showTeammatesSelector(ctx),
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.add_comment_rounded,
                        color: AppColors.primary,
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(
                height: 1.2,
                color: AppColors.primary.withValues(alpha: 0.18),
              ),
            ),
          ),
          floatingActionButton: Builder(
            builder: (ctx) {
              final r = AppResponsive.of(ctx);
              final authState = ctx.watch<AuthBloc>().state;
              final role = authState is Authenticated ? authState.user.role : null;
              final canVerifyQr = RolePermissions.canVerifyQr(role);
              final bottomOffset = r.bottomNavHeight + r.bottomPadding + (canVerifyQr ? 24.0 : 16.0);
              return Padding(
                padding: EdgeInsets.only(bottom: bottomOffset),
                child: FloatingActionButton.extended(
                  onPressed: () => _showTeammatesSelector(ctx),
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.add_comment_rounded),
                  label: Text(l10n?.translate('new_chat') ?? 'New Chat', style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              );
            },
          ),
          body: BlocBuilder<ChatBloc, ChatState>(
            builder: (context, state) {
              if (state is ChatLoading) {
                return const Center(child: CircularProgressIndicator(color: AppColors.primary));
              }

              if (state is ChatErrorState) {
                final l10n = AppLocalizations.of(context);
                final isPermission = state.message.contains('permission') ||
                    state.message.contains('PERMISSION') ||
                    state.message.contains('permission-denied');
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: isPermission
                                ? AppColors.warning.withValues(alpha: 0.1)
                                : AppColors.danger.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isPermission
                                ? Icons.lock_outline_rounded
                                : Icons.wifi_off_rounded,
                            size: 48,
                            color: isPermission
                                ? AppColors.warning
                                : AppColors.danger,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          isPermission
                              ? (l10n?.translate('access_restricted') ?? 'Access Restricted')
                              : (l10n?.translate('unable_load_chats') ?? 'Unable to Load Chats'),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isPermission
                              ? (l10n?.translate('chat_permission_error') ??
                                  'You do not have permission to view chats. Please contact your admin.')
                              : (l10n?.translate('chat_network_error') ??
                                  'Something went wrong. Please check your connection and try again.'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: () {
                            final authState = context.read<AuthBloc>().state;
                            if (authState is Authenticated) {
                              context.read<ChatBloc>().add(LoadChatsEvent());
                            }
                          },
                          icon: const Icon(Icons.refresh_rounded),
                          label: Text(l10n?.translate('try_again') ?? 'Try Again'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 12),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              List<ChatSummary> allChats = [];
              if (state is ChatsLoadedState) {
                allChats = state.chats;
              }

              // Search filtering
              final filtered = allChats.where((chat) {
                return chat.name.toLowerCase().contains(_searchQuery);
              }).toList();

              final pinned = filtered.where((chat) => chat.isPinned).toList();
              final recent = filtered.where((chat) => !chat.isPinned).toList();

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: TextField(
                      onChanged: (val) {
                        setState(() {
                          _searchQuery = val.trim().toLowerCase();
                        });
                      },
                      decoration: InputDecoration(
                        hintText: l10n?.translate('search') ?? 'Search',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: Builder(
                          builder: (btnContext) {
                            return IconButton(
                              onPressed: () => _showTeammatesSelector(btnContext),
                              icon: const Icon(Icons.edit_outlined),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? _buildEmptyState(context)
                        : Builder(
                            builder: (ctx) {
                              final r = AppResponsive.of(ctx);
                              return ListView(
                                padding: EdgeInsets.only(
                                  left: 16,
                                  right: 16,
                                  top: 8,
                                  bottom: r.bottomNavHeight + r.bottomPadding + 80.0,
                                ),
                                children: [
                                  if (pinned.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    _SectionHeader(
                                      icon: Icons.push_pin,
                                      label: l10n?.translate('pinned') ?? 'Pinned',
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(height: 12),
                                    ...pinned.map(
                                      (chat) => _ChatTile(chat: chat, onTap: () => widget.onTapChat?.call(chat)),
                                    ),
                                  ],
                                  if (recent.isNotEmpty) ...[
                                    const SizedBox(height: 24),
                                    _SectionHeader(
                                      icon: Icons.people_outline,
                                      label: l10n?.translate('recent') ?? 'Recent',
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(height: 12),
                                    ...recent.map(
                                      (chat) => _ChatTile(chat: chat, onTap: () => widget.onTapChat?.call(chat)),
                                    ),
                                  ],
                                ],
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ChatTile extends StatelessWidget {
  const _ChatTile({required this.chat, this.onTap});

  final ChatSummary chat;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.divider)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: AppColors.primaryLight,
              child: Text(
                chat.name.split(' ').map((e) => e.isNotEmpty ? e[0] : '').take(2).join().toUpperCase(),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(chat.name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      Text(chat.timestamp, style: theme.textTheme.bodySmall),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      _StatusDot(status: chat.status),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          chat.isTyping ? 'Typing' : chat.lastMessagePreview,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: chat.isTyping
                                ? AppColors.primary
                                : AppColors.textSecondary,
                            fontWeight: chat.unreadCount > 0 ? FontWeight.w900 : FontWeight.normal,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            if (chat.unreadCount > 0)
              Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${chat.unreadCount}',
                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(width: 8),
        Text(label, style: theme.textTheme.titleMedium?.copyWith(color: color, fontWeight: FontWeight.bold)),
      ],
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.status});

  final ChatStatus status;

  Color get color {
    switch (status) {
      case ChatStatus.online:
        return AppColors.success;
      case ChatStatus.away:
        return AppColors.warning;
      case ChatStatus.offline:
        return AppColors.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _NewChatBottomSheet extends StatefulWidget {
  final ChatBloc chatBloc;
  final String currentUserId;
  final List<UserEntity> initialTeammates;

  const _NewChatBottomSheet({
    required this.chatBloc,
    required this.currentUserId,
    required this.initialTeammates,
  });

  @override
  State<_NewChatBottomSheet> createState() => _NewChatBottomSheetState();
}

class _NewChatBottomSheetState extends State<_NewChatBottomSheet> {
  String _searchQuery = '';
  List<UserEntity> _globalResults = [];
  bool _isSearchingGlobal = false;
  Timer? _debounce;

  void _showInviteDialog() {
    final formKey = GlobalKey<FormState>();
    final emailController = TextEditingController();
    final orgRepository = sl<OrganizationRepository>();
    final authState = context.read<AuthBloc>().state;
    final orgId = authState is Authenticated ? authState.user.orgId ?? 'default_org' : 'default_org';

    showDialog(
      context: context,
      builder: (context) {
        final localizations = AppLocalizations.of(context);
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(
            localizations?.translate('invite_member') ?? 'Invite Member',
            style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary),
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: localizations?.translate('email') ?? 'Email',
                      filled: true,
                      fillColor: const Color(0xFFF2F4F7),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) return (localizations?.translate('validation_email') ?? 'Please enter email');
                      final cleanVal = val.replaceAll(RegExp(r'[\u200e\u200f\u200b\u200c\u200d\u00a0\u2007\u202f\s]'), '').trim();
                      if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(cleanVal)) {
                        return (localizations?.translate('validation_valid_email') ?? 'Please enter a valid email');
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(localizations?.translate('cancel') ?? 'Cancel', style: const TextStyle(color: AppColors.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () async {
                if (formKey.currentState!.validate()) {
                  final email = emailController.text.replaceAll(RegExp(r'[\u200e\u200f\u200b\u200c\u200d\u00a0\u2007\u202f\s]'), '').trim();

                  Navigator.of(context).pop();
                  
                  final inviteResult = await orgRepository.inviteUser(
                    email: email,
                    firstName: '',
                    lastName: '',
                    jobTitle: '',
                    role: 'Technician',
                    orgId: orgId,
                    workspaceIds: ['ws_$orgId'],
                  );

                  inviteResult.fold(
                    (failure) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              (localizations?.translate('failed_invite_user') ?? 'Failed to invite user: {error}')
                                  .replaceAll('{error}', failure.message),
                            ),
                            backgroundColor: AppColors.danger,
                          ),
                        );
                      }
                    },
                    (_) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(localizations?.translate('invitation_sent_success') ?? 'Invitation sent successfully!'),
                            backgroundColor: AppColors.success,
                          ),
                        );
                        // Refresh teammate list
                        widget.chatBloc.add(FetchTeammatesEvent(orgId));
                      }
                    },
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(localizations?.translate('invite') ?? 'Invite', style: const TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    setState(() {
      _searchQuery = query.trim();
    });

    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (_searchQuery.isNotEmpty) {
        _performGlobalSearch();
      } else {
        setState(() {
          _globalResults = [];
          _isSearchingGlobal = false;
        });
      }
    });
  }

  Future<void> _performGlobalSearch() async {
    final query = _searchQuery.trim();
    if (query.isEmpty) return;

    setState(() {
      _isSearchingGlobal = true;
    });

    try {
      final List<UserEntity> results = [];
      
      // 1. Search by exact email (global - no orgId restriction so users can find anyone by email)
      if (query.contains('@')) {
        final emailSnap = await FirebaseFirestore.instance
            .collection('users')
            .where('email', isEqualTo: query)
            .limit(5)
            .get()
            .timeout(const Duration(seconds: 6));
            
        for (final doc in emailSnap.docs) {
          results.add(UserModel.fromJson(doc.data()));
        }
      } else {
        // 2. Search by first name within same org
        final authState = context.read<AuthBloc>().state;
        final orgId = authState is Authenticated ? authState.user.orgId : null;

        Query<Map<String, dynamic>> nameQuery = FirebaseFirestore.instance.collection('users');
        if (orgId != null) {
          nameQuery = nameQuery.where('orgId', isEqualTo: orgId);
        }
        nameQuery = nameQuery.where('firstName', isEqualTo: query);

        final nameSnap = await nameQuery.get().timeout(const Duration(seconds: 6));
            
        for (final doc in nameSnap.docs) {
          final user = UserModel.fromJson(doc.data());
          if (results.indexWhere((u) => u.id == user.id) == -1) {
            results.add(user);
          }
        }

        // 3. Also search by last name
        Query<Map<String, dynamic>> lastNameQuery = FirebaseFirestore.instance.collection('users');
        if (orgId != null) {
          lastNameQuery = lastNameQuery.where('orgId', isEqualTo: orgId);
        }
        lastNameQuery = lastNameQuery.where('lastName', isEqualTo: query);

        final lastNameSnap = await lastNameQuery.get().timeout(const Duration(seconds: 6));
        for (final doc in lastNameSnap.docs) {
          final user = UserModel.fromJson(doc.data());
          if (results.indexWhere((u) => u.id == user.id) == -1) {
            results.add(user);
          }
        }
      }

      if (mounted) {
        setState(() {
          _globalResults = results.where((u) => u.id != widget.currentUserId).toList();
          _isSearchingGlobal = false;
        });
      }
    } catch (e) {
      debugPrint('Global search error: $e');
      if (mounted) {
        setState(() {
          _isSearchingGlobal = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredLocal = widget.initialTeammates.where((teammate) {
      final fullName = '${teammate.firstName ?? ''} ${teammate.lastName ?? ''}'.toLowerCase();
      final email = teammate.email.toLowerCase();
      final query = _searchQuery.toLowerCase();
      return fullName.contains(query) || email.contains(query);
    }).toList();

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Builder(
            builder: (ctx) {
              final authState = ctx.watch<AuthBloc>().state;
              final canInvite = authState is Authenticated && RolePermissions.canManageUsers(authState.user.role);
              final localizations = AppLocalizations.of(context);
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    localizations?.translate('new_chat') ?? 'New Chat',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (canInvite)
                    TextButton.icon(
                      onPressed: _showInviteDialog,
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 18, color: AppColors.primary),
                      label: Text(
                        localizations?.translate('invite') ?? 'Invite',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          TextField(
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: AppLocalizations.of(context)?.translate('search_name_email') ?? 'Search by name or email...',
              prefixIcon: const Icon(Icons.search),
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: ListView(
              children: [
                if (filteredLocal.isNotEmpty) ...[
                  Text(
                    AppLocalizations.of(context)?.translate('teammates') ?? 'Teammates',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...filteredLocal.map((member) => _buildUserTile(member)),
                ],
                if (_searchQuery.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppLocalizations.of(context)?.translate('global_directory') ?? 'Global Directory',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (_isSearchingGlobal)
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (!_isSearchingGlobal && _globalResults.isEmpty && filteredLocal.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          AppLocalizations.of(context)?.translate('no_users_found') ?? 'No users found.',
                          style: const TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    )
                  else
                    ..._globalResults.map((member) => _buildUserTile(member)),
                ] else if (filteredLocal.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
                    child: Center(
                      child: Text(
                        AppLocalizations.of(context)?.translate('no_teammates_org') ?? 'No teammates in this organization.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserTile(UserEntity member) {
    final fullName = '${member.firstName ?? ''} ${member.lastName ?? ''}'.trim();
    final displayName = fullName.isNotEmpty ? fullName : member.email;
    final initials = displayName.split(' ')
        .map((e) => e.isNotEmpty ? e[0] : '')
        .take(2)
        .join()
        .toUpperCase();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          radius: 22,
          backgroundColor: AppColors.primary.withValues(alpha: 0.12),
          child: Text(
            initials,
            style: const TextStyle(
              color: AppColors.primary,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
        ),
        title: Text(
          displayName,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        subtitle: Text(
          member.email,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        trailing: TextButton(
          onPressed: () async {
            Navigator.pop(context);
            widget.chatBloc.add(StartChatWithTeammateEvent(member));
          },
          style: TextButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: const Text(
            'Chat',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
        ),
      ),
    );
  }
}
