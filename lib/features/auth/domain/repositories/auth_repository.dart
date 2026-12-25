import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../entities/user_entity.dart';

abstract class AuthRepository {
  Future<Either<Failure, UserEntity>> login({
    required String email,
    required String password,
  });
  Future<Either<Failure, UserEntity>> signUp({
    required String email,
    required String password,
  });
  Future<Either<Failure, void>> logout();
  Future<Either<Failure, UserEntity?>> getCurrentUser();
  Future<Either<Failure, void>> sendPasswordResetEmail(String email);
  Future<Either<Failure, void>> updateUserProfile({
    required String uid,
    required String firstName,
    required String lastName,
    required String jobTitle,
    required String phone,
    String? photoUrl,
  });
  Future<Either<Failure, UserEntity>> signInWithGoogle();
  Future<Either<Failure, UserEntity>> signInWithApple();

  Future<Either<Failure, void>> sendEmailOtp(String email);
  Future<Either<Failure, bool>> verifyEmailOtp({required String email, required String otp});
  Future<Either<Failure, UserEntity>> completeRegistration({required String email, required String password});
  Future<Either<Failure, void>> linkPasswordForGoogleUser({required String password});
  Future<Either<Failure, void>> skipSecureAccountPrompt({required String uid});
}
