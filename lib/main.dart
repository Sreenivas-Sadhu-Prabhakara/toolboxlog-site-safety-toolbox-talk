import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/register_repository.dart';
import 'data/register_store.dart';
import 'ui/app_scope.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  RegisterRepository repository;
  try {
    repository = RegisterRepository(await SharedPreferences.getInstance());
  } on Exception {
    repository = RegisterRepository.unavailable();
  }

  runApp(ToolboxLogApp(store: RegisterStore(repository)));
}

class ToolboxLogApp extends StatefulWidget {
  const ToolboxLogApp({required this.store, super.key});

  final RegisterStore store;

  @override
  State<ToolboxLogApp> createState() => _ToolboxLogAppState();
}

class _ToolboxLogAppState extends State<ToolboxLogApp> {
  @override
  void dispose() {
    widget.store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RegisterScope(
      notifier: widget.store,
      child: MaterialApp(
        title: 'ToolboxLog',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: const HomeScreen(),
      ),
    );
  }
}
