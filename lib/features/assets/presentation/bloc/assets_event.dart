import 'package:equatable/equatable.dart';
import '../../domain/entities/asset_entity.dart';

abstract class AssetsEvent extends Equatable {
  const AssetsEvent();

  @override
  List<Object?> get props => [];
}

class FetchAssets extends AssetsEvent {}

class AddAssetRequested extends AssetsEvent {
  final AssetEntity asset;

  const AddAssetRequested(this.asset);

  @override
  List<Object?> get props => [asset];
}

class DeleteAssetRequested extends AssetsEvent {
  final String id;

  const DeleteAssetRequested(this.id);

  @override
  List<Object?> get props => [id];
}

class ResetAssets extends AssetsEvent {}
