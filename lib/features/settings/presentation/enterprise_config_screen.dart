import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive/hive.dart';
import 'package:assets_management/core/theme/app_colors.dart';
import 'package:assets_management/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:assets_management/features/auth/presentation/bloc/auth_state.dart';
import 'package:assets_management/core/rbac/role_permissions.dart';
import 'package:assets_management/core/localization/app_localizations.dart';

class EnterpriseConfigScreen extends StatefulWidget {
  const EnterpriseConfigScreen({super.key});

  @override
  State<EnterpriseConfigScreen> createState() => _EnterpriseConfigScreenState();
}

class _EnterpriseConfigScreenState extends State<EnterpriseConfigScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  String _orgId = '';
  String _workspaceId = '';
  bool _canEdit = false;
  bool _isReady = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _resolveIds();
  }

  Future<void> _resolveIds() async {
    final authState = context.read<AuthBloc>().state;
    if (authState is! Authenticated) return;

    final user = authState.user;
    final uid = user.id;
    String orgId = user.orgId ?? 'default_org';
    String workspaceId = 'ws_$orgId';

    try {
      final settingsBox = Hive.box('settings_box');
      final cachedOrg = settingsBox.get('current_user_orgId_$uid') as String?;
      final cachedWs = settingsBox.get('current_user_workspaceId_$uid') as String?;

      if (cachedOrg != null && cachedWs != null) {
        orgId = cachedOrg;
        workspaceId = cachedWs;
      } else {
        final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
        if (doc.exists && doc.data() != null) {
          orgId = doc.data()?['orgId'] as String? ?? orgId;
          final wsIds = doc.data()?['workspaceIds'] as List<dynamic>?;
          if (wsIds != null && wsIds.isNotEmpty) {
            workspaceId = wsIds.first as String;
          }
        }
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _orgId = orgId;
        _workspaceId = workspaceId;
        _canEdit = RolePermissions.canManageUsers(user.role);
        _isReady = true;
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          localizations.translate('enterprise_configuration'),
          style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: const Color(0xFF667085),
          indicator: BoxDecoration(
            color: const Color(0xFFE8EFFF),
            borderRadius: BorderRadius.circular(24),
          ),
          indicatorSize: TabBarIndicatorSize.tab,
          indicatorPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          dividerColor: const Color(0xFFE4E7EC),
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
          tabs: [
            Tab(text: localizations.translate('departments')),
            Tab(text: localizations.translate('cost_centers')),
            Tab(text: localizations.translate('locations')),
          ],
        ),
      ),
      body: !_isReady
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : TabBarView(
              controller: _tabController,
              children: [
                _DepartmentsTab(orgId: _orgId, workspaceId: _workspaceId, canEdit: _canEdit),
                _CostCentersTab(orgId: _orgId, workspaceId: _workspaceId, canEdit: _canEdit),
                _LocationsTab(orgId: _orgId, workspaceId: _workspaceId, canEdit: _canEdit),
              ],
            ),
    );
  }
}

// ─── DEPARTMENTS ─────────────────────────────────────────────────────────────

class _DepartmentsTab extends StatefulWidget {
  final String orgId;
  final String workspaceId;
  final bool canEdit;

  const _DepartmentsTab({
    required this.orgId,
    required this.workspaceId,
    required this.canEdit,
  });

  @override
  State<_DepartmentsTab> createState() => _DepartmentsTabState();
}

