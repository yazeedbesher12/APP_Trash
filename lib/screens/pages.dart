import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/waste.dart';
import '../l10n/app_localizations.dart';
import '../l10n/l10n.dart';
import '../services/notification_service.dart';
import '../state/authentication.dart';
import '../state/preferences.dart';
import '../state/wisbin_data.dart';
import '../widgets/preference_toggles.dart';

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
    physics: const AlwaysScrollableScrollPhysics(),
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

class _DataStateView extends ConsumerWidget {
  const _DataStateView({required this.builder});
  final Widget Function(BuildContext context, WisbinSnapshot snapshot) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(wisbinDataProvider);
    if (state.isLoading && state.snapshot == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 14),
            Text(l10n.loading),
          ],
        ),
      );
    }
    if (state.snapshot == null) {
      return PagePadding(
        child: _EmptyState(
          icon: Icons.cloud_off_outlined,
          title: l10n.errorMessage,
          description: l10n.networkError,
          action: FilledButton.icon(
            onPressed: ref.read(wisbinDataProvider.notifier).refresh,
            icon: const Icon(Icons.refresh),
            label: Text(l10n.retry),
          ),
        ),
      );
    }
    final snapshot = state.snapshot!;
    if (snapshot.device == null) {
      return PagePadding(
        child: _EmptyState(
          icon: Icons.precision_manufacturing_outlined,
          title: l10n.noDevice,
          description: l10n.noDeviceDescription,
          action: FilledButton.icon(
            onPressed: ref.read(wisbinDataProvider.notifier).refresh,
            icon: const Icon(Icons.refresh),
            label: Text(l10n.retry),
          ),
        ),
      );
    }
    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: ref.read(wisbinDataProvider.notifier).refresh,
          child: builder(context, snapshot),
        ),
        if (state.isOffline)
          PositionedDirectional(
            start: 16,
            end: 16,
            top: 0,
            child: MaterialBanner(
              content: Text(l10n.offlineMessage),
              actions: [
                TextButton(
                  onPressed: ref.read(wisbinDataProvider.notifier).refresh,
                  child: Text(l10n.retry),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => _DataStateView(
    builder: (context, snapshot) {
      final l10n = AppLocalizations.of(context);
      final successful = snapshot.events
          .where((event) => event.succeeded)
          .length;
      final successRate = snapshot.events.isEmpty
          ? 0
          : (successful * 100 / snapshot.events.length).round();
      final counts = <WasteType, int>{
        for (final type in WasteType.values)
          type: snapshot.events.where((event) => event.type == type).length,
      };
      final mostDisposed = WasteType.values.reduce(
        (left, right) => counts[left]! >= counts[right]! ? left : right,
      );
      final total = counts.values.fold<int>(0, (sum, count) => sum + count);
      final distribution = <WasteType, int>{
        for (final type in WasteType.values)
          type: total == 0 ? 0 : (counts[type]! * 100 / total).round(),
      };
      final metrics = [
        (
          Icons.today_outlined,
          l10n.itemsDisposedToday,
          '${snapshot.events.length}',
        ),
        (Icons.all_inclusive, l10n.totalDisposals, '${snapshot.events.length}'),
        (
          Icons.verified_outlined,
          l10n.classificationSuccessRate,
          '$successRate%',
        ),
        (
          Icons.local_drink_outlined,
          l10n.mostDisposedWasteType,
          mostDisposed.label(l10n),
        ),
      ];
      return PagePadding(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionHeading(
              title: l10n.stationOverview,
              trailing: _DeviceStatusChip(state: snapshot.device!.state),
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
                  children: distribution.entries.map((entry) {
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
            ...snapshot.events.take(3).map((event) => _EventTile(event: event)),
          ],
        ),
      );
    },
  );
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

class BinsPage extends ConsumerWidget {
  const BinsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => _DataStateView(
    builder: (context, snapshot) {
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
                  children: snapshot.bins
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
    },
  );
}

class _BinCard extends ConsumerWidget {
  const _BinCard({required this.bin});
  final BinStatus bin;

  Future<void> _showDetails(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    Color color,
  ) async {
    var isSubmitting = false;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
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
              onPressed: isSubmitting
                  ? null
                  : () => Navigator.pop(dialogContext),
              child: Text(l10n.close),
            ),
            FilledButton(
              onPressed: isSubmitting
                  ? null
                  : () async {
                      final confirmed = await showDialog<bool>(
                        context: dialogContext,
                        builder: (confirmationContext) => AlertDialog(
                          title: Text(l10n.emptyBinQuestion(bin.number)),
                          content: Text(l10n.emptyBinDescription),
                          actions: [
                            TextButton(
                              onPressed: () =>
                                  Navigator.pop(confirmationContext, false),
                              child: Text(l10n.cancel),
                            ),
                            FilledButton(
                              onPressed: () =>
                                  Navigator.pop(confirmationContext, true),
                              child: Text(l10n.markAsEmptied),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true || !dialogContext.mounted) return;
                      setDialogState(() => isSubmitting = true);
                      try {
                        await ref
                            .read(wisbinDataProvider.notifier)
                            .markBinEmptied(bin);
                        if (!dialogContext.mounted) return;
                        Navigator.pop(dialogContext);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l10n.emptyBinSuccess)),
                          );
                        }
                      } catch (_) {
                        if (dialogContext.mounted) {
                          setDialogState(() => isSubmitting = false);
                        }
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l10n.errorMessage)),
                          );
                        }
                      }
                    },
              child: isSubmitting
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.markAsEmptied),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final color = wasteColor(bin.type);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _showDetails(context, ref, l10n, color),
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

class ActivityPage extends ConsumerStatefulWidget {
  const ActivityPage({super.key});

  @override
  ConsumerState<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends ConsumerState<ActivityPage> {
  WasteType? _filter;

  @override
  Widget build(BuildContext context) => _DataStateView(
    builder: (context, snapshot) {
      final l10n = AppLocalizations.of(context);
      final events = _filter == null
          ? snapshot.events
          : snapshot.events.where((event) => event.type == _filter);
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
    },
  );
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
          l10n.relativeTimeFromMinutes(event.minutesAgo),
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

class AlertsPage extends ConsumerWidget {
  const AlertsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final alerts = ref.watch(wisbinDataProvider).snapshot?.alerts ?? const [];
    return _SubPage(
      title: l10n.alerts,
      child: alerts.isEmpty
          ? _EmptyState(
              icon: Icons.notifications_none,
              title: l10n.noAlerts,
              description: l10n.noAlertsDescription,
            )
          : Column(
              children: alerts.map((alert) {
                final isHighFill = alert.alertType == 'high_fill';
                final fill = (alert.details['fill_percent'] as num?)?.round();
                final binNumber = alert.details['bin_number'] as int?;
                final confidence =
                    ((alert.details['confidence'] as num? ?? 0) * 100).round();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _AlertCard(
                    icon: isHighFill
                        ? Icons.delete_outline
                        : Icons.psychology_alt_outlined,
                    title: isHighFill
                        ? l10n.highFillAlert
                        : l10n.lowConfidenceAlert,
                    detail: isHighFill && binNumber != null
                        ? '${l10n.binNumber(binNumber)} · ${fill ?? 0}%'
                        : l10n.confidence(confidence),
                    color: switch (alert.severity) {
                      AlertSeverity.info => Colors.blue,
                      AlertSeverity.warning => Colors.orange,
                      AlertSeverity.critical => Theme.of(
                        context,
                      ).colorScheme.error,
                    },
                    acknowledged: alert.acknowledgedAt != null,
                    onAcknowledge: () async {
                      try {
                        await ref
                            .read(wisbinDataProvider.notifier)
                            .acknowledgeAlert(alert.id);
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l10n.errorMessage)),
                          );
                        }
                      }
                    },
                  ),
                );
              }).toList(),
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
    required this.acknowledged,
    required this.onAcknowledge,
  });
  final IconData icon;
  final String title;
  final String detail;
  final Color color;
  final bool acknowledged;
  final VoidCallback onAcknowledge;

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
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(detail),
          const SizedBox(height: 8),
          if (acknowledged)
            Text(
              AppLocalizations.of(context).acknowledged,
              style: TextStyle(color: Theme.of(context).colorScheme.primary),
            )
          else
            TextButton(
              onPressed: onAcknowledge,
              child: Text(AppLocalizations.of(context).acknowledge),
            ),
        ],
      ),
    ),
  );
}

