import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/mock_repository.dart';
import '../domain/waste.dart';
import '../l10n/app_localizations.dart';
import '../l10n/l10n.dart';
import '../state/preferences.dart';
import '../widgets/preference_toggles.dart';
import 'login_screen.dart';

Color wasteColor(WasteType type) => switch (type) {
  WasteType.metal => const Color(0xFF64748B),
  WasteType.plastic => const Color(0xFF168AAD),
  WasteType.paper => const Color(0xFFD99028),
  WasteType.other => const Color(0xFF875DB7),
};

class PagePadding extends StatelessWidget {
  const PagePadding({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
    child: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: child,
        ),
      ),
    ),
  );
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final metrics = [
      (Icons.today_outlined, l10n.itemsDisposedToday, '127'),
      (Icons.all_inclusive, l10n.totalDisposals, '8,432'),
      (Icons.verified_outlined, l10n.classificationSuccessRate, '94%'),
      (
        Icons.local_drink_outlined,
        l10n.mostDisposedWasteType,
        WasteType.plastic.label(l10n),
      ),
    ];
    return PagePadding(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeading(
            title: l10n.stationOverview,
            trailing: _StatusChip(label: l10n.online, color: Colors.green),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth < 620
                  ? constraints.maxWidth
                  : (constraints.maxWidth - 36) / 4;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: metrics
                    .map(
                      (metric) => SizedBox(
                        width: width,
                        child: _MetricCard(
                          icon: metric.$1,
                          label: metric.$2,
                          value: metric.$3,
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 24),
          Text(
            l10n.wasteDistribution,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: MockRepository.distribution.entries.map((entry) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 88,
                          child: Text(
                            entry.key.label(l10n),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: entry.value / 100,
                              minHeight: 12,
                              color: wasteColor(entry.key),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 38,
                          child: Text(
                            '${entry.value}%',
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 24),
          _SectionHeading(
            title: l10n.recentActivity,
            trailing: TextButton(onPressed: () {}, child: Text(l10n.viewAll)),
          ),
          const SizedBox(height: 8),
          ...MockRepository.events
              .take(3)
              .map((event) => _EventTile(event: event)),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: colors.primary),
            const SizedBox(height: 14),
            Text(
              value,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class BinsPage extends StatelessWidget {
  const BinsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PagePadding(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.bins,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth < 650
                  ? constraints.maxWidth
                  : (constraints.maxWidth - 16) / 2;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: MockRepository.bins
                    .map(
                      (bin) => SizedBox(
                        width: width,
                        child: _BinCard(bin: bin),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BinCard extends StatelessWidget {
  const _BinCard({required this.bin});
  final BinStatus bin;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = wasteColor(bin.type);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(
              '${l10n.binNumber(bin.number)} · ${bin.type.label(l10n)}',
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('${l10n.fillLevel}: ${bin.fillPercent}%'),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: bin.fillPercent / 100,
                  minHeight: 12,
                  color: color,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.close),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(l10n.emptyBinSuccess)));
                },
                child: Text(l10n.markAsEmptied),
              ),
            ],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(Icons.delete_outline, color: color, size: 30),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.binNumber(bin.number),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(bin.type.label(l10n)),
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: bin.fillPercent / 100,
                      minHeight: 9,
                      color: color,
                    ),
                    const SizedBox(height: 6),
                    Text('${l10n.fillLevel}: ${bin.fillPercent}%'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  WasteType? _filter;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final events = _filter == null
        ? MockRepository.events
        : MockRepository.events.where((event) => event.type == _filter);
    return PagePadding(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: Text(l10n.all),
                  selected: _filter == null,
                  onSelected: (_) => setState(() => _filter = null),
                ),
                const SizedBox(width: 8),
                ...WasteType.values.map(
                  (type) => Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Text(type.label(l10n)),
                      selected: _filter == type,
                      onSelected: (_) => setState(() => _filter = type),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (events.isEmpty)
            _EmptyState(
              icon: Icons.history,
              title: l10n.noActivity,
              description: l10n.noActivity,
            )
          else
            ...events.map((event) => _EventTile(event: event)),
        ],
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.event});
  final WasteEvent event;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bin = l10n.binNumber(event.binNumber);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: wasteColor(event.type).withValues(alpha: .18),
          foregroundColor: wasteColor(event.type),
          child: const Icon(Icons.recycling),
        ),
        title: Text(
          event.type.label(l10n),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          '${l10n.routedTo(bin)} · ${l10n.confidence(event.confidencePercent)}',
        ),
        trailing: Text(
          l10n.minutesAgo(event.minutesAgo),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    );
  }
}

class MorePage extends StatelessWidget {
  const MorePage({super.key, required this.onOpenPage});
  final ValueChanged<Widget> onOpenPage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PagePadding(
      child: Column(
        children: [
          _NavigationCard(
            icon: Icons.notifications_outlined,
            title: l10n.alerts,
            subtitle: l10n.needsAttention,
            onTap: () => onOpenPage(const AlertsPage()),
          ),
          const SizedBox(height: 12),
          _NavigationCard(
            icon: Icons.precision_manufacturing_outlined,
            title: l10n.deviceControl,
            subtitle: l10n.deviceReady,
            onTap: () => onOpenPage(const DeviceControlPage()),
          ),
          const SizedBox(height: 12),
          _NavigationCard(
            icon: Icons.settings_outlined,
            title: l10n.settings,
            subtitle: l10n.appearance,
            onTap: () => onOpenPage(const SettingsPage()),
          ),
        ],
      ),
    );
  }
}

class _NavigationCard extends StatelessWidget {
  const _NavigationCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      leading: Icon(
        icon,
        color: Theme.of(context).colorScheme.primary,
        size: 30,
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.arrow_forward_ios, size: 18),
      onTap: onTap,
    ),
  );
}

