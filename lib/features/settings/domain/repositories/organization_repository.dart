import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../entities/organization_entity.dart';

abstract class OrganizationRepository {
  Future<Either<Failure, OrganizationEntity>> getOrganization(String orgId);
  Future<Either<Failure, void>> saveOrganization(OrganizationEntity org);
  Future<Either<Failure, List<UserEntity>>> getWorkspaceMembers(String orgId);
  Future<Either<Failure, void>> inviteUser({
    required String email,
    required String firstName,
    required String lastName,
    required String jobTitle,
    required String role,
    required String orgId,
    required List<String> workspaceIds,
  });
}
