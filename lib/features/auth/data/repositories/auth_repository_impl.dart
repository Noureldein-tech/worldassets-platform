import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:hive/hive.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource remoteDataSource;

  AuthRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, UserEntity>> login({
    required String email,
    required String password,
  }) async {
    try {
      final user = await remoteDataSource.login(
        email: email,
        password: password,
      );
      await _clearCacheOnUserSwitch(user.id);
      return Right(user);
    } catch (e) {
      debugPrint('LOGIN ERROR type=${e.runtimeType} toString=$e');
      return Left(ServerFailure(_mapFirebaseException(e)));
    }
  }

  @override
  Future<Either<Failure, UserEntity>> signUp({
    required String email,
    required String password,
  }) async {
    try {
      final user = await remoteDataSource.completeRegistration(
        email: email,
        password: password,
      );
      await _clearCacheOnUserSwitch(user.id);
      return Right(user);
    } catch (e) {
      return Left(ServerFailure(_mapFirebaseException(e)));
    }
  }

  @override
  Future<Either<Failure, void>> logout() async {
    try {
      await remoteDataSource.logout();

      // Clear local Hive caches to isolate data upon logout
      await Future.wait([
        _clearBoxIfExists('assets_box'),
        _clearBoxIfExists('categories_box'),
        _clearBoxIfExists('locations_box'),
        _clearBoxIfExists('departments_box'),
        _clearBoxIfExists('cost_centers_box'),
        _clearBoxIfExists('maintenance_box'),
        _clearBoxIfExists('impairments_box'),
        _clearBoxIfExists('change_estimates_box'),
        _clearBoxIfExists('audit_logs_box'),
        _clearBoxIfExists('usage_logs_box'),
        _clearBoxIfExists('sync_queue_box'),
        _clearBoxIfExists('organization_counters'),
        _clearBoxIfExists('organization_profile_box'),
        _clearBoxIfExists('notifications_box'),
        _clearBoxIfExists('workspace_members_box'),
      ]);

      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(_mapFirebaseException(e)));
    }
  }

  Future<void> _clearCacheOnUserSwitch(String currentUid) async {
    final box = Hive.box('settings_box');
    final lastUid = box.get('last_authenticated_uid') as String?;
    if (lastUid != currentUid) {
      // Clear all local caches
      await Future.wait([
        _clearBoxIfExists('assets_box'),
        _clearBoxIfExists('categories_box'),
        _clearBoxIfExists('locations_box'),
        _clearBoxIfExists('departments_box'),
        _clearBoxIfExists('cost_centers_box'),
        _clearBoxIfExists('maintenance_box'),
        _clearBoxIfExists('impairments_box'),
        _clearBoxIfExists('change_estimates_box'),
        _clearBoxIfExists('audit_logs_box'),
        _clearBoxIfExists('usage_logs_box'),
        _clearBoxIfExists('sync_queue_box'),
        _clearBoxIfExists('organization_counters'),
        _clearBoxIfExists('organization_profile_box'),
        _clearBoxIfExists('notifications_box'),
        _clearBoxIfExists('workspace_members_box'),
      ]);
      await box.put('last_authenticated_uid', currentUid);
    }
  }

  Future<void> _clearBoxIfExists(String boxName) async {
    try {
      if (Hive.isBoxOpen(boxName)) {
        await Hive.box(boxName).clear();
      } else {
        final box = await Hive.openBox(boxName);
        await box.clear();
        await box.close();
      }
    } catch (_) {}
  }

  @override
  Future<Either<Failure, UserEntity?>> getCurrentUser() async {
    try {
      final user = await remoteDataSource.getCurrentUser();
      if (user != null) {
        await _clearCacheOnUserSwitch(user.id);
      }
      return Right(user);
    } catch (e) {
      return Left(ServerFailure(_mapFirebaseException(e)));
    }
  }

  @override
  Future<Either<Failure, void>> sendPasswordResetEmail(String email) async {
    try {
      await remoteDataSource.sendPasswordResetEmail(email);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(_mapFirebaseException(e)));
    }
  }

  @override
  Future<Either<Failure, void>> updateUserProfile({
    required String uid,
    required String firstName,
    required String lastName,
    required String jobTitle,
    required String phone,
    String? photoUrl,
  }) async {
    try {
      await remoteDataSource.updateUserProfile(
        uid: uid,
        firstName: firstName,
        lastName: lastName,
        jobTitle: jobTitle,
        phone: phone,
        photoUrl: photoUrl,
      );
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(_mapFirebaseException(e)));
    }
  }

  @override
  Future<Either<Failure, UserEntity>> signInWithGoogle() async {
    try {
      final user = await remoteDataSource.signInWithGoogle();
      await _clearCacheOnUserSwitch(user.id);
      return Right(user);
    } catch (e) {
      debugPrint('GOOGLE SIGN-IN ERROR type=${e.runtimeType} toString=$e');
      return Left(ServerFailure(_mapFirebaseException(e)));
    }
  }

  @override
  Future<Either<Failure, UserEntity>> signInWithApple() async {
    try {
      final user = await remoteDataSource.signInWithApple();
      await _clearCacheOnUserSwitch(user.id);
      return Right(user);
    } catch (e) {
      return Left(ServerFailure(_mapFirebaseException(e)));
    }
  }

  @override
  Future<Either<Failure, void>> sendEmailOtp(String email) async {
    try {
      await remoteDataSource.sendEmailOtp(email);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(_mapFirebaseException(e)));
    }
  }

  @override
  Future<Either<Failure, bool>> verifyEmailOtp({required String email, required String otp}) async {
    try {
      final verified = await remoteDataSource.verifyEmailOtp(email: email, otp: otp);
      return Right(verified);
    } catch (e) {
      return Left(ServerFailure(_mapFirebaseException(e)));
    }
  }

  @override
  Future<Either<Failure, UserEntity>> completeRegistration({required String email, required String password}) async {
    try {
      final user = await remoteDataSource.completeRegistration(email: email, password: password);
      await _clearCacheOnUserSwitch(user.id);
      return Right(user);
    } catch (e) {
      return Left(ServerFailure(_mapFirebaseException(e)));
    }
  }

  @override
  Future<Either<Failure, void>> linkPasswordForGoogleUser({required String password}) async {
    try {
      await remoteDataSource.linkPasswordForGoogleUser(password: password);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(_mapFirebaseException(e)));
    }
  }

  @override
  Future<Either<Failure, void>> skipSecureAccountPrompt({required String uid}) async {
    try {
      await remoteDataSource.skipSecureAccountPrompt(uid: uid);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(_mapFirebaseException(e)));
    }
  }

  String _mapFirebaseException(Object exception) {
    if (exception is FirebaseAuthException) {
      switch (exception.code) {
        case 'invalid-email':
        case 'invalid-email-format':
          return 'Please enter a valid email address.';
        case 'wrong-password':
        case 'invalid-credential':
          return 'Incorrect password. Please try again.';
        case 'user-not-found':
          return 'No account found with this email.';
        case 'email-already-in-use':
          return 'An account with this email already exists.';
        case 'too-many-requests':
          return 'Too many attempts. Please try again later.';
        case 'network-request-failed':
          return 'No internet connection. Please check your network and try again.';
        case 'service-unavailable':
          return 'Service temporarily unavailable. Please try again later.';
        case 'configuration-not-found':
          return 'Google Sign-In is not enabled in Firebase Console. Please enable Google Sign-In under Authentication > Sign-in method in your Firebase project.';
        default:
          if (exception.message != null &&
              (exception.message!.contains('CONFIGURATION_NOT_FOUND') ||
               exception.message!.contains('configuration-not-found'))) {
            return 'Google Sign-In is not enabled in Firebase Console. Please enable Google Sign-In under Authentication > Sign-in method in your Firebase project.';
          }
          return 'Something went wrong. Please try again.';
      }
    } else if (exception is FirebaseException) {
      debugPrint('FirebaseException code=${exception.code} msg=${exception.message}');
      if (exception.code == 'permission-denied' ||
          (exception.message != null && exception.message!.contains('PERMISSION_DENIED'))) {
        return 'Database not set up yet. Please enable Cloud Firestore in your Firebase Console.';
      }
      if (exception.code == 'configuration-not-found' ||
          (exception.message != null && exception.message!.contains('CONFIGURATION_NOT_FOUND'))) {
        return 'Google Sign-In is not enabled in Firebase Console.';
      }
      if (exception.code == 'unavailable' ||
          exception.code == 'service-unavailable') {
        return 'Database not set up yet. Please enable Cloud Firestore in your Firebase Console.';
      }
      return 'Something went wrong. Please try again.';
    } else if (exception is PlatformException) {
      if (exception.code == '10' || exception.code == '12500') {
        return 'Google Sign-In configuration error (developer error). Make sure the SHA-1 fingerprint of the signing certificate is registered in Firebase console.';
      }
      if (exception.code == 'sign_in_failed') {
        return 'Google Sign-In failed. Please try again.';
      }
      if (exception.code == 'network_error') {
        return 'No internet connection. Please check your network and try again.';
      }
      return exception.message ?? 'Something went wrong. Please try again.';
    } else {
      final errStr = exception.toString().toLowerCase();
      if (errStr.contains('cancelled') || errStr.contains('canceled')) {
        return 'Sign-in was cancelled.';
      }
      if (errStr.contains('socketexception') ||
          errStr.contains('connection failed') ||
          errStr.contains('network') ||
          errStr.contains('hostlookup')) {
        return 'No internet connection. Please check your network and try again.';
      }
      return 'Something went wrong. Please try again.';
    }
  }
}
