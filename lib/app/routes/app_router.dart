import 'package:flutter/material.dart';

import '../../features/assets/presentation/asset_detail_screen.dart';
import '../../features/assets/presentation/intangible_assets_screen.dart';
import '../../features/assets/presentation/machinery_assets_screen.dart';
import '../../features/assets/presentation/vehicles_assets_screen.dart';
import '../../features/assets/presentation/category_assets_screen.dart';
import '../../features/assets/presentation/qr_scan_screen.dart';
import '../../features/assets/presentation/files_folders_screen.dart';
import '../../features/assets/presentation/maintenance_list_screen.dart';
import '../../features/assets/domain/entities/asset_entity.dart';
import '../../features/auth/presentation/account_details_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/set_password_screen.dart';
import '../../features/auth/presentation/sign_up_screen.dart';
import '../../features/auth/presentation/verify_email_screen.dart';
import '../../features/auth/presentation/secure_account_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/rbac/role_permissions.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/bloc/auth_state.dart';
import '../../features/chat/domain/entities/chat_entities.dart';
import '../../features/chat/presentation/chat_detail_screen.dart';
import '../../features/chat/presentation/chat_list_screen.dart';
import '../../features/home/presentation/home_shell.dart';
import '../../features/location/presentation/location_setup_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/splash/presentation/splash_screen.dart';
import '../../features/assets/presentation/analytics_screen.dart';
import '../../features/assets/presentation/reports_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../injection_container.dart';
import 'app_routes.dart';

class AppRouter {
  const AppRouter._();

  static String? _currentRole(BuildContext context) {
    final authState = context.read<AuthBloc>().state;
    return authState is Authenticated ? authState.user.role : null;
  }

