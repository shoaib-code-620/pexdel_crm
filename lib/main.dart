import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'agent_orb.dart';
import 'calls.dart';
import 'crm_store.dart';
import 'desktop/host.dart';
import 'employee.dart';
import 'lock.dart';
import 'reminders.dart';
import 'shell.dart';
import 'store.dart';
import 'theme.dart';

/// Dark mode: invert the paper/ink palette, then rotate hue 180 so the orange and pastels keep their character.
const _darkFilter = ColorFilter.matrix(<double>[
  0.574, -1.430, -0.144, 0, 255,
  -0.426, -0.430, -0.144, 0, 255,
  -0.426, -1.430, 0.856, 0, 255,
  0, 0, 0, 1, 0,
]);

final messengerKey = GlobalKey<ScaffoldMessengerState>();
final navigatorKey = GlobalKey<NavigatorState>();

/// Refreshes from the backend when the app comes back to the front and once a minute.
class _SyncWatcher with WidgetsBindingObserver {
  _SyncWatcher(this.store) {
    WidgetsBinding.instance.addObserver(this);
    Timer.periodic(const Duration(seconds: 60), (_) => store.refresh());
  }
  final AppStore store;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) store.refresh();
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = AppStore();
  await store.init();
  final crm = CrmStore();
  await crm.init();
  crm.client = store.client;
  var signedIn = store.me?.id;
  store.addListener(() {
    final now = store.me?.id;
    if (now == signedIn) return;
    signedIn = now;
    if (now == null) {
      crm.clearServerData();
    } else {
      crm.pullAllLive();
    }
  });
  crm.onError = (m) => messengerKey.currentState?..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(m)));
  store.afterRefresh = crm.pullAllLive;
  store.onError = (m) => messengerKey.currentState?..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(m)));
  store.breakLimit = () => (crm.rules['break_minutes'] as num).toInt();
  store.shiftStart = () => '${crm.rules['shift_start']}';
  if (store.remindersOn) Reminders.scheduleClockIn(store.shiftStart()).catchError((_) {});
  _SyncWatcher(store);
  runApp(App(store, crm));
}

class App extends StatelessWidget {
  final AppStore store;
  final CrmStore crm;
  const App(this.store, this.crm, {super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SIS',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      navigatorKey: navigatorKey,
      theme: buildTheme(),
      builder: (context, child) => ListenableBuilder(
        listenable: crm,
        builder: (_, __) {
          final scale = TextScaler.linear(crm.largeText ? 1.15 : 1.0);
          Widget pageFor({required bool bannerShown}) {
            final base = MediaQuery.of(context);
            return MediaQuery(
              data: base.copyWith(
                textScaler: scale,
                padding: bannerShown ? base.padding.copyWith(top: 0) : base.padding,
                viewPadding: bannerShown ? base.viewPadding.copyWith(top: 0) : base.viewPadding,
              ),
              child: child!,
            );
          }
          final withBanner = ListenableBuilder(
            listenable: store,
            builder: (_, __) {
              final show = store.remote && store.me != null && (store.offline || store.pending > 0);
              if (!show) return pageFor(bannerShown: false);
              final off = store.offline;
              return Column(children: [
                Material(
                  color: off ? const Color(0xFF15130F) : const Color(0xFFF5DD87),
                  child: InkWell(
                    onTap: () => store.refresh(quiet: false),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 6, 16, 8),
                      child: Row(children: [
                        Icon(off ? Icons.cloud_off_rounded : Icons.sync_rounded, size: 16, color: off ? Colors.white : const Color(0xFF15130F)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            off
                                ? (store.pending > 0 ? 'No connection. ${store.pending} action(s) saved, they will sync automatically.' : 'No connection. Showing saved data.')
                                : 'Syncing ${store.pending} saved action(s)…',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: off ? Colors.white : const Color(0xFF15130F)),
                          ),
                        ),
                        Text('Retry', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: off ? const Color(0xFFFF6B1A) : const Color(0xFF15130F))),
                      ]),
                    ),
                  ),
                ),
                Expanded(child: pageFor(bannerShown: true)),
              ]);
            },
          );
          final gated = LockGate(store: store, child: CallWatcher(store: store, navigator: navigatorKey, child: AgentOrb(store: store, navigator: navigatorKey, child: Platform.isWindows ? HostGate(store: store, child: withBanner) : withBanner)));
          return crm.darkMode ? ColorFiltered(colorFilter: _darkFilter, child: gated) : gated;
        },
      ),
      home: ListenableBuilder(
        listenable: store,
        builder: (_, __) => store.me == null
            ? LoginScreen(store)
            : AdminShell(store, crm),
      ),
    );
  }
}
