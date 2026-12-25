import '../../domain/entities/change_estimate_entity.dart';

class ChangeEstimateModel extends ChangeEstimateEntity {
  const ChangeEstimateModel({
    required super.id,
    required super.assetId,
    required super.changeDate,
    required super.oldUsefulLifeYears,
    required super.newUsefulLifeYears,
    required super.oldSalvageValue,
    required super.newSalvageValue,
    required super.rationale,
    required super.organizationId,
    required super.workspaceId,
    super.lastModifiedTimestamp,
  });

  factory ChangeEstimateModel.fromJson(Map<String, dynamic> json) {
    return ChangeEstimateModel(
      id: json['id'] as String,
      assetId: json['assetId'] as String,
      changeDate: json['changeDate'] as String,
      oldUsefulLifeYears: json['oldUsefulLifeYears'] as int,
      newUsefulLifeYears: json['newUsefulLifeYears'] as int,
      oldSalvageValue: (json['oldSalvageValue'] as num).toDouble(),
      newSalvageValue: (json['newSalvageValue'] as num).toDouble(),
      rationale: json['rationale'] as String,
      organizationId: json['organizationId'] as String,
      workspaceId: json['workspaceId'] as String,
      lastModifiedTimestamp: json['last_modified_timestamp'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'assetId': assetId,
      'changeDate': changeDate,
      'oldUsefulLifeYears': oldUsefulLifeYears,
      'newUsefulLifeYears': newUsefulLifeYears,
      'oldSalvageValue': oldSalvageValue,
      'newSalvageValue': newSalvageValue,
      'rationale': rationale,
      'organizationId': organizationId,
      'workspaceId': workspaceId,
      'last_modified_timestamp': lastModifiedTimestamp,
    };
  }

  factory ChangeEstimateModel.fromEntity(ChangeEstimateEntity entity) {
    return ChangeEstimateModel(
      id: entity.id,
      assetId: entity.assetId,
      changeDate: entity.changeDate,
      oldUsefulLifeYears: entity.oldUsefulLifeYears,
      newUsefulLifeYears: entity.newUsefulLifeYears,
      oldSalvageValue: entity.oldSalvageValue,
      newSalvageValue: entity.newSalvageValue,
      rationale: entity.rationale,
      organizationId: entity.organizationId,
      workspaceId: entity.workspaceId,
      lastModifiedTimestamp: entity.lastModifiedTimestamp,
    );
  }
}
