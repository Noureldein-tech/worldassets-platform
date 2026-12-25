import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/rbac/role_permissions.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../auth/presentation/bloc/auth_state.dart';
import '../domain/entities/asset_entity.dart';
import 'bloc/assets_bloc.dart';
import 'bloc/assets_event.dart';
import 'bloc/assets_state.dart';
import 'asset_registration_screen.dart';

class CategoryAssetsScreen extends StatelessWidget {
  final String categoryName;

  const CategoryAssetsScreen({super.key, required this.categoryName});

  String _getTranslatedCategory(String name, AppLocalizations? localizations) {
    final key = 'category_${name.replaceAll(' ', '_')}';
    return localizations?.translate(key) ?? name;
  }

  String _formatCurrency(double value, String currency) {
    final valueStr = value.toStringAsFixed(0);
    final reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    final formatted = valueStr.replaceAllMapped(reg, (Match m) => '${m[1]},');
    return '$currency $formatted';
  }

  List<String> _getDbCategories(String drawerCategory) {
    final lower = drawerCategory.toLowerCase();
    if (lower.contains('intangible')) {
      return ['intangibles', 'software', 'licenses', 'patents', 'trademarks'];
    } else if (lower.contains('machinery')) {
      return ['machinery', 'generators'];
    } else if (lower.contains('vehicle')) {
      return ['vehicles'];
    } else if (lower.contains('hardware') || lower.contains('it')) {
      return ['it equipment', 'it_equipment', 'computer hardware', 'computer_hardware'];
    } else if (lower.contains('software')) {
      return ['software'];
    } else if (lower.contains('furniture')) {
      return ['furniture'];
    } else if (lower.contains('fixed') || lower.contains('building')) {
      return ['buildings', 'fixed assets', 'fixed_assets'];
    } else if (lower.contains('contract')) {
      return ['contracts', 'licenses'];
    }
    return [drawerCategory.toLowerCase()];
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return BlocBuilder<AssetsBloc, AssetsState>(
      builder: (context, state) {
        final theme = Theme.of(context);
        List<AssetEntity> assetsList = [];
        int categoryCount = 0;
        double totalValue = 0.0;

        if (state is AssetsLoaded) {
          if (categoryName.toLowerCase() == 'all' || categoryName.toLowerCase() == 'all assets') {
            assetsList = state.assets;
          } else {
            final targetCategories = _getDbCategories(categoryName);
            assetsList = state.assets
                .where((e) => targetCategories.contains(e.category.toLowerCase()))
                .toList();
          }
          categoryCount = assetsList.map((e) => e.category).toSet().length;
          totalValue = assetsList.fold(0.0, (sum, item) => sum + item.cost);
        }

        final listCurrency = assetsList.isNotEmpty ? assetsList.first.currency : 'EGP';
        final displayCategories = state is AssetsLoading ? '...' : categoryCount.toString();
        final displayTotalAssets = state is AssetsLoading ? '...' : assetsList.length.toString();
        final displayTotalValue = state is AssetsLoading ? '...' : _formatCurrency(totalValue, listCurrency);

        return Scaffold(
          appBar: AppBar(
            centerTitle: true,
            backgroundColor: Colors.white,
            foregroundColor: AppColors.textPrimary,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.primary),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: Text(
              _getTranslatedCategory(categoryName, localizations),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
            actions: const [],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(130),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          label: localizations?.translate('categories_label') ?? 'Categories',
                          value: displayCategories,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatCard(
                          label: localizations?.translate('total_assets') ?? 'Total assets',
                          value: displayTotalAssets,
                          color: AppColors.success,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatCard(
                          label: localizations?.translate('total_value') ?? 'Total value',
                          value: displayTotalValue,
                          color: AppColors.secondary,
                          alignEnd: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          body: RefreshIndicator(
            onRefresh: () async {
              context.read<AssetsBloc>().add(FetchAssets());
            },
            child: state is AssetsLoading
                ? const Center(child: CircularProgressIndicator())
                : state is AssetsError
                    ? Center(child: Text('Error: ${state.message}'))
                    : assetsList.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 32),
                              child: Text(
                                (localizations?.translate('no_assets_found') ?? 'No assets found in "{category}". Try adding one!')
                                    .replaceAll('{category}', _getTranslatedCategory(categoryName, localizations)),
                                style: const TextStyle(color: AppColors.textSecondary),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                            itemBuilder: (context, index) {
                              if (index == 0) {
                                return _AssetsHeader(theme: theme, title: categoryName);
                              }
                              final asset = assetsList[index - 1];
                              return _AssetListTile(
                                asset: asset,
                                status: asset.status,
                                onTap: () async {
                                  await Navigator.of(context).pushNamed(
                                    AppRoutes.assetDetail,
                                    arguments: asset,
                                  );
                                },
                              );
                            },
                            separatorBuilder: (context, index) => index == 0
                                ? const SizedBox(height: 20)
                                : const SizedBox(height: 12),
                            itemCount: assetsList.length + 1,
                          ),
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final Color color;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: color.withValues(alpha: 0.08),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: alignEnd
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
            textAlign: alignEnd ? TextAlign.end : TextAlign.start,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(color: color),
            textAlign: alignEnd ? TextAlign.end : TextAlign.start,
          ),
        ],
      ),
    );
  }
}

class _AssetsHeader extends StatelessWidget {
  const _AssetsHeader({required this.theme, required this.title});

  final ThemeData theme;
  final String title;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final translatedCategory = localizations?.translate('category_${title.replaceAll(' ', '_')}') ?? title;
    
    final headerTitle = localizations?.translate('list_title_format')
        .replaceAll('{category}', translatedCategory)
        ?? '$title List';
        
    final headerSubtitle = localizations?.translate('track_and_manage_properties')
        .replaceAll('{category}', translatedCategory)
        ?? 'Track and manage your $title properties.';

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(headerTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                headerSubtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        TextButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.filter_list),
          label: Text(localizations?.translate('filter') ?? 'Filter'),
        ),
      ],
    );
  }
}