class DeviceControlPage extends ConsumerWidget {
  const DeviceControlPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final device = ref.watch(wisbinDataProvider).snapshot?.device;
    return _SubPage(
      title: l10n.deviceControl,
      child: device == null
          ? _EmptyState(
              icon: Icons.precision_manufacturing_outlined,
              title: l10n.noDevice,
              description: l10n.noDeviceDescription,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        _InfoRow(
                          label: l10n.status,
                          value: _deviceStateLabel(l10n, device.state),
                        ),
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
                  onPressed: () => _queueCommand(
                    context,
                    ref,
                    DeviceCommandRequest(
                      deviceId: device.id,
                      type: DeviceCommandType.returnHome,
                      requestId:
                          'return-home-${DateTime.now().microsecondsSinceEpoch}',
                    ),
                  ),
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
                          onPressed: () async {
                            Navigator.pop(dialogContext);
                            await _queueCommand(
                              context,
                              ref,
                              DeviceCommandRequest(
                                deviceId: device.id,
                                type: DeviceCommandType.emergencyStop,
                                requestId:
                                    'emergency-stop-${DateTime.now().microsecondsSinceEpoch}',
                              ),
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

  Future<void> _queueCommand(
    BuildContext context,
    WidgetRef ref,
    DeviceCommandRequest request,
  ) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(wisbinDataProvider.notifier).createCommand(request);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.commandQueued)));
      }
    } on ArgumentError {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.invalidCommand)));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.commandFailed)));
      }
    }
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
    final administrator = ref.watch(adminAuthProvider).administrator;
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
              onChanged: (value) async {
                await ref.read(notificationProvider.notifier).setValue(value);
                if (value) {
                  await ref
                      .read(notificationServiceProvider)
                      ?.requestPermission();
                }
              },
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
              title: Text(administrator?.email ?? l10n.administrator),
              subtitle: Text(
                administrator?.email ?? '',
                textDirection: TextDirection.ltr,
              ),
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
                    onPressed: () async {
                      Navigator.pop(dialogContext);
                      Navigator.of(context).popUntil((route) => route.isFirst);
                      await ref.read(adminAuthProvider.notifier).signOut();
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

String _deviceStateLabel(AppLocalizations l10n, DeviceState state) =>
    switch (state) {
      DeviceState.online => l10n.online,
      DeviceState.offline => l10n.offline,
      DeviceState.busy => l10n.busy,
      DeviceState.maintenance => l10n.maintenance,
      DeviceState.error => l10n.errorStatus,
    };

class _DeviceStatusChip extends StatelessWidget {
  const _DeviceStatusChip({required this.state});
  final DeviceState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = switch (state) {
      DeviceState.online => Colors.green,
      DeviceState.offline => Colors.grey,
      DeviceState.busy => Colors.blue,
      DeviceState.maintenance => Colors.orange,
      DeviceState.error => Theme.of(context).colorScheme.error,
    };
    return Container(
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
            _deviceStateLabel(l10n, state),
            style: TextStyle(color: color, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.description,
    this.action,
  });
  final IconData icon;
  final String title;
  final String description;
  final Widget? action;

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
        if (action != null) ...[const SizedBox(height: 16), action!],
      ],
    ),
  );
}
