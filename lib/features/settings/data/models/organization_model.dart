import '../../domain/entities/organization_entity.dart';

class OrganizationModel extends OrganizationEntity {
  const OrganizationModel({
    required super.id,
    required super.name,
    required super.industry,
    required super.location,
    required super.email,
    required super.phone,
    required super.logoUrl,
    required super.valuation,
    required super.employeeCount,
    required super.capitalizationThreshold,
    required super.currency,
  });

  factory OrganizationModel.fromJson(Map<String, dynamic> json) {
    return OrganizationModel(
      id: json['id'] as String? ?? json['orgId'] as String? ?? '',
      name: json['name'] as String? ?? '',
      industry: json['industry'] as String? ?? '',
      location: json['location'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      logoUrl: json['logoUrl'] as String? ?? '',
      valuation: (json['valuation'] as num?)?.toDouble() ?? 0.0,
      employeeCount: (json['employeeCount'] as num?)?.toInt() ?? 0,
      capitalizationThreshold: (json['capitalizationThreshold'] as num?)?.toDouble() ?? 5000.0,
      currency: json['currency'] as String? ?? 'EGP',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'industry': industry,
      'location': location,
      'email': email,
      'phone': phone,
      'logoUrl': logoUrl,
      'valuation': valuation,
      'employeeCount': employeeCount,
      'capitalizationThreshold': capitalizationThreshold,
      'currency': currency,
    };
  }

  static OrganizationModel fromEntity(OrganizationEntity entity) {
    return OrganizationModel(
      id: entity.id,
      name: entity.name,
      industry: entity.industry,
      location: entity.location,
      email: entity.email,
      phone: entity.phone,
      logoUrl: entity.logoUrl,
      valuation: entity.valuation,
      employeeCount: entity.employeeCount,
      capitalizationThreshold: entity.capitalizationThreshold,
      currency: entity.currency,
    );
  }
}
