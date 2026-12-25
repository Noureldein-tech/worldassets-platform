import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive/hive.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../auth/data/models/user_model.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../auth/presentation/bloc/auth_state.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_responsive.dart';
import '../../../core/rbac/role_permissions.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/widgets/app_navigation_drawer.dart';
import '../domain/entities/asset_entity.dart';
import '../domain/entities/change_estimate_entity.dart';
import '../domain/entities/impairment_entity.dart';
import '../domain/entities/usage_log_entity.dart';
import '../domain/entities/audit_log_entity.dart';
import '../data/models/change_estimate_model.dart';
import '../data/models/impairment_model.dart';
import '../data/models/usage_log_model.dart';
import '../domain/utils/depreciation_engine.dart';
import 'bloc/assets_bloc.dart';
import 'bloc/assets_event.dart';
import 'bloc/assets_state.dart';
import 'bloc/operational_bloc.dart';
import 'bloc/operational_event.dart';
import 'depreciation_schedule_screen.dart';
import 'asset_registration_screen.dart';
import '../../../app/routes/app_routes.dart';

class AssetDetailScreen extends StatefulWidget {
  const AssetDetailScreen({super.key, required this.asset});

  final AssetEntity asset;

  @override
  State<AssetDetailScreen> createState() => _AssetDetailScreenState();
}

