import 'package:equatable/equatable.dart';

class ImpairmentEntity extends Equatable {
  const ImpairmentEntity({
    required this.id,
    required this.assetId,
    required this.assessmentDate,
    required this.valueInUse,
    required this.fairValueLessCosts,
    required this.carryingAmount,
    required this.recoverableAmount,
    required this.impairmentLoss,
    this.reversalCap,
    this.butForCarryingAmount,
    required this.isReversal,
    required this.organizationId,
    required this.workspaceId,
    this.lastModifiedTimestamp,
  });

  final String id;
  final String assetId;
  final String assessmentDate;
  final double valueInUse;
  final double fairValueLessCosts;
  final double carryingAmount;
  final double recoverableAmount;
  final double impairmentLoss;
  final double? reversalCap;
  final double? butForCarryingAmount;
  final bool isReversal;
  final String organizationId;
  final String workspaceId;
  final int? lastModifiedTimestamp;

  @override
  List<Object?> get props => [
        id,
        assetId,
        assessmentDate,
        valueInUse,
        fairValueLessCosts,
        carryingAmount,
        recoverableAmount,
        impairmentLoss,
        reversalCap,
        butForCarryingAmount,
        isReversal,
        organizationId,
        workspaceId,
        lastModifiedTimestamp,
      ];
}
