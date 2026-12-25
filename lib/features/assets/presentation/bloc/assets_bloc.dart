import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/asset_entity.dart';
import '../../domain/repositories/assets_repository.dart';
import 'assets_event.dart';
import 'assets_state.dart';

class AssetsBloc extends Bloc<AssetsEvent, AssetsState> {
  final AssetsRepository repository;

  AssetsBloc({required this.repository}) : super(AssetsInitial()) {
    on<FetchAssets>(_onFetchAssets);
    on<AddAssetRequested>(_onAddAssetRequested);
    on<DeleteAssetRequested>(_onDeleteAssetRequested);
    on<ResetAssets>((event, emit) => emit(AssetsInitial()));
  }

  Future<void> _onFetchAssets(
    FetchAssets event,
    Emitter<AssetsState> emit,
  ) async {
    emit(AssetsLoading());
    final result = await repository.getAssets();
    result.fold(
      (failure) => emit(AssetsError(failure.message)),
      (assets) => emit(AssetsLoaded(assets)),
    );
  }

  Future<void> _onAddAssetRequested(
    AddAssetRequested event,
    Emitter<AssetsState> emit,
  ) async {
    // Optimistically update the UI immediately so the new/edited asset
    // is visible right away, without wiping local state.
    final currentAssets = state is AssetsLoaded
        ? List<AssetEntity>.from((state as AssetsLoaded).assets)
        : <AssetEntity>[];

    // Add or replace the asset in the current in-memory list
    final existingIndex =
        currentAssets.indexWhere((a) => a.id == event.asset.id);
    if (existingIndex >= 0) {
      currentAssets[existingIndex] = event.asset;
    } else {
      currentAssets.insert(0, event.asset);
    }
    emit(AssetsLoaded(currentAssets));

    // Persist + sync in background; re-fetch from source of truth afterward
    final result = await repository.addAsset(event.asset);
    result.fold(
      (failure) {
        // On failure revert to a fresh fetch so the UI is consistent
        add(FetchAssets());
      },
      (_) {
        // On success re-fetch so asset codes and remote IDs are up-to-date
        add(FetchAssets());
      },
    );
  }

  Future<void> _onDeleteAssetRequested(
    DeleteAssetRequested event,
    Emitter<AssetsState> emit,
  ) async {
    emit(AssetsLoading());
    final result = await repository.deleteAsset(event.id);
    result.fold(
      (failure) => emit(AssetsError(failure.message)),
      (_) => add(FetchAssets()),
    );
  }
}
