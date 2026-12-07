import 'dart:async';
import 'package:flutter/material.dart';
import 'crm_store.dart';
import 'employee.dart';
import 'shell.dart';
import 'store.dart';
import 'theme.dart';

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
        builder: (_, __) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(crm.largeText ? 1.15 : 1.0)), child: child!),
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
