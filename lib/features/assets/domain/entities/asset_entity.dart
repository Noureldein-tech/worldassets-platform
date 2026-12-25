import '../../../../core/utils/currency_formatter.dart';
import 'package:equatable/equatable.dart';

class AssetEntity extends Equatable {
  const AssetEntity({
    required this.id,
    required this.assetCode,
    required this.name,
    required this.category,
    required this.categoryId,
    required this.cost,
    required this.salvageValue,
    required this.acquiredAt,
    required this.inServiceDate,
    required this.usefulLifeYears,
    required this.depreciationMethod,
    this.locationId,
    required this.status,
    this.parentAssetId,
    required this.organizationId,
    required this.workspaceId,
    this.lastModifiedTimestamp,
    this.lifetimeUnits,
    this.usageType,
    this.currency = 'EGP',
    this.departmentId,
    this.costCenterId,
    this.stakeholderUserId,
    this.latitude,
    this.longitude,
    this.resolvedAddress,
    this.primaryPhotoUrl,
    this.photoUrls,
    this.lastVerifiedDate,
    this.ghostFlag = false,
    this.qrIdentifier,
  });

  final String id;
  final String assetCode;
  final String name;
  final String category;
  final String categoryId;
  final double cost;
  final double salvageValue;
  final String acquiredAt;
  final String inServiceDate;
  final int usefulLifeYears;
  final String depreciationMethod;
  final String? locationId;
  final String status;
  final String? parentAssetId;
  final String organizationId;
  final String workspaceId;
  final int? lastModifiedTimestamp;
  final double? lifetimeUnits;
  final String? usageType;
  final String currency;
  final String? departmentId;
  final String? costCenterId;
  final String? stakeholderUserId;
  final double? latitude;
  final double? longitude;
  final String? resolvedAddress;
  final String? primaryPhotoUrl;
  final List<String>? photoUrls;
  final String? lastVerifiedDate;
  final bool ghostFlag;
  final String? qrIdentifier;

  String formatCurrency(double value, {int decimals = 0}) {
    return CurrencyFormatter.format(value, decimals: decimals);
  }

  @override
  List<Object?> get props => [
        id,
        assetCode,
        name,
        category,
        categoryId,
        cost,
        salvageValue,
        acquiredAt,
        inServiceDate,
        usefulLifeYears,
        depreciationMethod,
        locationId,
        status,
        parentAssetId,
        organizationId,
        workspaceId,
        lastModifiedTimestamp,
        lifetimeUnits,
        usageType,
        currency,
        departmentId,
        costCenterId,
        stakeholderUserId,
        latitude,
        longitude,
        resolvedAddress,
        primaryPhotoUrl,
        photoUrls,
        lastVerifiedDate,
        ghostFlag,
        qrIdentifier,
      ];
}
