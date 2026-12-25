import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:assets_management/features/auth/domain/entities/user_entity.dart';
import 'package:assets_management/features/auth/domain/repositories/auth_repository.dart';
import 'package:assets_management/features/auth/domain/usecases/login_usecase.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late LoginUseCase usecase;
  late MockAuthRepository mockAuthRepository;

  setUp(() {
    mockAuthRepository = MockAuthRepository();
    usecase = LoginUseCase(mockAuthRepository);
  });

  const tEmail = 'test@example.com';
  const tPassword = 'password123';
  const tUser = UserEntity(id: '1', email: tEmail);

  test(
    'should get user entity from the repository when login is successful',
    () async {
      // arrange
      when(
        () => mockAuthRepository.login(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => const Right(tUser));

      // act
      final result = await usecase(
        const LoginParams(email: tEmail, password: tPassword),
      );

      // assert
      expect(result, const Right(tUser));
      verify(
        () => mockAuthRepository.login(email: tEmail, password: tPassword),
      );
      verifyNoMoreInteractions(mockAuthRepository);
    },
  );
}
