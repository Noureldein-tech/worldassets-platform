class RolePermissions {
  const RolePermissions._();

  static String normalize(String? role) => (role ?? '').trim().toLowerCase();

  static bool isOwnerOrAdmin(String? role) {
    final r = normalize(role);
    return r == 'owner' ||
        r == 'ceo' ||
        r == 'admin' ||
        r == 'administrator' ||
        r == 'director';
  }

  static bool isAssetManager(String? role) {
    final r = normalize(role);
    return r == 'manager' || r == 'asset manager';
  }

  static bool isAccountant(String? role) {
    final r = normalize(role);
    return r == 'accountant' || r == 'analyst';
  }

  static bool isTechnician(String? role) {
    final r = normalize(role);
    return r == 'technician' || r == 'maintenance' || r == 'engineer';
  }

  static bool isAuditor(String? role) => normalize(role) == 'auditor';

  static bool isViewer(String? role) {
    final r = normalize(role);
    return r == 'viewer' || r == 'guest';
  }

  static bool canViewAnalytics(String? role) =>
      isOwnerOrAdmin(role) ||
      isAssetManager(role) ||
      isAccountant(role) ||
      isAuditor(role);

  static bool canViewReports(String? role) => canViewAnalytics(role);

  static bool canRegisterAssets(String? role) =>
      isOwnerOrAdmin(role) || isAssetManager(role);

  static bool canEditAssets(String? role) =>
      isOwnerOrAdmin(role) || isAssetManager(role);

  static bool canDeleteAssets(String? role) => isOwnerOrAdmin(role);

  static bool canViewFinancials(String? role) =>
      isOwnerOrAdmin(role) || isAssetManager(role) || isAccountant(role);

  static bool canManageMaintenance(String? role) =>
      isOwnerOrAdmin(role) || isAssetManager(role) || isTechnician(role);

  static bool canVerifyQr(String? role) =>
      isOwnerOrAdmin(role) ||
      isAssetManager(role) ||
      isTechnician(role) ||
      isAuditor(role);

  static bool canManageUsers(String? role) => isOwnerOrAdmin(role);

  static bool canManageSettings(String? role) => isOwnerOrAdmin(role);
}