  static Widget _accessDeniedWidget(String message) {
    return Scaffold(
      appBar: AppBar(title: const Text('Access Restricted')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            message,
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case AppRoutes.splash:
        return MaterialPageRoute(
          builder: (context) => const SplashScreen(),
        );
      case AppRoutes.onboarding:
        return MaterialPageRoute(
          builder: (context) => OnboardingScreen(
            onFinished: () =>
                Navigator.of(context).pushReplacementNamed(AppRoutes.login),
          ),
        );
      case AppRoutes.login:
        return MaterialPageRoute(
          builder: (context) => LoginScreen(
            onSignIn: () {
              final authState = context.read<AuthBloc>().state;
              if (authState is Authenticated) {
                final user = authState.user;
                if (!user.profileComplete) {
                  Navigator.of(context).pushReplacementNamed(AppRoutes.accountDetails);
                  return;
                }
                if (!user.passwordConfigured && !user.passwordPromptCompleted) {
                  Navigator.of(context).pushReplacementNamed(AppRoutes.secureAccount);
                  return;
                }
              }
              Navigator.of(context).pushReplacementNamed(AppRoutes.dashboard);
            },
            onForgotPassword: () =>
                Navigator.of(context).pushNamed(AppRoutes.setPassword),
            onSignUp: () => Navigator.of(context).pushNamed(AppRoutes.signup),
          ),
        );
      case AppRoutes.signup:
        return MaterialPageRoute(
          builder: (context) => SignUpScreen(
            onContinueWithEmail: (email) => Navigator.of(context).pushNamed(
              AppRoutes.verifyEmail,
              arguments: email,
            ),
            onSignIn: () => Navigator.of(context).pop(),
            onSignUp: () {
              final authState = context.read<AuthBloc>().state;
              if (authState is Authenticated) {
                final user = authState.user;
                if (!user.profileComplete) {
                  Navigator.of(context).pushReplacementNamed(AppRoutes.accountDetails);
                  return;
                }
                if (!user.passwordConfigured && !user.passwordPromptCompleted) {
                  Navigator.of(context).pushReplacementNamed(AppRoutes.secureAccount);
                  return;
                }
              }
              Navigator.of(context).pushReplacementNamed(AppRoutes.dashboard);
            },
          ),
        );
      case AppRoutes.verifyEmail:
        final email = settings.arguments as String? ?? '';
        return MaterialPageRoute(
          builder: (context) => VerifyEmailScreen(
            email: email,
            onVerify: () => Navigator.of(context).pushNamed(
              AppRoutes.setPassword,
              arguments: email,
            ),
            onResend: () {},
          ),
        );
      case AppRoutes.setPassword:
        final email = settings.arguments as String? ?? '';
        return MaterialPageRoute(
          builder: (context) => SetPasswordScreen(
            email: email,
            onNext: () {
              final authState = context.read<AuthBloc>().state;
              if (authState is Authenticated) {
                final user = authState.user;
                if (!user.profileComplete) {
                  Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.accountDetails, (route) => false);
                  return;
                }
              }
              Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.dashboard, (route) => false);
            },
          ),
        );
      case AppRoutes.accountDetails:
        return MaterialPageRoute(
          builder: (context) => AccountDetailsScreen(
            onFinish: () {
              final authState = context.read<AuthBloc>().state;
              if (authState is Authenticated) {
                final user = authState.user;
                if (!user.passwordConfigured && !user.passwordPromptCompleted) {
                  Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.secureAccount, (route) => false);
                  return;
                }
              }
              Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.dashboard, (route) => false);
            },
          ),
        );
      case AppRoutes.secureAccount:
        return MaterialPageRoute(
          builder: (context) => const SecureAccountScreen(),
        );
      case AppRoutes.dashboard:
        return MaterialPageRoute(builder: (_) => const HomeShell());
      case AppRoutes.intangibleAssets:
        return MaterialPageRoute(
          builder: (context) => const IntangibleAssetsScreen(),
        );
      case AppRoutes.machineryAssets:
        return MaterialPageRoute(
          builder: (context) => const MachineryAssetsScreen(),
        );
      case AppRoutes.vehiclesAssets:
        return MaterialPageRoute(
          builder: (context) => const VehiclesAssetsScreen(),
        );
      case AppRoutes.assetDetail:
        final asset = settings.arguments as AssetEntity;
        return MaterialPageRoute(
          builder: (context) => AssetDetailScreen(asset: asset),
        );
      case AppRoutes.qrScan:
        return MaterialPageRoute(
          builder: (context) {
            if (!RolePermissions.canVerifyQr(_currentRole(context))) {
              return _accessDeniedWidget(
                'Your role does not have permission to perform QR verification.',
              );
            }
            return const QrScanScreen();
          },
        );
      case AppRoutes.files:
        return MaterialPageRoute(
          builder: (context) => FilesFoldersScreen(storageService: sl()),
        );
      case AppRoutes.maintenance:
        return MaterialPageRoute(
          builder: (context) {
            if (!RolePermissions.canManageMaintenance(_currentRole(context))) {
              return _accessDeniedWidget(
                'Your role does not have permission to manage maintenance.',
              );
            }
            return const MaintenanceListScreen();
          },
        );
      case AppRoutes.chatList:
        return MaterialPageRoute(
          builder: (context) => ChatListScreen(
            onTapChat: (chat) => Navigator.of(
              context,
            ).pushNamed(AppRoutes.chatDetail, arguments: chat),
          ),
        );
      case AppRoutes.chatDetail:
        final chat = settings.arguments as ChatSummary?;
        return MaterialPageRoute(
          builder: (context) => ChatDetailScreen(
            chatId: chat?.id ?? '1',
            contactName: chat?.name ?? 'David Nelson',
          ),
        );
      case AppRoutes.locationSetup:
        final hasSelection = settings.arguments as bool? ?? true;
        return MaterialPageRoute(
          builder: (context) => LocationSetupScreen(
            hasSelection: hasSelection,
            onSaveAndContinue: () =>
                Navigator.of(context).pushNamed(AppRoutes.dashboard),
          ),
        );
      case AppRoutes.locationConfirm:
        return MaterialPageRoute(
          builder: (context) => const LocationSetupScreen(hasSelection: false),
        );
      case AppRoutes.analytics:
        return MaterialPageRoute(
          builder: (context) {
            if (!RolePermissions.canViewAnalytics(_currentRole(context))) {
              return _accessDeniedWidget(
                'Your role does not have permission to view analytics.',
              );
            }
            return const AnalyticsScreen();
          },
        );
      case AppRoutes.reports:
        return MaterialPageRoute(
          builder: (context) {
            if (!RolePermissions.canViewReports(_currentRole(context))) {
              return _accessDeniedWidget(
                'Your role does not have permission to view reports.',
              );
            }
            return const ReportsScreen();
          },
        );
      case AppRoutes.settings:
        return MaterialPageRoute(
          builder: (context) => const SettingsScreen(),
        );
      case AppRoutes.categoryAssets:
        final category = settings.arguments as String? ?? 'Machinery';
        return MaterialPageRoute(
          builder: (context) => CategoryAssetsScreen(categoryName: category),
        );
      default:
        return MaterialPageRoute(
          builder: (_) =>
              const Scaffold(body: Center(child: Text('Route not found'))),
        );
    }
  }
}
