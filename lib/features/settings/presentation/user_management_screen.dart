import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:assets_management/core/theme/app_colors.dart';
import 'package:assets_management/core/localization/app_localizations.dart';
import 'package:assets_management/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:assets_management/features/auth/presentation/bloc/auth_state.dart';
import 'package:assets_management/features/auth/domain/entities/user_entity.dart';
import 'package:assets_management/core/rbac/role_permissions.dart';
import '../domain/repositories/organization_repository.dart';
import 'package:assets_management/injection_container.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  final OrganizationRepository _orgRepository = sl<OrganizationRepository>();
  List<UserEntity> _members = [];
  bool _isLoading = true;
  String _orgId = '';

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      _orgId = authState.user.orgId ?? 'default_org';
      final result = await _orgRepository.getWorkspaceMembers(_orgId);
      result.fold(
        (failure) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(failure.message), backgroundColor: AppColors.danger),
            );
            setState(() => _isLoading = false);
          }
        },
        (members) {
          if (mounted) {
            setState(() {
              _members = members;
              _isLoading = false;
            });
          }
        },
      );
    } else {
      setState(() => _isLoading = false);
    }
  }

  // Get permissions list based on role
  List<String> _getPermissionsForRole(String role) {
    switch (role.toLowerCase()) {
      case 'owner':
      case 'ceo':
      case 'admin':
      case 'administrator':
      case 'director':
        return ['Approvals', 'Create Asset', 'Edit Asset', 'Delete Asset', 'Reports', 'Analytics', 'Manage Settings', 'Invite Members'];
      case 'asset manager':
      case 'manager':
        return ['Create Asset', 'Edit Asset', 'Transfers', 'Assignments', 'Maintenance', 'Reports'];
      case 'accountant':
      case 'analyst':
        return ['Depreciation', 'Financial Fields', 'Reports', 'Valuation'];
      case 'technician':
      case 'maintenance':
      case 'engineer':
        return ['QR Verification', 'Maintenance Requests', 'Inspections', 'Status Updates'];
      case 'auditor':
        return ['Read Assets', 'Reports', 'Analytics', 'Audit Logs', 'QR Verification'];
      case 'viewer':
      case 'guest':
        return ['Read-only Access'];
      default:
        return ['Read-only Access'];
    }
  }

  void _showInviteDialog() {
    final formKey = GlobalKey<FormState>();
    final emailController = TextEditingController();
    final firstNameController = TextEditingController();
    final lastNameController = TextEditingController();
    final jobTitleController = TextEditingController();
    String selectedRole = 'Technician';

    final roles = ['Admin', 'Asset Manager', 'Accountant', 'Technician', 'Auditor', 'Viewer'];

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final localizations = AppLocalizations.of(context)!;
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              title: Text(
                localizations.translate('invite_member'),
                style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: firstNameController,
                        decoration: InputDecoration(
                          labelText: localizations.translate('first_name'),
                          filled: true,
                          fillColor: const Color(0xFFF2F4F7),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                        validator: (val) => (val == null || val.trim().isEmpty) ? localizations.translate('first_name_required') : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: lastNameController,
                        decoration: InputDecoration(
                          labelText: localizations.translate('last_name'),
                          filled: true,
                          fillColor: const Color(0xFFF2F4F7),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                        validator: (val) => (val == null || val.trim().isEmpty) ? localizations.translate('last_name_required') : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: localizations.translate('email'),
                          filled: true,
                          fillColor: const Color(0xFFF2F4F7),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) return localizations.translate('email_required_field');
                          final cleanVal = val.replaceAll(RegExp(r'[\u200e\u200f\u200b\u200c\u200d\u00a0\u2007\u202f\s]'), '').trim();
                          if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(cleanVal)) {
                            return localizations.translate('email_invalid_error');
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: jobTitleController,
                        decoration: InputDecoration(
                          labelText: localizations.translate('job_title'),
                          filled: true,
                          fillColor: const Color(0xFFF2F4F7),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                        validator: (val) => (val == null || val.trim().isEmpty) ? localizations.translate('job_title_required') : null,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: selectedRole,
                        decoration: InputDecoration(
                          labelText: localizations.translate('role_label'),
                          filled: true,
                          fillColor: const Color(0xFFF2F4F7),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                        items: roles.map((r) => DropdownMenuItem(value: r, child: Text(localizations.translate('role_${r.replaceAll(' ', '_')}')))).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => selectedRole = val);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(localizations.translate('cancel_button'), style: const TextStyle(color: AppColors.textSecondary)),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (formKey.currentState!.validate()) {
                      final email = emailController.text.replaceAll(RegExp(r'[\u200e\u200f\u200b\u200c\u200d\u00a0\u2007\u202f\s]'), '').trim();
                      final first = firstNameController.text.trim();
                      final last = lastNameController.text.trim();
                      final job = jobTitleController.text.trim();

                      Navigator.of(context).pop();
                      setState(() => _isLoading = true);

                      final inviteResult = await _orgRepository.inviteUser(
                        email: email,
                        firstName: first,
                        lastName: last,
                        jobTitle: job,
                        role: selectedRole,
                        orgId: _orgId,
                        workspaceIds: ['ws_$_orgId'],
                      );

                      inviteResult.fold(
                        (failure) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(localizations.translate('invite_failed').replaceAll('{error}', failure.message)), backgroundColor: AppColors.danger),
                          );
                        },
                        (_) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(localizations.translate('invite_success')), backgroundColor: AppColors.success),
                          );
                          _loadMembers();
                        },
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(localizations.translate('invite_button'), style: const TextStyle(color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final authState = context.read<AuthBloc>().state;
    final isAllowed = authState is Authenticated &&
        RolePermissions.canManageUsers(authState.user.role);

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
          localizations.translate('workspace_members'),
          style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 20),
        ),
        centerTitle: true,
      ),
      floatingActionButton: isAllowed
          ? FloatingActionButton(
              onPressed: _showInviteDialog,
              backgroundColor: AppColors.primary,
              child: const Icon(Icons.person_add_alt_1_rounded, color: Colors.white),
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : _members.isEmpty
              ? Center(child: Text(localizations.translate('no_members_found'), style: const TextStyle(color: AppColors.textSecondary)))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _members.length,
                  itemBuilder: (context, index) {
                    final member = _members[index];
                    final isPending = member.id.startsWith('invite_');
                    final permissions = _getPermissionsForRole(member.role ?? 'Technician');

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFF2F4F7)),
                      ),
                      child: Theme(
                        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          leading: CircleAvatar(
                            radius: 20,
                            backgroundColor: isPending ? const Color(0xFFFFEBEE) : AppColors.primaryLight,
                            backgroundImage: (member.photoUrl != null && member.photoUrl!.isNotEmpty)
                                ? NetworkImage(member.photoUrl!)
                                : null,
                            child: (member.photoUrl == null || member.photoUrl!.isEmpty)
                                ? Icon(
                                    isPending ? Icons.mail_outline : Icons.person_outline,
                                    color: isPending ? AppColors.danger : AppColors.primary,
                                  )
                                : null,
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${member.firstName ?? ''} ${member.lastName ?? ''}',
                                  style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                ),
                              ),
                              if (isPending)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFEBEE),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    localizations.translate('pending_status'),
                                    style: const TextStyle(color: AppColors.danger, fontSize: 11, fontWeight: FontWeight.bold),
                                  ),
                                ),
                            ],
                          ),
                          subtitle: Text(
                            '${member.jobTitle ?? 'User'} • ${localizations.translate('role_${(member.role ?? 'Technician').replaceAll(' ', '_')}')}',
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                          ),
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    '${localizations.translate('email')}: ${member.email}',
                                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    localizations.translate('permissions_label'),
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary, fontSize: 13),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: permissions.map((p) {
                                      return Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF2F4F7),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          localizations.translate('perm_${p.replaceAll(' ', '_')}'),
                                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ],
                              ),
                            )
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
