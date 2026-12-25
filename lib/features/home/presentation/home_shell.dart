import 'dart:async';
import 'package:assets_management/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:flutter_advanced_drawer/flutter_advanced_drawer.dart';
import '../../../app/routes/app_routes.dart';
import '../../../core/rbac/role_permissions.dart';
import '../../../shared/widgets/app_bottom_navigation.dart';
import '../../../shared/widgets/app_navigation_drawer.dart';
import '../../../core/services/sync/sync_manager.dart';

import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../auth/presentation/bloc/auth_event.dart';
import '../../auth/presentation/bloc/auth_state.dart';
import '../../assets/presentation/dashboard_screen.dart';
import '../../assets/presentation/scheduled_inspections_calendar_screen.dart';
import '../../chat/domain/entities/chat_entities.dart';
import '../../chat/presentation/chat_list_screen.dart';
import '../../assets/presentation/asset_registration_screen.dart';
import '../../assets/presentation/bloc/assets_bloc.dart';
import '../../assets/presentation/bloc/assets_event.dart';
import '../../settings/presentation/notifications_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;

  final AdvancedDrawerController _drawerController = AdvancedDrawerController();
  StreamSubscription? _syncSubscription;

  @override
  void initState() {
    super.initState();
    GetIt.instance<SyncManager>().startMonitoring();
    context.read<AssetsBloc>().add(FetchAssets());
    // Silently refresh user role from Firestore on startup — upgrades workspace
    // owners who were previously stored as Technician to Admin automatically.
    context.read<AuthBloc>().add(AuthRefreshRequested());
    _syncSubscription = GetIt.instance<SyncManager>().onSyncCompleted.listen((_) {
      if (mounted) {
        context.read<AssetsBloc>().add(FetchAssets());
      }
    });
  }

  @override
  void dispose() {
    _syncSubscription?.cancel();
    _drawerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;
    final role = authState is Authenticated ? authState.user.role : null;
    final canVerifyQr = RolePermissions.canVerifyQr(role);
    final pages = <Widget>[
      KeyedSubtree(
        key: const ValueKey('dashboard_page'),
        child: ValueListenableBuilder<AdvancedDrawerValue>(
          valueListenable: _drawerController,
          builder: (context, value, _) => DashboardScreen(
            onNavigateToIntangible: () =>
                Navigator.of(context).pushNamed(AppRoutes.intangibleAssets),
            onNavigateToMachinery: () =>
                Navigator.of(context).pushNamed(AppRoutes.machineryAssets),
            onNavigateToVehicles: () =>
                Navigator.of(context).pushNamed(AppRoutes.vehiclesAssets),
            onOpenDrawer: _handleMenuButtonPressed,
            isDrawerVisible: value.visible,
          ),
        ),
      ),
      KeyedSubtree(
        key: const ValueKey('chat_page'),
        child: ValueListenableBuilder<AdvancedDrawerValue>(
          valueListenable: _drawerController,
          builder: (context, value, _) => ChatListScreen(
            onTapChat: (ChatSummary chat) => Navigator.of(
              context,
            ).pushNamed(AppRoutes.chatDetail, arguments: chat),
            onOpenDrawer: _handleMenuButtonPressed,
            isDrawerVisible: value.visible,
          ),
        ),
      ),
      KeyedSubtree(
        key: const ValueKey('calendar_page'),
        child: ValueListenableBuilder<AdvancedDrawerValue>(
          valueListenable: _drawerController,
          builder: (context, value, _) => ScheduledInspectionsCalendarScreen(
            onOpenDrawer: _handleMenuButtonPressed,
            isDrawerVisible: value.visible,
          ),
        ),
      ),
      KeyedSubtree(
        key: const ValueKey('alerts_page'),
        child: ValueListenableBuilder<AdvancedDrawerValue>(
          valueListenable: _drawerController,
          builder: (context, value, _) => NotificationsScreen(
            onOpenDrawer: _handleMenuButtonPressed,
            isDrawerVisible: value.visible,
          ),
        ),
      ),
    ];

    return AdvancedDrawer(
      controller: _drawerController,
      animationCurve: Curves.easeInOut,
      animationDuration: const Duration(milliseconds: 350),
      backdropColor: AppColors.primary,
      childDecoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(50)),
      ),
      drawer: AppNavigationDrawer(
        onAssets: () => _selectTab(0),
        onAnalytics: () {
          _drawerController.hideDrawer();
          Navigator.of(context).pushNamed(AppRoutes.analytics);
        },
        onReports: () {
          _drawerController.hideDrawer();
          Navigator.of(context).pushNamed(AppRoutes.reports);
        },
        onRegisterAsset: () {
          _drawerController.hideDrawer();
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => const AssetRegistrationScreen(),
            ),
          );
        },
        onMaintenance: () {
          _drawerController.hideDrawer();
          Navigator.of(context).pushNamed(AppRoutes.maintenance);
        },
        onFiles: () {
          _drawerController.hideDrawer();
          Navigator.of(context).pushNamed(AppRoutes.files);
        },
        onSettings: () {
          _drawerController.hideDrawer();
          Navigator.of(context).pushNamed(AppRoutes.settings);
        },
        onContactSupport: () =>
            _showSnackBar(context, 'Support will contact you shortly.'),
        onAssetCategorySelected: _handleAssetCategorySelected,
      ),
      child: GestureDetector(
        onHorizontalDragStart: (_) {
          // Prevent child gestures from closing the drawer prematurely.
          FocusScope.of(context).unfocus();
        },
        child: Scaffold(
          body: IndexedStack(index: _currentIndex, children: pages),
          bottomNavigationBar: AppBottomNavigation(
            currentIndex: _currentIndex,
            onItemSelected: (index) => setState(() => _currentIndex = index),
            showFabGap: canVerifyQr,
          ),
          floatingActionButton: canVerifyQr
              ? FloatingActionButton(
                  onPressed: () {
                    Navigator.of(context).pushNamed(AppRoutes.qrScan);
                  },
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 4,
                  shape: const CircleBorder(),
                  child: const Icon(Icons.qr_code_scanner_rounded, size: 28),
                )
              : null,
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerDocked,
        ),
      ),
    );
  }

  void _handleMenuButtonPressed() {
    _drawerController.showDrawer();
  }

  void _selectTab(int index) {
    setState(() => _currentIndex = index);
    Future.microtask(_drawerController.hideDrawer);
  }

  void _handleAssetCategorySelected(String category) {
    _drawerController.hideDrawer();
    if (!mounted) return;
    if (category == 'Intangible assets') {
      Navigator.of(context).pushNamed(AppRoutes.intangibleAssets);
      return;
    } else if (category == 'Machinery') {
      Navigator.of(context).pushNamed(AppRoutes.machineryAssets);
      return;
    } else if (category == 'Vehicles') {
      Navigator.of(context).pushNamed(AppRoutes.vehiclesAssets);
      return;
    }
    Navigator.of(context).pushNamed(
      AppRoutes.categoryAssets,
      arguments: category,
    );
  }


  void _showSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

