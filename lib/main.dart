import 'package:flutter/material.dart';
import 'crm_store.dart';
import 'employee.dart';
import 'shell.dart';
import 'store.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = AppStore();
  await store.init();
  final crm = CrmStore();
  await crm.init();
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