class _AssetListTile extends StatelessWidget {
  const _AssetListTile({
    required this.asset,
    required this.status,
    this.onTap,
  });

  final AssetEntity asset;
  final String status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localizations = AppLocalizations.of(context);
    
    final statusColor = status == 'Disposed'
        ? AppColors.danger
        : status == 'Under Maintenance'
        ? AppColors.warning
        : AppColors.success;
        
    final statusKey = 'status_${status.replaceAll(' ', '_')}';
    final translatedStatus = localizations?.translate(statusKey) ?? status;

    final valuedAtText = (localizations?.translate('valued_at') ?? 'Valued at: {value}')
        .replaceAll('{value}', asset.formatCurrency(asset.cost));

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: Colors.white,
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
                    asset.name,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  translatedStatus,
                  style: theme.textTheme.bodyMedium?.copyWith(color: statusColor, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        valuedAtText,
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${localizations?.translate('code') ?? 'Code'}: ${asset.assetCode}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(asset.inServiceDate, style: theme.textTheme.bodySmall),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        BlocBuilder<AuthBloc, AuthState>(
                          builder: (context, authState) {
                            final role = authState is Authenticated ? authState.user.role?.toLowerCase() : null;
                            if (role != null && RolePermissions.canEditAssets(role)) {
                              return Padding(
                                padding: const EdgeInsets.only(right: 8.0),
                                child: InkWell(
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (context) => AssetRegistrationScreen(assetToEdit: asset),
                                      ),
                                    );
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: const Padding(
                                    padding: EdgeInsets.all(4.0),
                                    child: Icon(
                                      Icons.edit_outlined,
                                      size: 18,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              );
                            }
                            return const SizedBox.shrink();
                          },
                        ),
                        Text(
                          localizations?.translate('show_more') ?? 'Show more',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
