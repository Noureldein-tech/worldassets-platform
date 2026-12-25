import 'package:equatable/equatable.dart';
import '../../domain/entities/maintenance_entity.dart';
import '../../domain/entities/audit_log_entity.dart';
import '../../domain/entities/change_estimate_entity.dart';
import '../../domain/entities/impairment_entity.dart';
import '../../domain/entities/usage_log_entity.dart';

abstract class OperationalEvent extends Equatable {
  const OperationalEvent();

  @override
  List<Object?> get props => [];
}

class FetchMaintenanceRecords extends OperationalEvent {
  final String assetCode;

  const FetchMaintenanceRecords(this.assetCode);

  @override
  List<Object?> get props => [assetCode];
}

class AddMaintenanceRecordRequested extends OperationalEvent {
  final MaintenanceEntity record;

  const AddMaintenanceRecordRequested(this.record);

  @override
  List<Object?> get props => [record];
}

class FetchAuditLogs extends OperationalEvent {
  final String assetId;

  const FetchAuditLogs(this.assetId);

  @override
  List<Object?> get props => [assetId];
}

class AddAuditLogRequested extends OperationalEvent {
  final AuditLogEntity log;

  const AddAuditLogRequested(this.log);

  @override
  List<Object?> get props => [log];
}

class FetchChangeEstimates extends OperationalEvent {
  final String assetId;

  const FetchChangeEstimates(this.assetId);

  @override
  List<Object?> get props => [assetId];
}

class AddChangeEstimateRequested extends OperationalEvent {
  final ChangeEstimateEntity changeEstimate;

  const AddChangeEstimateRequested(this.changeEstimate);

  @override
  List<Object?> get props => [changeEstimate];
}

class FetchImpairments extends OperationalEvent {
  final String assetId;

  const FetchImpairments(this.assetId);

  @override
  List<Object?> get props => [assetId];
}

class AddImpairmentRequested extends OperationalEvent {
  final ImpairmentEntity impairment;

  const AddImpairmentRequested(this.impairment);

  @override
  List<Object?> get props => [impairment];
}

class FetchUsageLogs extends OperationalEvent {
  final String assetId;

  const FetchUsageLogs(this.assetId);

  @override
  List<Object?> get props => [assetId];
}

class AddUsageLogRequested extends OperationalEvent {
  final UsageLogEntity log;

  const AddUsageLogRequested(this.log);

  @override
  List<Object?> get props => [log];
}

class ResetOperational extends OperationalEvent {}
