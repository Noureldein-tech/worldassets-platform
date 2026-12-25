import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import '../core/localization/app_localizations.dart';
import '../core/localization/locale_cubit.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/presentation/bloc/auth_bloc.dart';
import '../features/auth/presentation/bloc/auth_event.dart';
import '../features/auth/presentation/bloc/auth_state.dart';
import '../features/assets/presentation/bloc/assets_bloc.dart';
import '../features/assets/presentation/bloc/assets_event.dart';
import '../features/assets/presentation/bloc/operational_bloc.dart';
import '../features/assets/presentation/bloc/operational_event.dart';
import '../core/services/sync/sync_manager.dart';
import '../injection_container.dart';
import 'routes/app_router.dart';
import 'routes/app_routes.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>(
          create: (_) => sl<AuthBloc>()..add(AuthCheckRequested()),
        ),
        BlocProvider<LocaleCubit>(
          create: (_) => sl<LocaleCubit>(),
        ),
        BlocProvider<AssetsBloc>(
          create: (_) => sl<AssetsBloc>(),
        ),
        BlocProvider<OperationalBloc>(
          create: (_) => sl<OperationalBloc>(),
        ),
      ],
      child: BlocBuilder<LocaleCubit, Locale>(
        builder: (context, locale) {
          return BlocListener<AuthBloc, AuthState>(
            listenWhen: (previous, current) =>
                previous is! AuthInitial && current is Unauthenticated,
            listener: (context, state) {
              // 1. Stop background synchronization monitoring connectivity
              sl<SyncManager>().stopMonitoring();

              // 2. Clear state of global blocs
              context.read<AssetsBloc>().add(ResetAssets());
              context.read<OperationalBloc>().add(ResetOperational());

              // 3. Clear navigation stack and route to login
              navigatorKey.currentState?.pushNamedAndRemoveUntil(
                AppRoutes.login,
                (route) => false,
              );
            },
            child: MaterialApp(
              navigatorKey: navigatorKey,
              title: 'WorldAssets',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(languageCode: locale.languageCode),
              scrollBehavior: const AppScrollBehavior(),
              initialRoute: AppRoutes.splash,
              onGenerateRoute: AppRouter.onGenerateRoute,
              locale: locale,
              // Full RTL support for Arabic
              localeResolutionCallback: (deviceLocale, supportedLocales) {
                for (final supported in supportedLocales) {
                  if (supported.languageCode == locale.languageCode) {
                    return locale;
                  }
                }
                return const Locale('en');
              },
              supportedLocales: const [
                Locale('en'),
                Locale('ar'),
              ],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
            ),
          );
        },
      ),
    );
  }
}

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}
