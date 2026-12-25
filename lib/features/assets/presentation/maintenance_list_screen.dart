import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../domain/entities/asset_entity.dart';
import 'bloc/assets_bloc.dart';
import 'bloc/assets_state.dart';
import 'bloc/operational_bloc.dart';
import 'bloc/operational_event.dart';
import 'bloc/operational_state.dart';
import 'add_maintenance_screen.dart';
import '../../../core/localization/app_localizations.dart';

class MaintenanceListScreen extends StatefulWidget {
  const MaintenanceListScreen({super.key});

  @override
  State<MaintenanceListScreen> createState() => _MaintenanceListScreenState();
}

class _MaintenanceListScreenState extends State<MaintenanceListScreen> {
  String? _selectedAssetCode;

  @override
  void initState() {
    super.initState();
    // Do not trigger fetch on init — wait for an asset to be selected first
  }

  void _triggerFetch() {
    final code = _selectedAssetCode;
    if (code == null || code.isEmpty) return;
    context.read<OperationalBloc>().add(FetchMaintenanceRecords(code));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localizations = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(localizations?.translate('maint_records_title') ?? 'Maintenance Records'),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        onPressed: () async {
          final result = await Navigator.of(context).push<bool>(
            MaterialPageRoute(
              builder: (context) => const AddMaintenanceScreen(),
            ),
          );
          if (result == true) {
            _triggerFetch();
          }
        },
        child: const Icon(Icons.add, color: Colors.white),
      ),
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              // Select asset dropdown
              BlocBuilder<AssetsBloc, AssetsState>(
                builder: (context, state) {
                  List<AssetEntity> assetsList = [];
                  if (state is AssetsLoaded) {
                    assetsList = state.assets;
                  }
                  if (_selectedAssetCode == null && assetsList.isNotEmpty) {
                    _selectedAssetCode = assetsList.first.assetCode;
                    _triggerFetch();
                  }

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _selectedAssetCode,
                      decoration: InputDecoration(
                        labelText: localizations?.translate('select_asset_maint') ?? 'Select Asset to View Maintenance Logs',
                        labelStyle: const TextStyle(color: AppColors.primary),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.primary),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
                      onChanged: (val) {
                        setState(() => _selectedAssetCode = val);
                        _triggerFetch();
                      },
                    ),
                  );
                },
              ),
              const Divider(height: 1),
              // Maintenance logs list
              Expanded(
                child: BlocBuilder<OperationalBloc, OperationalState>(
                  builder: (context, state) {
                    if (state is OperationalLoading) {
                      return const Center(child: CircularProgressIndicator());
                    } else if (state is OperationalError) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            (localizations?.translate('error_prefix') ?? 'Error: {error}')
                                .replaceFirst('{error}', state.message),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      );
                    } else if (state is MaintenanceLoaded) {
                      final records = state.records;
                      if (records.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.build_circle_outlined, size: 64, color: AppColors.textMuted),
                              const SizedBox(height: 12),
                              Text(
                                localizations?.translate('no_maint_logs_recorded') ?? 'No maintenance logs recorded for this asset.',
                                style: const TextStyle(color: AppColors.textSecondary),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        );
                      }
                      return ListView.separated(
                        padding: const EdgeInsets.only(top: 16, bottom: 24),
                        itemCount: records.length,
                        separatorBuilder: (context, index) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final record = records[index];
                          return Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        (localizations?.translate('cost_format') ?? 'Cost: {cost}')
                                            .replaceFirst('{cost}', CurrencyFormatter.format(record.cost)),
                                        style: theme.textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.primary,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      record.maintenanceDate,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  record.details,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                      color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  (localizations?.translate('tech_format') ?? 'Technician: {tech}')
                                      .replaceFirst('{tech}', record.technicianId),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppColors.textSecondary,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    }
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          localizations?.translate('select_asset_prompt') ?? 'Select an asset to view maintenance logs.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 15),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
    );
  }
}
