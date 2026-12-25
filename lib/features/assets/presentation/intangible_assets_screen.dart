import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/rbac/role_permissions.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../auth/presentation/bloc/auth_state.dart';
import '../domain/entities/asset_entity.dart';
import 'bloc/assets_bloc.dart';
import 'bloc/assets_event.dart';
import 'bloc/assets_state.dart';
import 'asset_registration_screen.dart';
import '../../../core/localization/app_localizations.dart';

class IntangibleAssetsScreen extends StatelessWidget {
  const IntangibleAssetsScreen({super.key});

  String _formatCurrency(double value, String currency) {
    final valueStr = value.toStringAsFixed(0);
    final reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    final formatted = valueStr.replaceAllMapped(reg, (Match m) => '${m[1]},');
    return '$currency $formatted';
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
          final intangibleCategories = ['intangibles', 'software', 'licenses', 'patents', 'trademarks'];
          assetsList = state.assets
              .where((e) => intangibleCategories.contains(e.category.toLowerCase()))
              .toList();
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
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: Text(localizations?.translate('category_Intangible_assets') ?? 'Intangible assets'),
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
                    ? Center(child: Text('${localizations?.translate('error_occurred') ?? 'Error'}: ${state.message}'))
                    : assetsList.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 32),
                              child: Text(
                                localizations?.translate('no_assets_found_general') ?? 'No assets found. Try adding one!',
                                style: const TextStyle(color: AppColors.textSecondary),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                            itemBuilder: (context, index) {
                              if (index == 0) {
                                return _AssetsHeader(theme: theme);
                              }
                              final asset = assetsList[index - 1];
                              return _AssetListTile(
                                asset: asset,
                                status: asset.status,
                                onTap: () => Navigator.of(context).pushNamed(
                                  AppRoutes.assetDetail,
                                  arguments: asset,
                                ),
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
  const _AssetsHeader({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(localizations?.translate('assets_nav') ?? 'Assets', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                localizations?.translate('stay_on_top_intangible') ?? 'Stay on top of your intangible asset portfolio',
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
                  localizations?.localizeStatus(status) ?? status,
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
                        (localizations?.translate('valued_at') ?? 'Valued at: {value}')
                            .replaceAll('{value}', asset.formatCurrency(asset.cost)),
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${localizations?.translate('category') ?? 'Category'}: ${localizations?.localizeCategory(asset.category) ?? asset.category}',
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
