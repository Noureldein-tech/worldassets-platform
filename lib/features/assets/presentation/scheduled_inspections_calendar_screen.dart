import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive/hive.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/localization/app_localizations.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../auth/presentation/bloc/auth_state.dart';
import '../data/models/maintenance_model.dart';
import '../../../app/routes/app_routes.dart';
import '../../../core/utils/app_responsive.dart';

class ScheduledInspectionsCalendarScreen extends StatefulWidget {
  const ScheduledInspectionsCalendarScreen({
    super.key,
    this.onOpenDrawer,
    this.isDrawerVisible = false,
  });

  final VoidCallback? onOpenDrawer;
  final bool isDrawerVisible;

  @override
  State<ScheduledInspectionsCalendarScreen> createState() =>
      _ScheduledInspectionsCalendarScreenState();
}

class _ScheduledInspectionsCalendarScreenState
    extends State<ScheduledInspectionsCalendarScreen> {
  late DateTime _currentMonth;
  late int _selectedDay;

  // Scheduled events map
  final Map<int, List<Map<String, String>>> _events = {};

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _currentMonth = DateTime(now.year, now.month);
    _selectedDay = now.day;
    _loadEvents();
  }

  void _loadEvents() {
    _events.clear();
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      final orgId = authState.user.orgId ?? 'default_org';
      final box = Hive.box('settings_box');
      final workspaceId = box.get('current_user_workspaceId_${authState.user.id}') as String? ?? 'default_workspace';

      final maintBox = Hive.box('maintenance_box');
      for (final key in maintBox.keys) {
        final map = maintBox.get(key);
        if (map != null) {
          try {
            final model = MaintenanceModel.fromJson(Map<String, dynamic>.from(map as Map));
            if (model.organizationId == orgId && model.workspaceId == workspaceId) {
              // Date is stored as dd/MM/yyyy — parse manually
              DateTime? date;
              try {
                final parts = model.maintenanceDate.split('/');
                if (parts.length == 3) {
                  date = DateTime(
                    int.parse(parts[2]), // year
                    int.parse(parts[1]), // month
                    int.parse(parts[0]), // day
                  );
                }
              } catch (_) {}
              if (date != null && date.year == _currentMonth.year && date.month == _currentMonth.month) {
                _events.putIfAbsent(date.day, () => []);
                _events[date.day]!.add({
                  'title': model.details.isNotEmpty ? model.details : 'Maintenance Task',
                  'type': 'Maintenance',
                  'code': model.assetCode,
                });
              }
            }
          } catch (_) {}
        }
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localizations = AppLocalizations.of(context);
    final daysInMonth = DateTime(_currentMonth.year, _currentMonth.month + 1, 0).day;
    final firstDayOffset = DateTime(_currentMonth.year, _currentMonth.month, 1).weekday - 1;

    final selectedDayEvents = _events[_selectedDay] ?? [];

    // Trailing days from previous month
    final prevMonth = DateTime(_currentMonth.year, _currentMonth.month - 1);
    final daysInPrevMonth = DateTime(prevMonth.year, prevMonth.month + 1, 0).day;

    final totalCells = (firstDayOffset + daysInMonth > 35) ? 42 : 35;
    final gridItems = <Widget>[];

    for (int i = 0; i < totalCells; i++) {
      if (i < firstDayOffset) {
        final dayNum = daysInPrevMonth - firstDayOffset + 1 + i;
        gridItems.add(
          _buildDayCell(
            dayNum: dayNum,
            isCurrentMonth: false,
            isSelected: false,
            hasYellowEvent: false,
            hasGreyEvent: false,
          ),
        );
      } else if (i < firstDayOffset + daysInMonth) {
        final dayNum = i - firstDayOffset + 1;
        final isSelected = dayNum == _selectedDay;
        final hasYellowEvent = _events[dayNum] != null && _events[dayNum]!.isNotEmpty;
        final hasGreyEvent = false;

        gridItems.add(
          GestureDetector(
            onTap: () {
              setState(() => _selectedDay = dayNum);
            },
            child: _buildDayCell(
              dayNum: dayNum,
              isCurrentMonth: true,
              isSelected: isSelected,
              hasYellowEvent: hasYellowEvent,
              hasGreyEvent: hasGreyEvent,
            ),
          ),
        );
      } else {
        final dayNum = i - (firstDayOffset + daysInMonth) + 1;
        gridItems.add(
          _buildDayCell(
            dayNum: dayNum,
            isCurrentMonth: false,
            isSelected: false,
            hasYellowEvent: false,
            hasGreyEvent: false,
          ),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            widget.isDrawerVisible ? Icons.close_rounded : Icons.menu_rounded,
            color: AppColors.primary,
            size: 26,
          ),
          onPressed: widget.onOpenDrawer,
        ),
        title: Text(
          localizations?.translate('schedule') ?? 'Schedule',
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
        actions: [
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
          child: Container(
            height: 1.2,
            color: AppColors.primary.withValues(alpha: 0.18),
          ),
        ),
      ),
      body: Builder(
        builder: (ctx) {
          final r = AppResponsive.of(ctx);
          return SingleChildScrollView(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 12,
              bottom: r.bottomNavHeight + r.bottomPadding + 80.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                // Calendar header switcher
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left_rounded, size: 28),
                  onPressed: () {
                    setState(() {
                      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month - 1);
                      _loadEvents();
                    });
                  },
                ),
                Column(
                  children: [
                    Text(
                      _getMonthName(_currentMonth.month, localizations),
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF101828),
                        fontSize: 22,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_currentMonth.year}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFF98A2B3),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right_rounded, size: 28),
                  onPressed: () {
                    setState(() {
                      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + 1);
                      _loadEvents();
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 24),
            // Days of the week row
            Row(
              children: [
                for (final label in [
                  localizations?.translate('day_mon') ?? 'Mon',
                  localizations?.translate('day_tue') ?? 'Tue',
                  localizations?.translate('day_wed') ?? 'Wed',
                  localizations?.translate('day_thu') ?? 'Thu',
                  localizations?.translate('day_fri') ?? 'Fri',
                  localizations?.translate('day_sat') ?? 'Sat',
                  localizations?.translate('day_sun') ?? 'Sun',
                ])
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        style: const TextStyle(
                          color: Color(0xFF98A2B3),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            // Calendar Grid
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemCount: totalCells,
              itemBuilder: (context, index) => gridItems[index],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1, color: Color(0xFFE4E7EC)),
            const SizedBox(height: 24),
            if (selectedDayEvents.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.event_available_rounded, size: 48, color: AppColors.textMuted),
                      const SizedBox(height: 12),
                      Text(
                        localizations?.translate('no_inspections') ?? 'No inspections scheduled for this date.',
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...selectedDayEvents.map((event) {
                Color tagColor = AppColors.success;
                if (event['type'] == 'Maintenance') tagColor = AppColors.warning;
                if (event['type'] == 'Physical Check') tagColor = AppColors.primary;

                final rawType = event['type'] ?? '';
                final translatedType = rawType == 'Maintenance'
                    ? (localizations?.translate('maintenance') ?? 'Maintenance')
                    : rawType == 'Physical Check'
                        ? (localizations?.translate('physical_check') ?? 'Physical Check')
                        : rawType;

                final typeLabel = localizations?.translate('type') ?? 'Type';
                final codeLabel = localizations?.translate('code') ?? 'Code';

                return _ScheduleCard(
                  title: event['title'] == 'Maintenance Task'
                      ? (localizations?.translate('maintenance_task') ?? 'Maintenance Task')
                      : event['title']!,
                  subtitle: '$typeLabel: $translatedType | $codeLabel: ${event['code']}',
                  date: '${_selectedDay.toString().padLeft(2, '0')}-${_currentMonth.month.toString().padLeft(2, '0')}-${_currentMonth.year}',
                  barColor: tagColor,
                );
              }),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildDayCell({
    required int dayNum,
    required bool isCurrentMonth,
    required bool isSelected,
    required bool hasYellowEvent,
    required bool hasGreyEvent,
  }) {
    Color textColor;
    BoxDecoration? decoration;

    if (!isCurrentMonth) {
      textColor = const Color(0xFF98A2B3); // Out of month style
    } else if (isSelected) {
      textColor = Colors.white;
      decoration = const BoxDecoration(
        color: AppColors.primary,
        shape: BoxShape.circle,
      );
    } else if (hasYellowEvent) {
      textColor = Colors.white;
      decoration = const BoxDecoration(
        color: Color(0xFFFFC400),
        shape: BoxShape.circle,
      );
    } else if (hasGreyEvent) {
      textColor = Colors.white;
      decoration = BoxDecoration(
        color: const Color(0xFFB0BEC5),
        borderRadius: dayNum == 25
            ? const BorderRadius.only(
                topLeft: Radius.circular(16),
                bottomLeft: Radius.circular(16),
              )
            : const BorderRadius.only(
                topRight: Radius.circular(16),
                bottomRight: Radius.circular(16),
              ),
      );
    } else {
      textColor = const Color(0xFF101828); // Bold dark color
    }

    final r = AppResponsive.of(context);
    return Container(
      alignment: Alignment.center,
      decoration: decoration,
      child: Text(
        dayNum.toString(),
        style: TextStyle(
          fontSize: r.isSmallPhone ? 13.0 : 16.0,
          fontWeight: isCurrentMonth ? FontWeight.w700 : FontWeight.w500,
          color: textColor,
        ),
      ),
    );
  }

  String _getMonthName(int month, AppLocalizations? localizations) {
    final isArabic = localizations?.locale.languageCode == 'ar';
    if (isArabic) {
      const names = [
        'يناير',
        'فبراير',
        'مارس',
        'أبريل',
        'مايو',
        'يونيو',
        'يوليو',
        'أغسطس',
        'سبتمبر',
        'أكتوبر',
        'نوفمبر',
        'ديسمبر'
      ];
      return names[month - 1];
    } else {
      const names = [
        'January',
        'February',
        'March',
        'April',
        'May',
        'June',
        'July',
        'August',
        'September',
        'October',
        'November',
        'December'
      ];
      return names[month - 1];
    }
  }
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({
    required this.title,
    required this.subtitle,
    required this.date,
    required this.barColor,
  });

  final String title;
  final String subtitle;
  final String date;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE4E7EC)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF101828),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            date,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF98A2B3),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF667085),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                width: 6,
                color: barColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