class _AssetDetailScreenState extends State<AssetDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late AssetEntity _currentAsset;
  bool _isUpdating = false;

  List<ChangeEstimateEntity> _changeEstimates = [];
  List<ImpairmentEntity> _impairments = [];
  List<UsageLogEntity> _usageLogs = [];

  @override
  void initState() {
    super.initState();
    final authState = context.read<AuthBloc>().state;
    String userRole = '';
    if (authState is Authenticated) {
      userRole = authState.user.role?.toLowerCase() ?? '';
    }
    final canViewFinancials = RolePermissions.canViewFinancials(userRole);
    final length = canViewFinancials ? 4 : 3;
    _tabController = TabController(length: length, vsync: this);
    _currentAsset = widget.asset;
    _loadAccountingData();
  }

  void _loadAccountingData() {
    final settingsBox = Hive.box('settings_box');
    final user = FirebaseAuth.instance.currentUser;
    final orgId = user != null 
        ? (settingsBox.get('current_user_orgId_${user.uid}') as String? ?? 'org_${user.uid}') 
        : 'default_org';
    final workspaceId = user != null 
        ? (settingsBox.get('current_user_workspaceId_${user.uid}') as String? ?? 'ws_${user.uid}') 
        : 'default_workspace';

    try {
      final changeBox = Hive.box('change_estimates_box');
      if (changeBox.isOpen) {
        final records = changeBox.values.toList();
        _changeEstimates = records.map((e) {
          final map = Map<String, dynamic>.from(e as Map);
          return ChangeEstimateModel.fromJson(map);
        }).where((e) => e.assetId == _currentAsset.id && e.organizationId == orgId && e.workspaceId == workspaceId).toList();
      }
    } catch (_) {}

    try {
      final impBox = Hive.box('impairments_box');
      if (impBox.isOpen) {
        final records = impBox.values.toList();
        _impairments = records.map((e) {
          final map = Map<String, dynamic>.from(e as Map);
          return ImpairmentModel.fromJson(map);
        }).where((e) => e.assetId == _currentAsset.id && e.organizationId == orgId && e.workspaceId == workspaceId).toList();
      }
    } catch (_) {}

    try {
      final usageBox = Hive.box('usage_logs_box');
      if (usageBox.isOpen) {
        final records = usageBox.values.toList();
        _usageLogs = records.map((e) {
          final map = Map<String, dynamic>.from(e as Map);
          return UsageLogModel.fromJson(map);
        }).where((e) => e.assetId == _currentAsset.id && e.organizationId == orgId && e.workspaceId == workspaceId).toList();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _updateStatus(String newStatus) {
    final updatedAsset = AssetEntity(
      id: _currentAsset.id,
      assetCode: _currentAsset.assetCode,
      name: _currentAsset.name,
      category: _currentAsset.category,
      categoryId: _currentAsset.categoryId,
      cost: _currentAsset.cost,
      salvageValue: _currentAsset.salvageValue,
      acquiredAt: _currentAsset.acquiredAt,
      inServiceDate: _currentAsset.inServiceDate,
      usefulLifeYears: _currentAsset.usefulLifeYears,
      depreciationMethod: _currentAsset.depreciationMethod,
      locationId: _currentAsset.locationId,
      status: newStatus,
      parentAssetId: _currentAsset.parentAssetId,
      organizationId: _currentAsset.organizationId,
      workspaceId: _currentAsset.workspaceId,
      lifetimeUnits: _currentAsset.lifetimeUnits,
      usageType: _currentAsset.usageType,
      currency: _currentAsset.currency,
      departmentId: _currentAsset.departmentId,
      costCenterId: _currentAsset.costCenterId,
      stakeholderUserId: _currentAsset.stakeholderUserId,
      latitude: _currentAsset.latitude,
      longitude: _currentAsset.longitude,
      resolvedAddress: _currentAsset.resolvedAddress,
      primaryPhotoUrl: _currentAsset.primaryPhotoUrl,
      photoUrls: _currentAsset.photoUrls,
      lastVerifiedDate: _currentAsset.lastVerifiedDate,
      ghostFlag: _currentAsset.ghostFlag,
      qrIdentifier: _currentAsset.qrIdentifier,
    );

    setState(() {
      _currentAsset = updatedAsset;
      _isUpdating = true;
    });

    context.read<AssetsBloc>().add(AddAssetRequested(updatedAsset));
  }

  void _deleteAsset() {
    setState(() => _isUpdating = true);
    context.read<AssetsBloc>().add(DeleteAssetRequested(_currentAsset.id));
  }

  void _editAsset() async {
    final updated = await Navigator.of(context).push<AssetEntity?>(
      MaterialPageRoute(
        builder: (context) => AssetRegistrationScreen(assetToEdit: _currentAsset),
      ),
    );
    if (updated != null && mounted) {
      setState(() {
        _currentAsset = updated;
      });
      _loadAccountingData();
    }
  }

  bool _canEditAsset() {
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      final role = authState.user.role?.toLowerCase() ?? '';
      return RolePermissions.canEditAssets(role);
    }
    return false;
  }

  bool _canDeleteAsset() {
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      final role = authState.user.role?.toLowerCase() ?? '';
      return RolePermissions.canDeleteAssets(role);
    }
    return false;
  }

  bool _canViewFinancials() {
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      final role = authState.user.role?.toLowerCase() ?? '';
      return RolePermissions.canViewFinancials(role);
    }
    return false;
  }

  bool _canEditStakeholder() {
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      final role = authState.user.role?.toLowerCase() ?? '';
      return RolePermissions.canEditAssets(role);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.read<AuthBloc>().state;
    String userRole = '';
    if (authState is Authenticated) {
      userRole = authState.user.role?.toLowerCase() ?? '';
    }
    final canViewFinancials = _canViewFinancials();
    final canEditStakeholder = _canEditStakeholder();

    return BlocListener<AssetsBloc, AssetsState>(
      listener: (context, state) {
        if (_isUpdating) {
          if (state is AssetsLoaded) {
            setState(() => _isUpdating = false);
            final stillExists = state.assets.any((e) => e.id == _currentAsset.id);
            if (!stillExists) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Asset deleted successfully!')),
              );
              Navigator.of(context).pop();
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Asset status updated!')),
              );
              setState(() {
                _currentAsset = state.assets.firstWhere((e) => e.id == _currentAsset.id);
              });
            }
          } else if (state is AssetsError) {
            setState(() => _isUpdating = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Error: ${state.message}')),
            );
          }
        }
      },
      child: Scaffold(
        drawer: const AppNavigationDrawer(),
        appBar: AppBar(
          actions: [
            if (_canEditAsset())
              IconButton(
                icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
                tooltip: 'Edit Asset',
                onPressed: _editAsset,
              ),
            Builder(
              builder: (ctx) {
                final authState = ctx.watch<AuthBloc>().state;
                final photoUrl = authState is Authenticated
                    ? authState.user.photoUrl
                    : null;
                return Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: GestureDetector(
                    onTap: () => Navigator.of(ctx).pushNamed(AppRoutes.settings),
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: const Color(0xFFECEFF1),
                      backgroundImage: (photoUrl != null && photoUrl.isNotEmpty)
                          ? NetworkImage(photoUrl)
                          : null,
                      child: (photoUrl == null || photoUrl.isEmpty)
                          ? const Icon(Icons.person, color: AppColors.secondary, size: 18)
                          : null,
                    ),
                  ),
                );
              },
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: AppColors.primary),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: AppResponsive.of(context).maxContentWidth),
            child: Column(
              children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      _currentAsset.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        fontSize: 20,
                      ),
                    ),
                  ),
                  if (_canDeleteAsset())
                    IconButton(
                      icon: const Icon(Icons.delete_rounded),
                      onPressed: _deleteAsset,
                      color: AppColors.danger,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorSize: TabBarIndicatorSize.label,
              indicator: const UnderlineTabIndicator(
                borderSide: BorderSide(width: 2.0, color: AppColors.primary),
              ),
              dividerColor: Colors.transparent,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              labelPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 14,
              ),
              tabs: [
                const Tab(text: 'Asset details'),
                const Tab(text: 'Stakeholder details'),
                const Tab(text: 'Documents'),
                if (canViewFinancials) const Tab(text: 'Valuation & Schedules'),
              ],
            ),
            const Divider(height: 1),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _AssetDetailsTab(
                    asset: _currentAsset,
                    onStatusChanged: _updateStatus,
                    userRole: userRole,
                  ),
                  _StakeholderDetailsTab(
                    asset: _currentAsset,
                    onAssetUpdated: (updated) {
                      setState(() {
                        _currentAsset = updated;
                        _isUpdating = true;
                      });
                      context.read<AssetsBloc>().add(AddAssetRequested(updated));
                    },
                    canEditStakeholder: canEditStakeholder,
                  ),
                  const _DocumentsTab(),
                  if (canViewFinancials)
                    _ValuationTab(
                      asset: _currentAsset,
                      changeEstimates: _changeEstimates,
                      impairments: _impairments,
                      usageLogs: _usageLogs,
                      onRefresh: () {
                        setState(() {
                          _loadAccountingData();
                        });
                      },
                      onStatusChanged: _updateStatus,
                    ),
                ],
              ),
            ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AssetDetailsTab extends StatelessWidget {
  const _AssetDetailsTab({
    required this.asset,
    required this.onStatusChanged,
    required this.userRole,
  });

  final AssetEntity asset;
  final ValueChanged<String> onStatusChanged;
  final String userRole;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final transitions = <String>[];
    final role = userRole.toLowerCase();
    final isAuthorized =
        RolePermissions.canEditAssets(role) ||
        RolePermissions.canManageMaintenance(role);

    if (isAuthorized) {
      if (asset.status == 'Draft') {
        transitions.add('Active');
      } else if (asset.status == 'Active') {
        transitions.add('Under Maintenance');
        if (role != 'technician') {
          transitions.add('Impaired');
        }
      } else if (asset.status == 'Under Maintenance') {
        transitions.add('Active');
        if (role != 'technician') {
          transitions.add('Impaired');
        }
      } else if (asset.status == 'Impaired') {
        if (role != 'technician') {
          transitions.addAll(['Active', 'Disposed']);
        }
      }
    }

    final statusColor = asset.status == 'Disposed'
        ? AppColors.danger
        : asset.status == 'Under Maintenance'
        ? AppColors.warning
        : asset.status == 'Impaired'
        ? Colors.deepPurple
        : AppColors.success;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _DetailRow(label: 'Name', value: asset.name, theme: theme),
          const SizedBox(height: 20),
          _DetailRow(label: 'Code', value: asset.assetCode, theme: theme),
          const SizedBox(height: 20),
          _DetailRow(label: 'Category', value: asset.category, theme: theme),
          const SizedBox(height: 20),
          _DetailRow(
            label: 'Cost/Value',
            value: asset.formatCurrency(asset.cost),
            theme: theme,
          ),
          const SizedBox(height: 20),
          _DetailRow(
            label: 'Salvage Value',
            value: asset.formatCurrency(asset.salvageValue),
            theme: theme,
          ),
          const SizedBox(height: 20),
          _DetailRow(
            label: 'Acquired Date',
            value: asset.acquiredAt,
            theme: theme,
          ),
          const SizedBox(height: 20),
          _DetailRow(
            label: 'In Service Date',
            value: asset.inServiceDate,
            theme: theme,
          ),
          const SizedBox(height: 20),
          _DetailRow(
            label: 'Useful Life',
            value: '${asset.usefulLifeYears} years',
            theme: theme,
          ),
          const SizedBox(height: 20),
          _DetailRow(
            label: 'Depreciation Method',
            value: asset.depreciationMethod,
            theme: theme,
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Status',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                asset.status,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: statusColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          if (transitions.isNotEmpty) ...[
            const SizedBox(height: 28),
            const Divider(),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Lifecycle Transitions',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: transitions.map((nextStatus) {
                Color btnColor = AppColors.primary;
                if (nextStatus == 'Disposed') btnColor = AppColors.danger;
                if (nextStatus == 'Under Maintenance') btnColor = AppColors.warning;
                if (nextStatus == 'Impaired') btnColor = Colors.deepPurple;
                if (nextStatus == 'Active') btnColor = AppColors.success;

                return ElevatedButton(
                  onPressed: () => onStatusChanged(nextStatus),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: btnColor.withValues(alpha: 0.12),
                    foregroundColor: btnColor,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: btnColor.withValues(alpha: 0.3)),
                    ),
                  ),
                  child: Text(nextStatus),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _StakeholderDetailsTab extends StatefulWidget {
  final AssetEntity asset;
  final ValueChanged<AssetEntity> onAssetUpdated;
  final bool canEditStakeholder;

  const _StakeholderDetailsTab({
    required this.asset,
    required this.onAssetUpdated,
    required this.canEditStakeholder,
  });

  @override
  State<_StakeholderDetailsTab> createState() => _StakeholderDetailsTabState();
}

