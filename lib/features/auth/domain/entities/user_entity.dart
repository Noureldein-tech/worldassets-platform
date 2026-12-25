import 'package:equatable/equatable.dart';

class UserEntity extends Equatable {
  const UserEntity({
    required this.id,
    required this.email,
    this.isEmailVerified = false,
    this.orgId,
    this.role,
    this.firstName,
    this.lastName,
    this.jobTitle,
    this.phone,
    this.profileComplete = false,
    this.photoUrl,
    this.passwordConfigured = false,
    this.passwordPromptCompleted = false,
  });

  final String id;
  final String email;
  final bool isEmailVerified;
  final String? orgId;
  final String? role;
  final String? firstName;
  final String? lastName;
  final String? jobTitle;
  final String? phone;
  final bool profileComplete;
  final String? photoUrl;
  final bool passwordConfigured;
  final bool passwordPromptCompleted;

  UserEntity copyWith({
    String? id,
    String? email,
    bool? isEmailVerified,
    String? orgId,
    String? role,
    String? firstName,
    String? lastName,
    String? jobTitle,
    String? phone,
    bool? profileComplete,
    String? photoUrl,
    bool? passwordConfigured,
    bool? passwordPromptCompleted,
  }) {
    return UserEntity(
      id: id ?? this.id,
      email: email ?? this.email,
      isEmailVerified: isEmailVerified ?? this.isEmailVerified,
      orgId: orgId ?? this.orgId,
      role: role ?? this.role,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      jobTitle: jobTitle ?? this.jobTitle,
      phone: phone ?? this.phone,
      profileComplete: profileComplete ?? this.profileComplete,
      photoUrl: photoUrl ?? this.photoUrl,
      passwordConfigured: passwordConfigured ?? this.passwordConfigured,
      passwordPromptCompleted: passwordPromptCompleted ?? this.passwordPromptCompleted,
    );
  }

  @override
  List<Object?> get props => [
        id,
        email,
        isEmailVerified,
        orgId,
        role,
        firstName,
        lastName,
        jobTitle,
        phone,
        profileComplete,
        photoUrl,
        passwordConfigured,
        passwordPromptCompleted,
      ];
}
