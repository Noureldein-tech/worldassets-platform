import 'package:equatable/equatable.dart';

class OrganizationEntity extends Equatable {
  const OrganizationEntity({
    required this.id,
    required this.name,
    required this.industry,
    required this.location,
    required this.email,
    required this.phone,
    required this.logoUrl,
    required this.valuation,
    required this.employeeCount,
    required this.capitalizationThreshold,
    required this.currency,
  });

  final String id;
  final String name;
  final String industry;
  final String location;
  final String email;
  final String phone;
  final String logoUrl;
  final double valuation;
  final int employeeCount; // Calculated dynamically in implementation, but held in domain entity
  final double capitalizationThreshold;
  final String currency;

  OrganizationEntity copyWith({
    String? id,
    String? name,
    String? industry,
    String? location,
    String? email,
    String? phone,
    String? logoUrl,
    double? valuation,
    int? employeeCount,
    double? capitalizationThreshold,
    String? currency,
  }) {
    return OrganizationEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      industry: industry ?? this.industry,
      location: location ?? this.location,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      logoUrl: logoUrl ?? this.logoUrl,
      valuation: valuation ?? this.valuation,
      employeeCount: employeeCount ?? this.employeeCount,
      capitalizationThreshold: capitalizationThreshold ?? this.capitalizationThreshold,
      currency: currency ?? this.currency,
    );
  }

  @override
  List<Object?> get props => [
        id,
        name,
        industry,
        location,
        email,
        phone,
        logoUrl,
        valuation,
        employeeCount,
        capitalizationThreshold,
        currency,
      ];
}
