import 'package:equatable/equatable.dart';

class ChangeEstimateEntity extends Equatable {
  const ChangeEstimateEntity({
    required this.id,
    required this.assetId,
    required this.changeDate,
    required this.oldUsefulLifeYears,
    required this.newUsefulLifeYears,
    required this.oldSalvageValue,
    required this.newSalvageValue,
    required this.rationale,
    required this.organizationId,
    required this.workspaceId,
    this.lastModifiedTimestamp,
  });

  final String id;
  final String assetId;
  final String changeDate;
  final int oldUsefulLifeYears;
  final int newUsefulLifeYears;
  final double oldSalvageValue;
  final double newSalvageValue;
  final String rationale;
  final String organizationId;
  final String workspaceId;
  final int? lastModifiedTimestamp;

  @override
  List<Object?> get props => [
        id,
        assetId,
        changeDate,
        oldUsefulLifeYears,
        newUsefulLifeYears,
        oldSalvageValue,
        newSalvageValue,
        rationale,
        organizationId,
        workspaceId,
        lastModifiedTimestamp,
      ];
}
