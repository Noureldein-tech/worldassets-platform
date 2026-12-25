import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../auth/presentation/bloc/auth_state.dart';
import '../domain/entities/maintenance_entity.dart';
import '../domain/entities/asset_entity.dart';
import 'bloc/assets_bloc.dart';
import 'bloc/assets_state.dart';
import 'bloc/operational_bloc.dart';
import 'bloc/operational_event.dart';
import 'bloc/operational_state.dart';
import '../../../core/localization/app_localizations.dart';

class AddMaintenanceScreen extends StatefulWidget {
  const AddMaintenanceScreen({super.key});

  @override
  State<AddMaintenanceScreen> createState() => _AddMaintenanceScreenState();
}

class _AddMaintenanceScreenState extends State<AddMaintenanceScreen> {
  final _detailsController = TextEditingController();
  final _costController = TextEditingController();
  final _technicianController = TextEditingController(text: 'Tech Operator');
  String? _selectedAssetCode;
  DateTime _selectedDate = DateTime.now();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _detailsController.dispose();
    _costController.dispose();
    _technicianController.dispose();
    super.dispose();
  }

  void _submit() {
    final localizations = AppLocalizations.of(context);
    final details = _detailsController.text.trim();
    final cost = double.tryParse(_costController.text.trim()) ?? 0.0;
    final technician = _technicianController.text.trim();

    if (_selectedAssetCode == null) {
      _showSnackBar(localizations?.translate('val_select_asset') ?? 'Please select an asset.');
      return;
    }
    if (details.isEmpty) {
      _showSnackBar(localizations?.translate('val_enter_maint_details') ?? 'Please enter maintenance details.');
      return;
    }
    if (cost <= 0) {
      _showSnackBar(localizations?.translate('val_enter_valid_maint_cost') ?? 'Please enter a valid cost.');
      return;
    }

    final authState = context.read<AuthBloc>().state;
    String orgId = 'default_org';
    String workspaceId = 'default_workspace';
    if (authState is Authenticated) {
      orgId = authState.user.orgId ?? 'default_org';
    }

    final assetsState = context.read<AssetsBloc>().state;
    if (assetsState is AssetsLoaded) {
      final matching = assetsState.assets.where((e) => e.assetCode == _selectedAssetCode).firstOrNull;
      if (matching != null) {
        orgId = matching.organizationId;
        workspaceId = matching.workspaceId;
      }
    }

    final record = MaintenanceEntity(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      assetCode: _selectedAssetCode!,
      maintenanceDate: '${_selectedDate.day.toString().padLeft(2, '0')}/${_selectedDate.month.toString().padLeft(2, '0')}/${_selectedDate.year}',
      technicianId: technician,
      cost: cost,
      details: details,
      organizationId: orgId,
      workspaceId: workspaceId,
    );

    setState(() => _isSubmitting = true);
    context.read<OperationalBloc>().add(AddMaintenanceRecordRequested(record));
  }

  void _showSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final assetsState = context.read<AssetsBloc>().state;
    String currency = 'EGP';
    if (assetsState is AssetsLoaded) {
      final matching = assetsState.assets.where((e) => e.assetCode == _selectedAssetCode).firstOrNull;
      if (matching != null) {
        currency = matching.currency;
      }
    }

    return BlocListener<OperationalBloc, OperationalState>(
      listener: (context, state) {
        if (_isSubmitting) {
          if (state is MaintenanceLoaded) {
            setState(() => _isSubmitting = false);
            _showSnackBar(localizations?.translate('maint_logged_success') ?? 'Maintenance logged successfully!');
            Navigator.of(context).pop(true);
          } else if (state is OperationalError) {
            setState(() => _isSubmitting = false);
            _showSnackBar(
              (localizations?.translate('error_prefix') ?? 'Error: {error}')
                  .replaceFirst('{error}', state.message),
            );
          }
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text(localizations?.translate('add_maint_log_title') ?? 'Add Maintenance Log'),
        ),
        body: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            MediaQuery.sizeOf(context).width < 360 ? 16 : 24,
            24,
            MediaQuery.sizeOf(context).width < 360 ? 16 : 24,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Dropdown for Asset
              BlocBuilder<AssetsBloc, AssetsState>(
                builder: (context, state) {
                  List<AssetEntity> assetsList = [];
                  if (state is AssetsLoaded) {
                    assetsList = state.assets;
                  }
                  if (_selectedAssetCode == null && assetsList.isNotEmpty) {
                    _selectedAssetCode = assetsList.first.assetCode;
                  }

                  return DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _selectedAssetCode,
                    decoration: InputDecoration(
                      labelText: localizations?.translate('asset_label') ?? 'Asset',
                      labelStyle: const TextStyle(color: AppColors.primary),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.primary),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                    items: assetsList.map((asset) {
                      return DropdownMenuItem(
                        value: asset.assetCode,
                        child: Text(
                          '${asset.name} (${asset.assetCode})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: (val) => setState(() => _selectedAssetCode = val),
                  );
                },
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _costController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: (localizations?.translate('maint_cost_currency') ?? 'Maintenance Cost ({currency})')
                      .replaceFirst('{currency}', currency),
                  labelStyle: const TextStyle(color: AppColors.primary),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.primary),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _technicianController,
                decoration: InputDecoration(
                  labelText: localizations?.translate('tech_operator_name') ?? 'Technician / Operator Name',
                  labelStyle: const TextStyle(color: AppColors.primary),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.primary),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              // Date picker field
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    setState(() => _selectedDate = picked);
                  }
                },
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: localizations?.translate('maint_date_label') ?? 'Maintenance Date',
                    suffixIcon: const Icon(Icons.calendar_today_rounded, color: AppColors.primary),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.primary),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                  ),
                  child: Text('${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}'),
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _detailsController,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: localizations?.translate('maint_details_desc') ?? 'Maintenance Details / Issue Description',
                  labelStyle: const TextStyle(color: AppColors.primary),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.primary),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
              ),
              const SizedBox(height: 36),
              ElevatedButton(
                onPressed: _isSubmitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isSubmitting
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(
                        localizations?.translate('log_maint_record_btn') ?? 'Log Maintenance Record',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
