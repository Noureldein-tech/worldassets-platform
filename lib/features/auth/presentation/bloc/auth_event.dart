import 'package:equatable/equatable.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object> get props => [];
}

class AuthCheckRequested extends AuthEvent {}

class AuthLoginRequested extends AuthEvent {
  final String email;
  final String password;

  const AuthLoginRequested({required this.email, required this.password});

  @override
  List<Object> get props => [email, password];
}

class AuthSignUpRequested extends AuthEvent {
  final String email;
  final String password;

  const AuthSignUpRequested({required this.email, required this.password});

  @override
  List<Object> get props => [email, password];
}

class AuthLogoutRequested extends AuthEvent {}

class AuthResetPasswordRequested extends AuthEvent {
  final String email;

  const AuthResetPasswordRequested(this.email);

  @override
  List<Object> get props => [email];
}

class AuthProfileUpdateRequested extends AuthEvent {
  final String uid;
  final String firstName;
  final String lastName;
  final String jobTitle;
  final String phone;
  final String? photoUrl;

  const AuthProfileUpdateRequested({
    required this.uid,
    required this.firstName,
    required this.lastName,
    required this.jobTitle,
    required this.phone,
    this.photoUrl,
  });

  @override
  List<Object> get props => [uid, firstName, lastName, jobTitle, phone, photoUrl ?? ''];
}

class AuthGoogleSignInRequested extends AuthEvent {}

class AuthAppleSignInRequested extends AuthEvent {}

class AuthRefreshRequested extends AuthEvent {}
