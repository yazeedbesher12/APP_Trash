import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../widgets/preference_toggles.dart';
import 'pages.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pages = <Widget>[
      const DashboardPage(),
      const BinsPage(),
      const ActivityPage(),
      MorePage(onOpenPage: _openPage),
    ];
    final titles = [l10n.dashboard, l10n.bins, l10n.activity, l10n.more];
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: AppBar(
            titleSpacing: 8,
            title: Row(
              children: [
                IconButton(
                  key: const Key('dashboard-logo-button'),
                  tooltip: l10n.dashboard,
                  onPressed: () => setState(() => _index = 0),
                  icon: Icon(
                    Icons.recycling_rounded,
                    color: Theme.of(context).colorScheme.primary,
                    size: 30,
                  ),
                ),
                const SizedBox(width: 2),
                Flexible(
                  child: Directionality(
                    textDirection:
                        Localizations.localeOf(context).languageCode == 'ar'
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    child: Text(
                      titles[_index],
                      key: const Key('app-bar-title'),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
            actions: const [
              QuickPreferenceToggles(compact: true),
              SizedBox(width: 8),
            ],
          ),
        ),
      ),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.dashboard_outlined),
            selectedIcon: const Icon(Icons.dashboard),
            label: l10n.dashboard,
          ),
          NavigationDestination(
            icon: const Icon(Icons.delete_outline),
            selectedIcon: const Icon(Icons.delete),
            label: l10n.bins,
          ),
          NavigationDestination(
            icon: const Icon(Icons.history_outlined),
            selectedIcon: const Icon(Icons.history),
            label: l10n.activity,
          ),
          NavigationDestination(
            icon: const Icon(Icons.more_horiz),
            label: l10n.more,
          ),
        ],
      ),
    );
  }

  void _openPage(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }
}
