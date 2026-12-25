import '../../domain/entities/impairment_entity.dart';

class ImpairmentModel extends ImpairmentEntity {
  const ImpairmentModel({
    required super.id,
    required super.assetId,
    required super.assessmentDate,
    required super.valueInUse,
    required super.fairValueLessCosts,
    required super.carryingAmount,
    required super.recoverableAmount,
    required super.impairmentLoss,
    super.reversalCap,
    super.butForCarryingAmount,
    required super.isReversal,
    required super.organizationId,
    required super.workspaceId,
    super.lastModifiedTimestamp,
  });

  factory ImpairmentModel.fromJson(Map<String, dynamic> json) {
    return ImpairmentModel(
      id: json['id'] as String,
      assetId: json['assetId'] as String,
      assessmentDate: json['assessmentDate'] as String,
      valueInUse: (json['valueInUse'] as num).toDouble(),
      fairValueLessCosts: (json['fairValueLessCosts'] as num).toDouble(),
      carryingAmount: (json['carryingAmount'] as num).toDouble(),
      recoverableAmount: (json['recoverableAmount'] as num).toDouble(),
      impairmentLoss: (json['impairmentLoss'] as num).toDouble(),
      reversalCap: json['reversalCap'] != null ? (json['reversalCap'] as num).toDouble() : null,
      butForCarryingAmount: json['butForCarryingAmount'] != null ? (json['butForCarryingAmount'] as num).toDouble() : null,
      isReversal: json['isReversal'] as bool,
      organizationId: json['organizationId'] as String,
      workspaceId: json['workspaceId'] as String,
      lastModifiedTimestamp: json['last_modified_timestamp'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'assetId': assetId,
      'assessmentDate': assessmentDate,
      'valueInUse': valueInUse,
      'fairValueLessCosts': fairValueLessCosts,
      'carryingAmount': carryingAmount,
      'recoverableAmount': recoverableAmount,
      'impairmentLoss': impairmentLoss,
      'reversalCap': reversalCap,
      'butForCarryingAmount': butForCarryingAmount,
      'isReversal': isReversal,
      'organizationId': organizationId,
      'workspaceId': workspaceId,
      'last_modified_timestamp': lastModifiedTimestamp,
    };
  }

  factory ImpairmentModel.fromEntity(ImpairmentEntity entity) {
    return ImpairmentModel(
      id: entity.id,
      assetId: entity.assetId,
      assessmentDate: entity.assessmentDate,
      valueInUse: entity.valueInUse,
      fairValueLessCosts: entity.fairValueLessCosts,
      carryingAmount: entity.carryingAmount,
      recoverableAmount: entity.recoverableAmount,
      impairmentLoss: entity.impairmentLoss,
      reversalCap: entity.reversalCap,
      butForCarryingAmount: entity.butForCarryingAmount,
      isReversal: entity.isReversal,
      organizationId: entity.organizationId,
      workspaceId: entity.workspaceId,
      lastModifiedTimestamp: entity.lastModifiedTimestamp,
    );
  }
}
