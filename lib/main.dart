import 'dart:async';
import 'package:flutter/material.dart';
import 'crm_store.dart';
import 'employee.dart';
import 'push.dart';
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
  store.onError = (m) => messengerKey.currentState?..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(m)));
  store.breakLimit = () => (crm.rules['break_minutes'] as num).toInt();
  store.shiftStart = () => '${crm.rules['shift_start']}';
  if (store.remindersOn) Reminders.scheduleClockIn(store.shiftStart()).catchError((_) {});
  Push.init(onMessage: () => store.refresh());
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
      title: 'SIS CRM',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      theme: buildTheme(),
      builder: (context, child) => ListenableBuilder(
        listenable: crm,
        builder: (_, __) {
          final page = MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(crm.largeText ? 1.15 : 1.0)), child: child!);
          return crm.darkMode ? ColorFiltered(colorFilter: _darkFilter, child: page) : page;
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