class AlertsPage extends StatelessWidget {
  const AlertsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _SubPage(
      title: l10n.alerts,
      child: Column(
        children: [
          _AlertCard(
            icon: Icons.delete_outline,
            title: l10n.highFillAlert,
            detail:
                '${l10n.binNumber(4)} · ${WasteType.other.label(l10n)} · 84%',
            color: Colors.orange,
          ),
          const SizedBox(height: 12),
          _AlertCard(
            icon: Icons.psychology_alt_outlined,
            title: l10n.lowConfidenceAlert,
            detail: '${WasteType.other.label(l10n)} · ${l10n.confidence(73)}',
            color: Colors.amber.shade800,
          ),
        ],
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({
    required this.icon,
    required this.title,
    required this.detail,
    required this.color,
  });
  final IconData icon;
  final String title;
  final String detail;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.all(16),
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: .16),
        foregroundColor: color,
        child: Icon(icon),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(detail),
    ),
  );
}

class DeviceControlPage extends StatelessWidget {
  const DeviceControlPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _SubPage(
      title: l10n.deviceControl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  _InfoRow(label: l10n.status, value: l10n.online),
                  const Divider(height: 28),
                  _InfoRow(label: l10n.deviceMode, value: l10n.automatic),
                  const Divider(height: 28),
                  _InfoRow(label: l10n.conveyor, value: l10n.connected),
                  const Divider(height: 28),
                  _InfoRow(label: l10n.sortingArm, value: l10n.connected),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(l10n.deviceReady))),
            icon: const Icon(Icons.home_outlined),
            label: Text(l10n.returnHome),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                icon: Icon(
                  Icons.warning_amber_rounded,
                  color: Theme.of(context).colorScheme.error,
                  size: 42,
                ),
                title: Text(l10n.emergencyStopQuestion),
                content: Text(l10n.emergencyStopDescription),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: Text(l10n.cancel),
                  ),
                  FilledButton(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.deviceStopped)),
                      );
                    },
                    child: Text(l10n.confirmStop),
                  ),
                ],
              ),
            ),
            icon: const Icon(Icons.stop_circle_outlined),
            label: Text(l10n.emergencyStop),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(label, style: Theme.of(context).textTheme.titleSmall),
      ),
      const SizedBox(width: 12),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    ],
  );
}

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final notifications = ref.watch(notificationProvider);
    final fill = ref.watch(fillThresholdProvider);
    final confidence = ref.watch(confidenceThresholdProvider);
    return _SubPage(
      title: l10n.settings,
      actions: const [
        QuickPreferenceToggles(compact: true),
        SizedBox(width: 8),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SettingsSection(
            title: l10n.appearance,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.theme,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                const SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ThemeSelector(),
                ),
                const SizedBox(height: 20),
                Text(
                  l10n.language,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                const SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: LanguageSelector(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _SettingsSection(
            title: l10n.notifications,
            child: SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.pushNotifications),
              subtitle: Text(l10n.pushNotificationsSubtitle),
              value: notifications,
              onChanged: ref.read(notificationProvider.notifier).setValue,
            ),
          ),
          const SizedBox(height: 14),
          _SettingsSection(
            title: l10n.thresholds,
            child: Column(
              children: [
                _ThresholdSlider(
                  label: l10n.fillAlertThreshold,
                  value: fill,
                  onChanged: ref.read(fillThresholdProvider.notifier).setValue,
                ),
                const Divider(height: 24),
                _ThresholdSlider(
                  label: l10n.lowConfidenceThreshold,
                  value: confidence,
                  onChanged: ref
                      .read(confidenceThresholdProvider.notifier)
                      .setValue,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _SettingsSection(
            title: l10n.administratorProfile,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(l10n.administrator),
              subtitle: Text(l10n.adminEmail, textDirection: TextDirection.ltr),
            ),
          ),
          const SizedBox(height: 14),
          _SettingsSection(
            title: l10n.application,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.info_outline),
              title: Text(l10n.version('1.0.0')),
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                title: Text(l10n.logoutQuestion),
                content: Text(l10n.logoutDescription),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: Text(l10n.cancel),
                  ),
                  FilledButton(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute<void>(
                          builder: (_) => const LoginScreen(),
                        ),
                        (_) => false,
                      );
                    },
                    child: Text(l10n.logout),
                  ),
                ],
              ),
            ),
            icon: const Icon(Icons.logout),
            label: Text(l10n.logout),
          ),
        ],
      ),
    );
  }
}

