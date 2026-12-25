import 'package:get_it/get_it.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:hive/hive.dart';

import 'core/database/models/sync_mutation_model.dart';
import 'core/localization/locale_cubit.dart';
import 'core/services/security/biometric_service.dart';
import 'core/services/export/excel_export_service.dart';
import 'core/services/export/excel_export_service_impl.dart';
import 'core/services/export/pdf_export_service.dart';
import 'core/services/export/pdf_export_service_impl.dart';
import 'core/services/sync/sync_manager.dart';
import 'features/auth/data/datasources/auth_remote_data_source.dart';
import 'features/auth/data/repositories/auth_repository_impl.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/domain/usecases/get_current_user_usecase.dart';
import 'features/auth/domain/usecases/login_usecase.dart';
import 'features/auth/domain/usecases/logout_usecase.dart';
import 'features/auth/domain/usecases/sign_up_usecase.dart';
import 'features/auth/domain/usecases/reset_password_usecase.dart';
import 'features/auth/domain/usecases/google_sign_in_usecase.dart';
import 'features/auth/domain/usecases/apple_sign_in_usecase.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/assets/domain/repositories/assets_repository.dart';
import 'features/assets/data/repositories/assets_repository_impl.dart';
import 'features/assets/presentation/bloc/assets_bloc.dart';
import 'features/assets/presentation/bloc/operational_bloc.dart';
import 'core/services/storage/storage_service.dart';
import 'core/services/storage/cloudinary_storage_service.dart';
import 'core/network/api_client.dart';
import 'package:dio/dio.dart';
import 'features/settings/domain/repositories/organization_repository.dart';
import 'features/settings/data/repositories/organization_repository_impl.dart';
import 'features/settings/domain/repositories/notification_repository.dart';
import 'features/settings/data/repositories/notification_repository_impl.dart';
import 'features/chat/domain/repositories/chat_repository.dart';
import 'features/chat/data/repositories/chat_repository_impl.dart';
import 'features/chat/presentation/bloc/chat_bloc.dart';

final sl = GetIt.instance;

Future<void> init() async {
  // Core
  sl.registerLazySingleton(() => FirebaseAuth.instance);
  sl.registerLazySingleton(() => FirebaseFirestore.instance);
  sl.registerLazySingleton(() => GoogleSignIn(
    serverClientId: const String.fromEnvironment(
      'GOOGLE_SERVER_CLIENT_ID',
      defaultValue: 'YOUR_GOOGLE_SERVER_CLIENT_ID',
    ),
  ));

  // Localization
  sl.registerLazySingleton(() => LocaleCubit());

  // Biometrics
  sl.registerLazySingleton(() => BiometricService());

  // Export Services
  sl.registerLazySingleton<PdfExportService>(() => PdfExportServiceImpl());
  sl.registerLazySingleton<ExcelExportService>(() => ExcelExportServiceImpl());

  // Hive Box & Sync Manager
  sl.registerLazySingleton<Box<SyncMutation>>(() => Hive.box<SyncMutation>('sync_queue_box'));
  sl.registerLazySingleton(() => SyncManager(firestore: sl(), outboxBox: sl())..startMonitoring());

  // Features - Auth
  // Bloc
  sl.registerFactory(
    () => AuthBloc(
      loginUseCase: sl(),
      signUpUseCase: sl(),
      logoutUseCase: sl(),
      getCurrentUserUseCase: sl(),
      resetPasswordUseCase: sl(),
      googleSignInUseCase: sl(),
      appleSignInUseCase: sl(),
      authRepository: sl(),
    ),
  );

  // UseCases
  sl.registerLazySingleton(() => LoginUseCase(sl()));
  sl.registerLazySingleton(() => SignUpUseCase(sl()));
  sl.registerLazySingleton(() => LogoutUseCase(sl()));
  sl.registerLazySingleton(() => GetCurrentUserUseCase(sl()));
  sl.registerLazySingleton(() => ResetPasswordUseCase(sl()));
  sl.registerLazySingleton(() => GoogleSignInUseCase(sl()));
  sl.registerLazySingleton(() => AppleSignInUseCase(sl()));

  // Repository
  sl.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(remoteDataSource: sl()),
  );

  // Data sources
  sl.registerLazySingleton<AuthRemoteDataSource>(
    () => AuthRemoteDataSourceImpl(
      firebaseAuth: sl(),
      firestore: sl(),
      googleSignIn: sl(),
      dio: sl(),
    ),
  );

  // Services - Storage and Firebase
  sl.registerLazySingleton(() => ApiClient(baseUrl: const String.fromEnvironment('BACKEND_URL', defaultValue: 'https://worldassets.vercel.app/api')));
  sl.registerLazySingleton<Dio>(() => sl<ApiClient>().dio);
  sl.registerLazySingleton<StorageService>(
    () => CloudinaryStorageServiceImpl(dio: sl()),
  );

  // Features - Assets
  // Bloc
  sl.registerFactory(() => AssetsBloc(repository: sl()));
  sl.registerFactory(() => OperationalBloc(repository: sl()));

  // Repository
  sl.registerLazySingleton<AssetsRepository>(
    () => AssetsRepositoryImpl(
      firestore: sl(),
      firebaseAuth: sl(),
      assetsBox: Hive.box('assets_box'),
      maintenanceBox: Hive.box('maintenance_box'),
      auditLogsBox: Hive.box('audit_logs_box'),
      changeEstimatesBox: Hive.box('change_estimates_box'),
      impairmentsBox: Hive.box('impairments_box'),
      usageLogsBox: Hive.box('usage_logs_box'),
      syncManager: sl(),
    ),
  );

  // Features - Settings (Organization & Notifications)
  sl.registerLazySingleton<OrganizationRepository>(
    () => OrganizationRepositoryImpl(
      firestore: sl(),
      organizationProfileBox: Hive.box('organization_profile_box'),
      workspaceMembersBox: Hive.box('workspace_members_box'),
      syncManager: sl(),
    ),
  );

  sl.registerLazySingleton<NotificationRepository>(
    () => NotificationRepositoryImpl(
      firestore: sl(),
      notificationsBox: Hive.box('notifications_box'),
      syncManager: sl(),
    ),
  );

  // Features - Chat
  sl.registerFactory(() => ChatBloc(chatRepository: sl(), organizationRepository: sl()));
  sl.registerLazySingleton<ChatRepository>(() => ChatRepositoryImpl(firestore: sl(), firebaseAuth: sl()));
}
