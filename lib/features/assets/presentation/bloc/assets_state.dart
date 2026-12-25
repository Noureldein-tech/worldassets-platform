import 'package:equatable/equatable.dart';
import '../../domain/entities/asset_entity.dart';

abstract class AssetsState extends Equatable {
  const AssetsState();

  @override
  List<Object?> get props => [];
}

class AssetsInitial extends AssetsState {}

class AssetsLoading extends AssetsState {}

class AssetsLoaded extends AssetsState {
  final List<AssetEntity> assets;

  const AssetsLoaded(this.assets);

  @override
  List<Object?> get props => [assets];
}

class AssetsError extends AssetsState {
  final String message;

  const AssetsError(this.message);

  @override
  List<Object?> get props => [message];
}