class _ThresholdSlider extends StatelessWidget {
  const _ThresholdSlider({
    required this.label,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            '${value.round()}%',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
      Slider(
        value: value,
        min: 50,
        max: 100,
        divisions: 10,
        label: '${value.round()}%',
        onChanged: onChanged,
      ),
    ],
  );
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    ),
  );
}

class _SubPage extends StatelessWidget {
  const _SubPage({required this.title, required this.child, this.actions});
  final String title;
  final Widget child;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: PreferredSize(
      preferredSize: const Size.fromHeight(kToolbarHeight),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: AppBar(
          title: Directionality(
            textDirection: Localizations.localeOf(context).languageCode == 'ar'
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: Text(title),
          ),
          actions: actions,
        ),
      ),
    ),
    body: PagePadding(child: child),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.trailing});
  final String title;
  final Widget trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
      ),
      const SizedBox(width: 12),
      trailing,
    ],
  );
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .14),
      borderRadius: BorderRadius.circular(40),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, size: 9, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(color: color, fontWeight: FontWeight.bold),
        ),
      ],
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.description,
  });
  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(40),
    child: Column(
      children: [
        Icon(icon, size: 52, color: Theme.of(context).colorScheme.outline),
        const SizedBox(height: 12),
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 5),
        Text(description, textAlign: TextAlign.center),
      ],
    ),
  );
}
