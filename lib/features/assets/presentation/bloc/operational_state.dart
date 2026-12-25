import 'package:equatable/equatable.dart';
import '../../domain/entities/maintenance_entity.dart';
import '../../domain/entities/audit_log_entity.dart';
import '../../domain/entities/change_estimate_entity.dart';
import '../../domain/entities/impairment_entity.dart';
import '../../domain/entities/usage_log_entity.dart';

abstract class OperationalState extends Equatable {
  const OperationalState();

  @override
  List<Object?> get props => [];
}

class OperationalInitial extends OperationalState {}

class OperationalLoading extends OperationalState {}

class MaintenanceLoaded extends OperationalState {
  final List<MaintenanceEntity> records;

  const MaintenanceLoaded(this.records);

  @override
  List<Object?> get props => [records];
}

class AuditLogsLoaded extends OperationalState {
  final List<AuditLogEntity> logs;

  const AuditLogsLoaded(this.logs);

  @override
  List<Object?> get props => [logs];
}

class ChangeEstimatesLoaded extends OperationalState {
  final List<ChangeEstimateEntity> changeEstimates;

  const ChangeEstimatesLoaded(this.changeEstimates);

  @override
  List<Object?> get props => [changeEstimates];
}

class ImpairmentsLoaded extends OperationalState {
  final List<ImpairmentEntity> impairments;

  const ImpairmentsLoaded(this.impairments);

  @override
  List<Object?> get props => [impairments];
}

class UsageLogsLoaded extends OperationalState {
  final List<UsageLogEntity> logs;

  const UsageLogsLoaded(this.logs);

  @override
  List<Object?> get props => [logs];
}

class OperationalError extends OperationalState {
  final String message;

  const OperationalError(this.message);

  @override
  List<Object?> get props => [message];
}
