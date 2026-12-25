import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:dartz/dartz.dart';
import 'package:assets_management/core/error/failures.dart';
import 'package:assets_management/features/assets/domain/entities/maintenance_entity.dart';
import 'package:assets_management/features/assets/domain/entities/audit_log_entity.dart';
import 'package:assets_management/features/assets/domain/repositories/assets_repository.dart';
import 'package:assets_management/features/assets/presentation/bloc/operational_bloc.dart';
import 'package:assets_management/features/assets/presentation/bloc/operational_event.dart';
import 'package:assets_management/features/assets/presentation/bloc/operational_state.dart';

class MockAssetsRepository extends Mock implements AssetsRepository {}

void main() {
  late OperationalBloc bloc;
  late MockAssetsRepository mockRepository;

  const tMaintenanceRecord = MaintenanceEntity(
    id: 'm1',
    assetCode: 'AST-01',
    maintenanceDate: '12/12/2022',
    technicianId: 'tech_1',
    cost: 150.0,
    details: 'Replaced belt',
    organizationId: 'org_1',
    workspaceId: 'ws_1',
  );

  const tAuditLog = AuditLogEntity(
    id: 'a1',
    userId: 'user_1',
    action: 'TEST_ACTION',
    timestamp: 1234567,
    details: 'Testing details',
    entityId: '1',
    organizationId: 'org_1',
    workspaceId: 'ws_1',
  );

  setUp(() {
    mockRepository = MockAssetsRepository();
    bloc = OperationalBloc(repository: mockRepository);
  });

  tearDown(() {
    bloc.close();
  });

  test('initial state should be OperationalInitial', () {
    expect(bloc.state, equals(OperationalInitial()));
  });

  group('FetchMaintenanceRecords', () {
    blocTest<OperationalBloc, OperationalState>(
      'should emit [OperationalLoading, MaintenanceLoaded] on repository success',
      build: () {
        when(() => mockRepository.getMaintenanceRecords('AST-01'))
            .thenAnswer((_) async => const Right([tMaintenanceRecord]));
        return bloc;
      },
      act: (bloc) => bloc.add(const FetchMaintenanceRecords('AST-01')),
      expect: () => [
        OperationalLoading(),
        const MaintenanceLoaded([tMaintenanceRecord]),
      ],
    );

    blocTest<OperationalBloc, OperationalState>(
      'should emit [OperationalLoading, OperationalError] on repository failure',
      build: () {
        when(() => mockRepository.getMaintenanceRecords('AST-01'))
            .thenAnswer((_) async => const Left(ServerFailure('error')));
        return bloc;
      },
      act: (bloc) => bloc.add(const FetchMaintenanceRecords('AST-01')),
      expect: () => [
        OperationalLoading(),
        const OperationalError('error'),
      ],
    );
  });

  group('AddMaintenanceRecordRequested', () {
    blocTest<OperationalBloc, OperationalState>(
      'should emit [OperationalLoading] and load maintenance logs on success',
      build: () {
        when(() => mockRepository.addMaintenanceRecord(tMaintenanceRecord))
            .thenAnswer((_) async => const Right(null));
        when(() => mockRepository.getMaintenanceRecords('AST-01'))
            .thenAnswer((_) async => const Right([tMaintenanceRecord]));
        return bloc;
      },
      act: (bloc) => bloc.add(const AddMaintenanceRecordRequested(tMaintenanceRecord)),
      expect: () => [
        OperationalLoading(),
        const MaintenanceLoaded([tMaintenanceRecord]),
      ],
    );
  });

  group('FetchAuditLogs', () {
    blocTest<OperationalBloc, OperationalState>(
      'should emit [OperationalLoading, AuditLogsLoaded] on repository success',
      build: () {
        when(() => mockRepository.getAuditLogs('1'))
            .thenAnswer((_) async => const Right([tAuditLog]));
        return bloc;
      },
      act: (bloc) => bloc.add(const FetchAuditLogs('1')),
      expect: () => [
        OperationalLoading(),
        const AuditLogsLoaded([tAuditLog]),
      ],
    );
  });

  group('AddAuditLogRequested', () {
    blocTest<OperationalBloc, OperationalState>(
      'should emit [OperationalLoading] and load audit logs on success',
      build: () {
        when(() => mockRepository.addAuditLog(tAuditLog))
            .thenAnswer((_) async => const Right(null));
        when(() => mockRepository.getAuditLogs('1'))
            .thenAnswer((_) async => const Right([tAuditLog]));
        return bloc;
      },
      act: (bloc) => bloc.add(const AddAuditLogRequested(tAuditLog)),
      expect: () => [
        OperationalLoading(),
        const AuditLogsLoaded([tAuditLog]),
      ],
    );
  });

  group('ResetOperational', () {
    blocTest<OperationalBloc, OperationalState>(
      'should emit [OperationalInitial]',
      build: () => bloc,
      seed: () => const AuditLogsLoaded([tAuditLog]),
      act: (bloc) => bloc.add(ResetOperational()),
      expect: () => [
        OperationalInitial(),
      ],
    );
  });
}
