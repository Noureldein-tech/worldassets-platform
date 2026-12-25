import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../entities/asset_entity.dart';
import '../entities/maintenance_entity.dart';
import '../entities/audit_log_entity.dart';
import '../entities/change_estimate_entity.dart';
import '../entities/impairment_entity.dart';
import '../entities/usage_log_entity.dart';

abstract class AssetsRepository {
  Future<Either<Failure, List<AssetEntity>>> getAssets();
  Future<Either<Failure, void>> addAsset(AssetEntity asset);
  Future<Either<Failure, void>> deleteAsset(String id);

  Future<Either<Failure, List<MaintenanceEntity>>> getMaintenanceRecords(String assetCode);
  Future<Either<Failure, void>> addMaintenanceRecord(MaintenanceEntity record);
  Future<Either<Failure, List<AuditLogEntity>>> getAuditLogs(String assetId);
  Future<Either<Failure, void>> addAuditLog(AuditLogEntity log);

  Future<Either<Failure, List<ChangeEstimateEntity>>> getChangeEstimates(String assetId);
  Future<Either<Failure, void>> addChangeEstimate(ChangeEstimateEntity changeEstimate);
  Future<Either<Failure, List<ImpairmentEntity>>> getImpairments(String assetId);
  Future<Either<Failure, void>> addImpairment(ImpairmentEntity impairment);
  Future<Either<Failure, List<UsageLogEntity>>> getUsageLogs(String assetId);
  Future<Either<Failure, void>> addUsageLog(UsageLogEntity log);
}