class _DepartmentsTabState extends State<_DepartmentsTab> {
  final _firestore = FirebaseFirestore.instance;
  List<Map<String, dynamic>> _departments = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final snap = await _firestore
          .collection('departments')
          .where('organizationId', isEqualTo: widget.orgId)
          .where('workspaceId', isEqualTo: widget.workspaceId)
          .get();
      if (mounted) {
        setState(() {
          _departments = snap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showAddEditDialog({Map<String, dynamic>? existing}) {
    final localizations = AppLocalizations.of(context)!;
    final codeCtrl = TextEditingController(text: existing?['code'] ?? '');
    final nameCtrl = TextEditingController(text: existing?['name'] ?? '');
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          existing == null ? localizations.translate('add_department') : localizations.translate('edit_department'),
          style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary),
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _inputField(controller: codeCtrl, label: localizations.translate('dept_code_label'), validator: (v) => (v == null || v.trim().isEmpty) ? localizations.translate('required_field') : null),
              const SizedBox(height: 12),
              _inputField(controller: nameCtrl, label: localizations.translate('dept_name_label'), validator: (v) => (v == null || v.trim().isEmpty) ? localizations.translate('required_field') : null),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(localizations.translate('cancel_button'), style: const TextStyle(color: AppColors.textSecondary))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            onPressed: () async {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx);
                final data = {
                  'code': codeCtrl.text.trim().toUpperCase(),
                  'name': nameCtrl.text.trim(),
                  'organizationId': widget.orgId,
                  'workspaceId': widget.workspaceId,
                  'createdAt': FieldValue.serverTimestamp(),
                };
                if (existing == null) {
                  await _firestore.collection('departments').add(data);
                } else {
                  await _firestore.collection('departments').doc(existing['id']).update(data);
                }
                await _load();
              }
            },
            child: Text(existing == null ? localizations.translate('add') : localizations.translate('save'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(String id) async {
    final confirm = await _confirmDelete(context);
    if (!confirm) return;
    await _firestore.collection('departments').doc(id).delete();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: widget.canEdit
          ? FloatingActionButton(
              onPressed: _showAddEditDialog,
              backgroundColor: AppColors.primary,
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : _departments.isEmpty
              ? _emptyState(localizations.translate('no_departments_yet'), Icons.business_outlined, localizations)
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _departments.length,
                  itemBuilder: (ctx, i) {
                    final dept = _departments[i];
                    return _EnterpriseItemCard(
                      code: dept['code'] ?? '',
                      name: dept['name'] ?? '',
                      onEdit: widget.canEdit ? () => _showAddEditDialog(existing: dept) : null,
                      onDelete: widget.canEdit ? () => _delete(dept['id']) : null,
                    );
                  },
                ),
    );
  }
}

// ─── COST CENTERS ────────────────────────────────────────────────────────────

class _CostCentersTab extends StatefulWidget {
  final String orgId;
  final String workspaceId;
  final bool canEdit;

  const _CostCentersTab({
    required this.orgId,
    required this.workspaceId,
    required this.canEdit,
  });

  @override
  State<_CostCentersTab> createState() => _CostCentersTabState();
}

class _CostCentersTabState extends State<_CostCentersTab> {
  final _firestore = FirebaseFirestore.instance;
  List<Map<String, dynamic>> _costCenters = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final snap = await _firestore
          .collection('cost_centers')
          .where('organizationId', isEqualTo: widget.orgId)
          .where('workspaceId', isEqualTo: widget.workspaceId)
          .get();
      if (mounted) {
        setState(() {
          _costCenters = snap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showAddEditDialog({Map<String, dynamic>? existing}) {
    final localizations = AppLocalizations.of(context)!;
    final codeCtrl = TextEditingController(text: existing?['code'] ?? '');
    final nameCtrl = TextEditingController(text: existing?['name'] ?? '');
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          existing == null ? localizations.translate('add_cost_center') : localizations.translate('edit_cost_center'),
          style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary),
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _inputField(controller: codeCtrl, label: localizations.translate('cc_code_label'), validator: (v) => (v == null || v.trim().isEmpty) ? localizations.translate('required_field') : null),
              const SizedBox(height: 12),
              _inputField(controller: nameCtrl, label: localizations.translate('cc_name_label'), validator: (v) => (v == null || v.trim().isEmpty) ? localizations.translate('required_field') : null),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(localizations.translate('cancel_button'), style: const TextStyle(color: AppColors.textSecondary))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            onPressed: () async {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx);
                final data = {
                  'code': codeCtrl.text.trim().toUpperCase(),
                  'name': nameCtrl.text.trim(),
                  'organizationId': widget.orgId,
                  'workspaceId': widget.workspaceId,
                  'createdAt': FieldValue.serverTimestamp(),
                };
                if (existing == null) {
                  await _firestore.collection('cost_centers').add(data);
                } else {
                  await _firestore.collection('cost_centers').doc(existing['id']).update(data);
                }
                await _load();
              }
            },
            child: Text(existing == null ? localizations.translate('add') : localizations.translate('save'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(String id) async {
    final confirm = await _confirmDelete(context);
    if (!confirm) return;
    await _firestore.collection('cost_centers').doc(id).delete();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: widget.canEdit
          ? FloatingActionButton(
              onPressed: _showAddEditDialog,
              backgroundColor: AppColors.primary,
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : _costCenters.isEmpty
              ? _emptyState(localizations.translate('no_cost_centers_yet'), Icons.account_tree_outlined, localizations)
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _costCenters.length,
                  itemBuilder: (ctx, i) {
                    final cc = _costCenters[i];
                    return _EnterpriseItemCard(
                      code: cc['code'] ?? '',
                      name: cc['name'] ?? '',
                      onEdit: widget.canEdit ? () => _showAddEditDialog(existing: cc) : null,
                      onDelete: widget.canEdit ? () => _delete(cc['id']) : null,
                    );
                  },
                ),
    );
  }
}

// ─── LOCATIONS ───────────────────────────────────────────────────────────────

class _LocationsTab extends StatefulWidget {
  final String orgId;
  final String workspaceId;
  final bool canEdit;

  const _LocationsTab({
    required this.orgId,
    required this.workspaceId,
    required this.canEdit,
  });

  @override
  State<_LocationsTab> createState() => _LocationsTabState();
}

class _LocationsTabState extends State<_LocationsTab> {
  final _firestore = FirebaseFirestore.instance;
  List<Map<String, dynamic>> _locations = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final snap = await _firestore
          .collection('locations')
          .where('organizationId', isEqualTo: widget.orgId)
          .where('workspaceId', isEqualTo: widget.workspaceId)
          .get();
      if (mounted) {
        setState(() {
          _locations = snap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showAddEditDialog({Map<String, dynamic>? existing}) {
    final localizations = AppLocalizations.of(context)!;
    final nameCtrl = TextEditingController(text: existing?['name'] ?? '');
    final addressCtrl = TextEditingController(text: existing?['resolvedAddress'] ?? '');
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          existing == null ? localizations.translate('add_location_site') : localizations.translate('edit_location'),
          style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary),
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _inputField(
                controller: nameCtrl,
                label: localizations.translate('location_name_label'),
                validator: (v) => (v == null || v.trim().isEmpty) ? localizations.translate('required_field') : null,
              ),
              const SizedBox(height: 12),
              _inputField(
                controller: addressCtrl,
                label: localizations.translate('address_optional_label'),
                validator: null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(localizations.translate('cancel_button'), style: const TextStyle(color: AppColors.textSecondary))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            onPressed: () async {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx);
                final data = {
                  'name': nameCtrl.text.trim(),
                  'resolvedAddress': addressCtrl.text.trim(),
                  'organizationId': widget.orgId,
                  'workspaceId': widget.workspaceId,
                  'latitude': 0.0,
                  'longitude': 0.0,
                  'createdAt': FieldValue.serverTimestamp(),
                };
                if (existing == null) {
                  await _firestore.collection('locations').add(data);
                } else {
                  await _firestore.collection('locations').doc(existing['id']).update(data);
                }
                await _load();
              }
            },
            child: Text(existing == null ? localizations.translate('add') : localizations.translate('save'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(String id) async {
    final confirm = await _confirmDelete(context);
    if (!confirm) return;
    await _firestore.collection('locations').doc(id).delete();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: widget.canEdit
          ? FloatingActionButton(
              onPressed: _showAddEditDialog,
              backgroundColor: AppColors.primary,
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : _locations.isEmpty
              ? _emptyState(localizations.translate('no_locations_yet'), Icons.location_on_outlined, localizations)
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _locations.length,
                  itemBuilder: (ctx, i) {
                    final loc = _locations[i];
                    return _EnterpriseItemCard(
                      code: null,
                      name: loc['name'] ?? '',
                      subtitle: loc['resolvedAddress'] as String?,
                      icon: Icons.location_on_outlined,
                      iconColor: AppColors.warning,
                      onEdit: widget.canEdit ? () => _showAddEditDialog(existing: loc) : null,
                      onDelete: widget.canEdit ? () => _delete(loc['id']) : null,
                    );
                  },
                ),
    );
  }
}

// ─── SHARED HELPERS ──────────────────────────────────────────────────────────

class _EnterpriseItemCard extends StatelessWidget {
  final String? code;
  final String name;
  final String? subtitle;
  final IconData icon;
  final Color iconColor;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _EnterpriseItemCard({
    required this.code,
    required this.name,
    this.subtitle,
    this.icon = Icons.business_outlined,
    this.iconColor = AppColors.primary,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF2F4F7)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: iconColor, size: 22),
        ),
        title: Text(
          code != null ? '$code - $name' : name,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
            fontSize: 15,
          ),
        ),
        subtitle: subtitle != null && subtitle!.isNotEmpty
            ? Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
              )
            : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onEdit != null)
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.primary),
                onPressed: onEdit,
                tooltip: localizations.translate('edit'),
              ),
            if (onDelete != null)
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
                onPressed: onDelete,
                tooltip: localizations.translate('delete'),
              ),
          ],
        ),
      ),
    );
  }
}

Widget _inputField({
  required TextEditingController controller,
  required String label,
  String? Function(String?)? validator,
}) {
  return TextFormField(
    controller: controller,
    decoration: InputDecoration(
      labelText: label,
      filled: true,
      fillColor: const Color(0xFFF2F4F7),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    ),
    validator: validator,
  );
}

Widget _emptyState(String message, IconData icon, AppLocalizations localizations) {
  return Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 72, color: const Color(0xFFD0D5DD)),
        const SizedBox(height: 16),
        Text(
          message,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 15),
        ),
        const SizedBox(height: 8),
        Text(
          localizations.translate('tap_to_add'),
          style: const TextStyle(color: Color(0xFFD0D5DD), fontSize: 13),
        ),
      ],
    ),
  );
}

Future<bool> _confirmDelete(BuildContext context) async {
  final localizations = AppLocalizations.of(context)!;
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(localizations.translate('delete_confirm'), style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
      content: Text(localizations.translate('action_undone_warning'), style: const TextStyle(color: AppColors.textSecondary)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(localizations.translate('cancel_button'), style: const TextStyle(color: AppColors.textSecondary)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(localizations.translate('delete_button'), style: const TextStyle(color: Colors.white)),
        ),
      ],
    ),
  );
  return result ?? false;
}
