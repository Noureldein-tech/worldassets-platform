import 'package:firebase_auth/firebase_auth.dart';
import '../../domain/entities/user_entity.dart';

class UserModel extends UserEntity {
  const UserModel({
    required super.id,
    required super.email,
    super.isEmailVerified,
    super.orgId,
    super.role,
    super.firstName,
    super.lastName,
    super.jobTitle,
    super.phone,
    super.profileComplete,
    super.photoUrl,
    super.passwordConfigured,
    super.passwordPromptCompleted,
  });

  factory UserModel.fromFirebaseUser(User user) {
    return UserModel(
      id: user.uid,
      email: user.email ?? '',
      isEmailVerified: user.emailVerified,
      passwordConfigured: false,
      passwordPromptCompleted: false,
    );
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] as String,
      email: json['email'] as String,
      isEmailVerified: json['isEmailVerified'] as bool? ?? false,
      orgId: json['orgId'] as String?,
      role: json['role'] as String?,
      firstName: json['firstName'] as String?,
      lastName: json['lastName'] as String?,
      jobTitle: json['jobTitle'] as String?,
      phone: json['phone'] as String?,
      profileComplete: json['profileComplete'] as bool? ?? false,
      photoUrl: json['photoUrl'] as String?,
      passwordConfigured: json['passwordConfigured'] as bool? ?? false,
      passwordPromptCompleted: json['passwordPromptCompleted'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'isEmailVerified': isEmailVerified,
      'orgId': orgId,
      'role': role,
      'firstName': firstName,
      'lastName': lastName,
      'jobTitle': jobTitle,
      'phone': phone,
      'profileComplete': profileComplete,
      'photoUrl': photoUrl,
      'passwordConfigured': passwordConfigured,
      'passwordPromptCompleted': passwordPromptCompleted,
    };
  }
}
