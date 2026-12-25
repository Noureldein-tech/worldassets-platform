import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:dartz/dartz.dart';
import 'package:assets_management/core/error/failures.dart';
import 'package:assets_management/features/auth/domain/entities/user_entity.dart';
import 'package:assets_management/features/auth/domain/repositories/auth_repository.dart';
import 'package:assets_management/features/auth/domain/usecases/get_current_user_usecase.dart';
import 'package:assets_management/features/auth/domain/usecases/login_usecase.dart';
import 'package:assets_management/features/auth/domain/usecases/logout_usecase.dart';
import 'package:assets_management/features/auth/domain/usecases/sign_up_usecase.dart';
import 'package:assets_management/features/auth/domain/usecases/reset_password_usecase.dart';
import 'package:assets_management/features/auth/domain/usecases/google_sign_in_usecase.dart';
import 'package:assets_management/features/auth/domain/usecases/apple_sign_in_usecase.dart';
import 'package:assets_management/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:assets_management/features/auth/presentation/bloc/auth_event.dart';
import 'package:assets_management/features/auth/presentation/bloc/auth_state.dart';

class MockLoginUseCase extends Mock implements LoginUseCase {}

class MockSignUpUseCase extends Mock implements SignUpUseCase {}

class MockLogoutUseCase extends Mock implements LogoutUseCase {}

class MockGetCurrentUserUseCase extends Mock implements GetCurrentUserUseCase {}

class MockResetPasswordUseCase extends Mock implements ResetPasswordUseCase {}

class MockGoogleSignInUseCase extends Mock implements GoogleSignInUseCase {}

class MockAppleSignInUseCase extends Mock implements AppleSignInUseCase {}

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late AuthBloc bloc;
  late MockLoginUseCase mockLoginUseCase;
  late MockSignUpUseCase mockSignUpUseCase;
  late MockLogoutUseCase mockLogoutUseCase;
  late MockGetCurrentUserUseCase mockGetCurrentUserUseCase;
  late MockResetPasswordUseCase mockResetPasswordUseCase;
  late MockGoogleSignInUseCase mockGoogleSignInUseCase;
  late MockAppleSignInUseCase mockAppleSignInUseCase;
  late MockAuthRepository mockAuthRepository;

  setUp(() {
    mockLoginUseCase = MockLoginUseCase();
    mockSignUpUseCase = MockSignUpUseCase();
    mockLogoutUseCase = MockLogoutUseCase();
    mockGetCurrentUserUseCase = MockGetCurrentUserUseCase();
    mockResetPasswordUseCase = MockResetPasswordUseCase();
    mockGoogleSignInUseCase = MockGoogleSignInUseCase();
    mockAppleSignInUseCase = MockAppleSignInUseCase();
    mockAuthRepository = MockAuthRepository();

    bloc = AuthBloc(
      loginUseCase: mockLoginUseCase,
      signUpUseCase: mockSignUpUseCase,
      logoutUseCase: mockLogoutUseCase,
      getCurrentUserUseCase: mockGetCurrentUserUseCase,
      resetPasswordUseCase: mockResetPasswordUseCase,
      googleSignInUseCase: mockGoogleSignInUseCase,
      appleSignInUseCase: mockAppleSignInUseCase,
      authRepository: mockAuthRepository,
    );

    registerFallbackValue(const LoginParams(email: '', password: ''));
  });

  test('initial state should be AuthInitial', () {
    expect(bloc.state, equals(AuthInitial()));
  });

  group('login', () {
    const tEmail = 'test@example.com';
    const tPassword = 'password123';
    const tUser = UserEntity(id: '1', email: tEmail);

    blocTest<AuthBloc, AuthState>(
      'should emit [AuthLoading, Authenticated] when login is successful',
      build: () {
        when(
          () => mockLoginUseCase(any()),
        ).thenAnswer((_) async => const Right(tUser));
        return bloc;
      },
      act: (bloc) => bloc.add(
        const AuthLoginRequested(email: tEmail, password: tPassword),
      ),
      expect: () => [AuthLoading(), const Authenticated(tUser)],
    );

    blocTest<AuthBloc, AuthState>(
      'should emit [AuthLoading, AuthError] when login fails',
      build: () {
        when(() => mockLoginUseCase(any())).thenAnswer(
          (_) async => const Left(ServerFailure('Invalid credentials')),
        );
        return bloc;
      },
      act: (bloc) => bloc.add(
        const AuthLoginRequested(email: tEmail, password: tPassword),
      ),
      expect: () => [AuthLoading(), const AuthError('Invalid credentials')],
    );
  });
}
