import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:dartz/dartz.dart';
import 'package:assets_management/core/error/failures.dart';
import 'package:assets_management/features/assets/domain/entities/asset_entity.dart';
import 'package:assets_management/features/assets/domain/repositories/assets_repository.dart';
import 'package:assets_management/features/assets/presentation/bloc/assets_bloc.dart';
import 'package:assets_management/features/assets/presentation/bloc/assets_event.dart';
import 'package:assets_management/features/assets/presentation/bloc/assets_state.dart';

class MockAssetsRepository extends Mock implements AssetsRepository {}

void main() {
  late AssetsBloc bloc;
  late MockAssetsRepository mockRepository;

  final tAsset = AssetEntity(
    id: '1',
    assetCode: 'AST-01',
    name: 'Conveyor',
    category: 'Machinery',
    categoryId: 'machinery',
    cost: 50000,
    salvageValue: 5000,
    acquiredAt: '12/12/2022',
    inServiceDate: '12/12/2022',
    usefulLifeYears: 5,
    depreciationMethod: 'Straight-line',
    status: 'Active',
    organizationId: 'org_1',
    workspaceId: 'ws_1',
  );

  setUp(() {
    mockRepository = MockAssetsRepository();
    bloc = AssetsBloc(repository: mockRepository);
  });

  tearDown(() {
    bloc.close();
  });

  test('initial state should be AssetsInitial', () {
    expect(bloc.state, equals(AssetsInitial()));
  });

  blocTest<AssetsBloc, AssetsState>(
    'FetchAssets should emit [AssetsLoading, AssetsLoaded] when success',
    build: () {
      when(() => mockRepository.getAssets()).thenAnswer((_) async => Right([tAsset]));
      return bloc;
    },
    act: (bloc) => bloc.add(FetchAssets()),
    expect: () => [
      AssetsLoading(),
      AssetsLoaded([tAsset]),
    ],
  );

  blocTest<AssetsBloc, AssetsState>(
    'FetchAssets should emit [AssetsLoading, AssetsError] when failure',
    build: () {
      when(() => mockRepository.getAssets()).thenAnswer((_) async => const Left(ServerFailure('server error')));
      return bloc;
    },
    act: (bloc) => bloc.add(FetchAssets()),
    expect: () => [
      AssetsLoading(),
      const AssetsError('server error'),
    ],
  );

  blocTest<AssetsBloc, AssetsState>(
    'AddAssetRequested should emit [AssetsLoading] and then FetchAssets on success',
    build: () {
      when(() => mockRepository.addAsset(tAsset)).thenAnswer((_) async => const Right(null));
      when(() => mockRepository.getAssets()).thenAnswer((_) async => Right([tAsset]));
      return bloc;
    },
    act: (bloc) => bloc.add(AddAssetRequested(tAsset)),
    expect: () => [
      AssetsLoading(),
      AssetsLoaded([tAsset]),
    ],
  );

  blocTest<AssetsBloc, AssetsState>(
    'ResetAssets should emit [AssetsInitial]',
    build: () => bloc,
    seed: () => AssetsLoaded([tAsset]),
    act: (bloc) => bloc.add(ResetAssets()),
    expect: () => [
      AssetsInitial(),
    ],
  );
}
