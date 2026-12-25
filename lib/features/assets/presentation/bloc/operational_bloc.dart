import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/repositories/assets_repository.dart';
import 'operational_event.dart';
import 'operational_state.dart';

class OperationalBloc extends Bloc<OperationalEvent, OperationalState> {
  final AssetsRepository repository;

  OperationalBloc({required this.repository}) : super(OperationalInitial()) {
    on<FetchMaintenanceRecords>(_onFetchMaintenanceRecords);
    on<AddMaintenanceRecordRequested>(_onAddMaintenanceRecordRequested);
    on<FetchAuditLogs>(_onFetchAuditLogs);
    on<AddAuditLogRequested>(_onAddAuditLogRequested);
    on<FetchChangeEstimates>(_onFetchChangeEstimates);
    on<AddChangeEstimateRequested>(_onAddChangeEstimateRequested);
    on<FetchImpairments>(_onFetchImpairments);
    on<AddImpairmentRequested>(_onAddImpairmentRequested);
    on<FetchUsageLogs>(_onFetchUsageLogs);
    on<AddUsageLogRequested>(_onAddUsageLogRequested);
    on<ResetOperational>((event, emit) => emit(OperationalInitial()));
  }

  Future<void> _onFetchMaintenanceRecords(
    FetchMaintenanceRecords event,
    Emitter<OperationalState> emit,
  ) async {
    emit(OperationalLoading());
    final result = await repository.getMaintenanceRecords(event.assetCode);
    result.fold(
      (failure) => emit(OperationalError(failure.message)),
      (records) => emit(MaintenanceLoaded(records)),
    );
  }

  Future<void> _onAddMaintenanceRecordRequested(
    AddMaintenanceRecordRequested event,
    Emitter<OperationalState> emit,
  ) async {
    emit(OperationalLoading());
    final result = await repository.addMaintenanceRecord(event.record);
    result.fold(
      (failure) => emit(OperationalError(failure.message)),
      (_) => add(FetchMaintenanceRecords(event.record.assetCode)),
    );
  }

  Future<void> _onFetchAuditLogs(
    FetchAuditLogs event,
    Emitter<OperationalState> emit,
  ) async {
    emit(OperationalLoading());
    final result = await repository.getAuditLogs(event.assetId);
    result.fold(
      (failure) => emit(OperationalError(failure.message)),
      (logs) => emit(AuditLogsLoaded(logs)),
    );
  }

  Future<void> _onAddAuditLogRequested(
    AddAuditLogRequested event,
    Emitter<OperationalState> emit,
  ) async {
    emit(OperationalLoading());
    final result = await repository.addAuditLog(event.log);
    result.fold(
      (failure) => emit(OperationalError(failure.message)),
      (_) => add(FetchAuditLogs(event.log.entityId ?? event.log.id)),
    );
  }

  Future<void> _onFetchChangeEstimates(
    FetchChangeEstimates event,
    Emitter<OperationalState> emit,
  ) async {
    emit(OperationalLoading());
    final result = await repository.getChangeEstimates(event.assetId);
    result.fold(
      (failure) => emit(OperationalError(failure.message)),
      (estimates) => emit(ChangeEstimatesLoaded(estimates)),
    );
  }

  Future<void> _onAddChangeEstimateRequested(
    AddChangeEstimateRequested event,
    Emitter<OperationalState> emit,
  ) async {
    emit(OperationalLoading());
    final result = await repository.addChangeEstimate(event.changeEstimate);
    result.fold(
      (failure) => emit(OperationalError(failure.message)),
      (_) => add(FetchChangeEstimates(event.changeEstimate.assetId)),
    );
  }

  Future<void> _onFetchImpairments(
    FetchImpairments event,
    Emitter<OperationalState> emit,
  ) async {
    emit(OperationalLoading());
    final result = await repository.getImpairments(event.assetId);
    result.fold(
      (failure) => emit(OperationalError(failure.message)),
      (impairments) => emit(ImpairmentsLoaded(impairments)),
    );
  }

  Future<void> _onAddImpairmentRequested(
    AddImpairmentRequested event,
    Emitter<OperationalState> emit,
  ) async {
    emit(OperationalLoading());
    final result = await repository.addImpairment(event.impairment);
    result.fold(
      (failure) => emit(OperationalError(failure.message)),
      (_) => add(FetchImpairments(event.impairment.assetId)),
    );
  }

  Future<void> _onFetchUsageLogs(
    FetchUsageLogs event,
    Emitter<OperationalState> emit,
  ) async {
    emit(OperationalLoading());
    final result = await repository.getUsageLogs(event.assetId);
    result.fold(
      (failure) => emit(OperationalError(failure.message)),
      (logs) => emit(UsageLogsLoaded(logs)),
    );
  }

  Future<void> _onAddUsageLogRequested(
    AddUsageLogRequested event,
    Emitter<OperationalState> emit,
  ) async {
    emit(OperationalLoading());
    final result = await repository.addUsageLog(event.log);
    result.fold(
      (failure) => emit(OperationalError(failure.message)),
      (_) => add(FetchUsageLogs(event.log.assetId)),
    );
  }
}