class _StakeholderDetailsTabState extends State<_StakeholderDetailsTab> {
  UserModel? _stakeholder;
  bool _isLoading = false;
  List<UserModel> _workspaceUsers = [];
  bool _isLoadingUsers = false;

  @override
  void initState() {
    super.initState();
    _loadStakeholder();
    _loadWorkspaceUsers();
  }

  @override
  void didUpdateWidget(covariant _StakeholderDetailsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.asset.stakeholderUserId != oldWidget.asset.stakeholderUserId) {
      _loadStakeholder();
    }
  }

  Future<void> _loadStakeholder() async {
    final uid = widget.asset.stakeholderUserId;
    if (uid == null) {
      setState(() {
        _stakeholder = null;
        _isLoading = false;
      });
      return;
    }
    setState(() => _isLoading = true);
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      if (doc.exists && doc.data() != null) {
        setState(() {
          _stakeholder = UserModel.fromJson(doc.data()!);
          _isLoading = false;
        });
      } else {
        setState(() {
          _stakeholder = null;
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _loadWorkspaceUsers() async {
    setState(() => _isLoadingUsers = true);
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        DocumentSnapshot<Map<String, dynamic>>? userDoc;
        try {
          userDoc = await FirebaseFirestore.instance.collection('users').doc(currentUser.uid).get();
        } catch (_) {
          try {
            userDoc = await FirebaseFirestore.instance.collection('users').doc(currentUser.uid).get(const GetOptions(source: Source.cache));
          } catch (_) {}
        }
        if (userDoc != null && userDoc.exists && userDoc.data() != null) {
          final orgId = userDoc.data()?['orgId'] as String?;
          if (orgId != null) {
            QuerySnapshot<Map<String, dynamic>>? query;
            try {
              query = await FirebaseFirestore.instance
                  .collection('users')
                  .where('orgId', isEqualTo: orgId)
                  .get();
            } catch (_) {
              try {
                query = await FirebaseFirestore.instance
                    .collection('users')
                    .where('orgId', isEqualTo: orgId)
                    .get(const GetOptions(source: Source.cache));
              } catch (_) {}
            }

            if (query != null) {
              final nonNullQuery = query;
              final assetWorkspaceId = widget.asset.workspaceId;
              final filteredUsers = nonNullQuery.docs
                  .map((doc) => UserModel.fromJson(doc.data()))
                  .where((userModel) {
                    final docData = nonNullQuery.docs.firstWhere((d) => d.id == userModel.id).data();
                    final wIds = docData['workspaceIds'] as List<dynamic>?;
                    return wIds == null || wIds.contains(assetWorkspaceId);
                  })
                  .toList();

              setState(() {
                _workspaceUsers = filteredUsers;
                _isLoadingUsers = false;
              });
              return;
            }
          }
        }
      }
      setState(() => _isLoadingUsers = false);
    } catch (e) {
      setState(() => _isLoadingUsers = false);
    }
  }

  void _showAssignStakeholderDialog() {
    String? selectedUid = widget.asset.stakeholderUserId;
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              scrollable: true,
              title: Text(widget.asset.stakeholderUserId == null ? 'Assign Stakeholder' : 'Edit Stakeholder'),
              content: _isLoadingUsers
                  ? const SizedBox(
                      height: 100,
                      child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                    )
                  : DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: selectedUid,
                      hint: const Text('Select Stakeholder'),
                      items: _workspaceUsers.map((u) {
                        return DropdownMenuItem(
                          value: u.id,
                          child: Text(
                            '${u.email} (${u.role ?? "User"})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        setDialogState(() {
                          selectedUid = val;
                        });
                      },
                    ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _saveStakeholder(selectedUid);
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _saveStakeholder(String? stakeholderUserId) {
    final updated = AssetEntity(
      id: widget.asset.id,
      assetCode: widget.asset.assetCode,
      name: widget.asset.name,
      category: widget.asset.category,
      categoryId: widget.asset.categoryId,
      cost: widget.asset.cost,
      salvageValue: widget.asset.salvageValue,
      acquiredAt: widget.asset.acquiredAt,
      inServiceDate: widget.asset.inServiceDate,
      usefulLifeYears: widget.asset.usefulLifeYears,
      depreciationMethod: widget.asset.depreciationMethod,
      locationId: widget.asset.locationId,
      status: widget.asset.status,
      parentAssetId: widget.asset.parentAssetId,
      organizationId: widget.asset.organizationId,
      workspaceId: widget.asset.workspaceId,
      lifetimeUnits: widget.asset.lifetimeUnits,
      usageType: widget.asset.usageType,
      currency: widget.asset.currency,
      departmentId: widget.asset.departmentId,
      costCenterId: widget.asset.costCenterId,
      stakeholderUserId: stakeholderUserId,
      latitude: widget.asset.latitude,
      longitude: widget.asset.longitude,
      resolvedAddress: widget.asset.resolvedAddress,
      primaryPhotoUrl: widget.asset.primaryPhotoUrl,
      photoUrls: widget.asset.photoUrls,
      lastVerifiedDate: widget.asset.lastVerifiedDate,
      ghostFlag: widget.asset.ghostFlag,
      qrIdentifier: widget.asset.qrIdentifier,
    );

    widget.onAssetUpdated(updated);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    if (_stakeholder == null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.person_add_alt_1_outlined,
                  size: 64,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'No stakeholder assigned',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Assign a stakeholder to manage ownership and responsibility for this asset.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 24),
              if (widget.canEditStakeholder)
                ElevatedButton.icon(
                  onPressed: _showAssignStakeholderDialog,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Assign Stakeholder'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    elevation: 0,
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _DetailRow(
            label: 'Email',
            value: _stakeholder!.email,
            theme: theme,
          ),
          const SizedBox(height: 20),
          _DetailRow(
            label: 'Role',
            value: _stakeholder!.role ?? 'User',
            theme: theme,
          ),
          if (widget.canEditStakeholder) ...[
            const SizedBox(height: 36),
            ElevatedButton.icon(
              onPressed: _showAssignStakeholderDialog,
              icon: const Icon(Icons.edit_rounded),
              label: const Text('Edit Stakeholder'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                elevation: 0,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DocumentsTab extends StatelessWidget {
  const _DocumentsTab();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _DocumentItem(name: 'Sanguine apparel proposal docx.', theme: theme),
        const SizedBox(height: 16),
        _DocumentItem(name: 'Sanguine apparel copyright pdf.', theme: theme),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    required this.theme,
  });

  final String label;
  final String value;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _DocumentItem extends StatelessWidget {
  const _DocumentItem({required this.name, required this.theme});

  final String name;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              name,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.download_rounded),
            color: AppColors.primary,
            onPressed: () {},
          ),
        ],
      ),
    );
  }
}

class _ValuationTab extends StatefulWidget {
  final AssetEntity asset;
  final List<ChangeEstimateEntity> changeEstimates;
  final List<ImpairmentEntity> impairments;
  final List<UsageLogEntity> usageLogs;
  final VoidCallback onRefresh;
  final ValueChanged<String> onStatusChanged;

  const _ValuationTab({
    required this.asset,
    required this.changeEstimates,
    required this.impairments,
    required this.usageLogs,
    required this.onRefresh,
    required this.onStatusChanged,
  });

  @override
  State<_ValuationTab> createState() => _ValuationTabState();
}

class _ValuationTabState extends State<_ValuationTab> {
  final _usageValueController = TextEditingController();
  final _usageTypeController = TextEditingController(text: 'RUNNING_HOURS');
  final _newLifeController = TextEditingController();
  final _newSalvageController = TextEditingController();
  final _rationaleController = TextEditingController();

  final _viuController = TextEditingController();
  final _fvlcController = TextEditingController();

  final _proceedsController = TextEditingController();
  final _disposalCostController = TextEditingController();

  @override
  void dispose() {
    _usageValueController.dispose();
    _usageTypeController.dispose();
    _newLifeController.dispose();
    _newSalvageController.dispose();
    _rationaleController.dispose();
    _viuController.dispose();
    _fvlcController.dispose();
    _proceedsController.dispose();
    _disposalCostController.dispose();
    super.dispose();
  }

  String _formatCurrency(double value) {
    return widget.asset.formatCurrency(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final threshold = Hive.box('settings_box').get('capitalization_threshold', defaultValue: 5000.0) as double;

    // Run Depreciation Engine calculation
    final schedule = DepreciationEngine.calculateSchedule(
      asset: widget.asset,
      changeEstimates: widget.changeEstimates,
      impairments: widget.impairments,
      usageLogs: widget.usageLogs,
      capitalizationThreshold: threshold,
    );

    double accDep = 0.0;
    double nbv = widget.asset.cost;

    if (schedule.isNotEmpty) {
      final lastLog = schedule.last;
      accDep = lastLog.accumulatedDepreciation;
      nbv = lastLog.netBookValue;
    }

    final isCap = DepreciationEngine.isCapitalized(widget.asset.cost, threshold) && widget.asset.status != 'Expensed';
    final capStatusText = isCap ? 'Capitalized Asset' : 'Expensed immediately (< $threshold)';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Financial Carrying Values',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                _DetailRow(
                  label: 'Capitalization status',
                  value: capStatusText,
                  theme: theme,
                ),
                const SizedBox(height: 12),
                _DetailRow(
                  label: 'Asset Original Cost',
                  value: _formatCurrency(widget.asset.cost),
                  theme: theme,
                ),
                const SizedBox(height: 12),
                _DetailRow(
                  label: 'Depreciation Method',
                  value: widget.asset.depreciationMethod,
                  theme: theme,
                ),
                if (widget.asset.depreciationMethod == 'Units of Production') ...[
                  const SizedBox(height: 12),
                  _DetailRow(
                    label: 'Required Usage Metric',
                    value: widget.asset.usageType ?? 'PRODUCTION_UNITS',
                    theme: theme,
                  ),
                  const SizedBox(height: 12),
                  _DetailRow(
                    label: 'Total Lifetime Capacity',
                    value: '${widget.asset.lifetimeUnits?.toStringAsFixed(0) ?? "100,000"} units',
                    theme: theme,
                  ),
                ],
                const SizedBox(height: 12),
                if (widget.asset.status == 'Expensed') ...[
                  _DetailRow(
                    label: 'Expensed Amount',
                    value: _formatCurrency(widget.asset.cost),
                    theme: theme,
                  ),
                ] else ...[
                  _DetailRow(
                    label: 'Accumulated Depreciation',
                    value: _formatCurrency(accDep),
                    theme: theme,
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Net Book Value (NBV)',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      _formatCurrency(nbv),
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: widget.asset.status == 'Expensed' ? null : () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => DepreciationScheduleScreen(
                    asset: widget.asset,
                    changeEstimates: widget.changeEstimates,
                    impairments: widget.impairments,
                    usageLogs: widget.usageLogs,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.table_chart_outlined),
            label: Text(
              widget.asset.status == 'Expensed'
                  ? 'Depreciation Schedule (N/A - Expensed)'
                  : 'View Monthly Depreciation Schedule',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary.withValues(alpha: widget.asset.status == 'Expensed' ? 0.05 : 0.1),
              foregroundColor: widget.asset.status == 'Expensed' ? AppColors.textSecondary : AppColors.primary,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: AppColors.primary.withValues(alpha: widget.asset.status == 'Expensed' ? 0.1 : 0.2)),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Accounting Valuations',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final actions = <Widget>[
                if (widget.asset.depreciationMethod == 'Units of Production')
                  _ActionCard(
                    label: 'Log Operational Usage',
                    icon: Icons.speed_rounded,
                    color: AppColors.secondary,
                    onTap: _showRecordUsageDialog,
                  ),
                _ActionCard(
                  label: 'Change Estimate',
                  icon: Icons.edit_calendar_rounded,
                  color: Colors.blue,
                  onTap: _showChangeEstimateDialog,
                ),
                _ActionCard(
                  label: 'Impairment Test',
                  icon: Icons.trending_down_rounded,
                  color: Colors.orange,
                  onTap: _showImpairmentDialog,
                ),
                if (widget.asset.status != 'Disposed')
                  _ActionCard(
                    label: 'Dispose Asset',
                    icon: Icons.delete_forever_rounded,
                    color: AppColors.danger,
                    onTap: _showDisposalDialog,
                  ),
              ];
              final textScale = MediaQuery.textScalerOf(context).scale(1.0);
              final isNarrowOrScaled = constraints.maxWidth < 360 || textScale > 1.3;
              final itemWidth = isNarrowOrScaled 
                  ? constraints.maxWidth 
                  : (constraints.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: actions.map((card) => SizedBox(
                  width: itemWidth,
                  child: card,
                )).toList(),
              );
            },
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  void _showRecordUsageDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Record Operational Usage'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _usageValueController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                hintText: 'Usage quantity (e.g. 150 hours)',
                labelText: 'Usage Value',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: widget.asset.usageType ?? 'RUNNING_HOURS',
              items: const [
                DropdownMenuItem(value: 'RUNNING_HOURS', child: Text('Running Hours')),
                DropdownMenuItem(value: 'PRODUCTION_UNITS', child: Text('Production Units')),
                DropdownMenuItem(value: 'METER_READINGS', child: Text('Meter Readings')),
              ],
              onChanged: (val) {
                if (val != null) _usageTypeController.text = val;
              },
              decoration: const InputDecoration(labelText: 'Metric type'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              final val = double.tryParse(_usageValueController.text) ?? 0.0;
              if (val <= 0.0) return;
              Navigator.pop(context);
              _addUsageLogRecord(val);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _addUsageLogRecord(double value) {
    final now = DateTime.now();
    final dateStr = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
    final type = widget.asset.usageType ?? _usageTypeController.text;

    final log = UsageLogEntity(
      id: now.millisecondsSinceEpoch.toString(),
      assetId: widget.asset.id,
      readingDate: dateStr,
      value: value,
      type: type,
      recordedBy: 'Accountant',
      organizationId: widget.asset.organizationId,
      workspaceId: widget.asset.workspaceId,
    );

    context.read<OperationalBloc>().add(AddUsageLogRequested(log));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Operational usage log recorded!')),
    );
    Future.delayed(const Duration(milliseconds: 300), () {
      widget.onRefresh();
    });
  }

  void _showChangeEstimateDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Prospective Change in Estimate'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _newLifeController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                hintText: 'e.g. 5',
                labelText: 'New Useful Life (Years)',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _newSalvageController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                hintText: 'e.g. 2000',
                labelText: 'New Salvage Value (${CurrencyFormatter.activeCurrency})',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _rationaleController,
              decoration: const InputDecoration(
                hintText: 'Reason for update',
                labelText: 'Rationale',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              final newLife = int.tryParse(_newLifeController.text) ?? widget.asset.usefulLifeYears;
              final newSalvage = double.tryParse(_newSalvageController.text) ?? widget.asset.salvageValue;
              if (newSalvage >= widget.asset.cost) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('New salvage value must be less than the asset cost')),
                );
                return;
              }
              final rational = _rationaleController.text.trim();
              Navigator.pop(context);
              _addChangeEstimateRecord(newLife, newSalvage, rational);
            },
            child: const Text('Approve'),
          ),
        ],
      ),
    );
  }

  void _addChangeEstimateRecord(int newLife, double newSalvage, String rationale) {
    final now = DateTime.now();
    final dateStr = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';

    final change = ChangeEstimateEntity(
      id: now.millisecondsSinceEpoch.toString(),
      assetId: widget.asset.id,
      changeDate: dateStr,
      oldUsefulLifeYears: widget.asset.usefulLifeYears,
      newUsefulLifeYears: newLife,
      oldSalvageValue: widget.asset.salvageValue,
      newSalvageValue: newSalvage,
      rationale: rationale.isEmpty ? 'Annual prospective estimate review' : rationale,
      organizationId: widget.asset.organizationId,
      workspaceId: widget.asset.workspaceId,
    );

    context.read<OperationalBloc>().add(AddChangeEstimateRequested(change));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Change in estimate recorded prospectively!')),
    );
    Future.delayed(const Duration(milliseconds: 300), () {
      widget.onRefresh();
    });
  }

  void _showImpairmentDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Asset Impairment Assessment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _viuController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                hintText: 'e.g. 18000',
                labelText: 'Value in Use (${CurrencyFormatter.activeCurrency})',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _fvlcController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                hintText: 'e.g. 17500',
                labelText: 'Fair Value less Cost (${CurrencyFormatter.activeCurrency})',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              final viu = double.tryParse(_viuController.text) ?? 0.0;
              final fvlc = double.tryParse(_fvlcController.text) ?? 0.0;
              Navigator.pop(context);
              _addImpairmentRecord(viu, fvlc);
            },
            child: const Text('Record impairment'),
          ),
        ],
      ),
    );
  }

  void _addImpairmentRecord(double valueInUse, double fairValueLessCosts) {
    final now = DateTime.now();
    final dateStr = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
    final threshold = Hive.box('settings_box').get('capitalization_threshold', defaultValue: 5000.0) as double;

    // Calculate current Carrying value
    final schedule = DepreciationEngine.calculateSchedule(
      asset: widget.asset,
      changeEstimates: widget.changeEstimates,
      impairments: widget.impairments,
      usageLogs: widget.usageLogs,
      capitalizationThreshold: threshold,
    );

    double carryingAmt = widget.asset.cost;
    if (schedule.isNotEmpty) {
      carryingAmt = schedule.last.netBookValue;
    }

    final recoverableAmt = math.max(valueInUse, fairValueLessCosts);
    final isReversal = recoverableAmt > carryingAmt;
    double loss = 0.0;
    double? reversalCap;
    double? butForCarryingAmt;

    if (isReversal) {
      // Reversal cap is But-for carrying amount (carrying amount with zero impairment)
      final butForSchedule = DepreciationEngine.calculateSchedule(
        asset: widget.asset,
        changeEstimates: widget.changeEstimates,
        impairments: const [],
        usageLogs: widget.usageLogs,
        capitalizationThreshold: threshold,
      );
      if (butForSchedule.isNotEmpty) {
        butForCarryingAmt = butForSchedule.last.netBookValue;
      } else {
        butForCarryingAmt = widget.asset.cost;
      }
      reversalCap = (butForCarryingAmt - carryingAmt).clamp(0.0, double.infinity);
    } else {
      loss = (carryingAmt - recoverableAmt).clamp(0.0, double.infinity);
    }

    final impairment = ImpairmentEntity(
      id: now.millisecondsSinceEpoch.toString(),
      assetId: widget.asset.id,
      assessmentDate: dateStr,
      valueInUse: valueInUse,
      fairValueLessCosts: fairValueLessCosts,
      carryingAmount: carryingAmt,
      recoverableAmount: recoverableAmt,
      impairmentLoss: loss,
      isReversal: isReversal,
      reversalCap: reversalCap,
      butForCarryingAmount: butForCarryingAmt,
      organizationId: widget.asset.organizationId,
      workspaceId: widget.asset.workspaceId,
    );

    context.read<OperationalBloc>().add(AddImpairmentRequested(impairment));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isReversal
            ? 'Impairment reversal posted (Capped at But-For carrying amount)!'
            : 'Impairment loss of ${CurrencyFormatter.activeCurrency} ${loss.toStringAsFixed(0)} recorded!'),
      ),
    );
    Future.delayed(const Duration(milliseconds: 300), () {
      widget.onRefresh();
    });
  }

  void _showDisposalDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Asset Disposal Retirement'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _proceedsController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                hintText: 'e.g. 12000',
                labelText: 'Retirement Proceeds (${CurrencyFormatter.activeCurrency})',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _disposalCostController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                hintText: 'e.g. 500',
                labelText: 'Disposal Costs (${CurrencyFormatter.activeCurrency})',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              final proceeds = double.tryParse(_proceedsController.text) ?? 0.0;
              final cost = double.tryParse(_disposalCostController.text) ?? 0.0;
              Navigator.pop(context);
              _disposeAsset(proceeds, cost);
            },
            child: const Text('Approve Retirement'),
          ),
        ],
      ),
    );
  }

  void _disposeAsset(double proceeds, double disposalCost) {
    final threshold = Hive.box('settings_box').get('capitalization_threshold', defaultValue: 5000.0) as double;

    // Calculate carrying NBV
    final schedule = DepreciationEngine.calculateSchedule(
      asset: widget.asset,
      changeEstimates: widget.changeEstimates,
      impairments: widget.impairments,
      usageLogs: widget.usageLogs,
      capitalizationThreshold: threshold,
    );

    double currentNBV = widget.asset.cost;
    if (schedule.isNotEmpty) {
      currentNBV = schedule.last.netBookValue;
    }

    final gainLoss = proceeds - (currentNBV + disposalCost);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Disposal Gain / Loss Statement'),
        content: Text(
          'Proceeding will retire the asset. Calculated disposal summary:\n\n'
          'Net Book Value: ${_formatCurrency(currentNBV)}\n'
          'Disposal Proceeds: ${_formatCurrency(proceeds)}\n'
          'Disposal Costs: ${_formatCurrency(disposalCost)}\n\n'
          '${gainLoss >= 0 ? "Gain on Disposal" : "Loss on Disposal"}: ${_formatCurrency(gainLoss.abs())}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              
              // Post Audit Log for retirement activity
              final now = DateTime.now();
              final auditLog = AuditLogEntity(
                id: now.millisecondsSinceEpoch.toString(),
                userId: FirebaseAuth.instance.currentUser?.uid ?? 'system',
                action: 'ASSET_DISPOSAL',
                timestamp: now.millisecondsSinceEpoch,
                details: 'Asset retired & written off: ${widget.asset.name}. ${gainLoss >= 0 ? "Gain" : "Loss"}: ${_formatCurrency(gainLoss.abs())}',
                entityId: widget.asset.id,
                entityType: 'Asset',
                oldValues: {'status': widget.asset.status},
                newValues: {'status': 'Disposed'},
                organizationId: widget.asset.organizationId,
                workspaceId: widget.asset.workspaceId,
              );
              context.read<OperationalBloc>().add(AddAuditLogRequested(auditLog));

              widget.onStatusChanged('Disposed');
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Asset disposed and retired!')),
              );
            },
            child: const Text('Confirm Disposal'),
          ),
        ],
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionCard({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF101828),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
