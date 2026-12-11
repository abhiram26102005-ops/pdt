import 'package:flutter/material.dart';

import 'auth.dart';
import 'device_store_native.dart' if (dart.library.js_interop) 'device_store_web.dart';
import 'design.dart';
import 'shell.dart';
import 'state.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Bootstrap());
}

class Bootstrap extends StatefulWidget {
  const Bootstrap({super.key});
  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> {
  late Future<ExchangeState> launch = initialize();
  ExchangeState? state;
  Future<ExchangeState> initialize() async {
    final start = DateTime.now();
    final loaded = ExchangeState(await openDeviceStore());
    await loaded.restore();
    final remaining =
        const Duration(milliseconds: 650) - DateTime.now().difference(start);
    if (!remaining.isNegative) await Future<void>.delayed(remaining);
    return state = loaded;
  }

  @override
  void dispose() {
    state?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ExchangeState>(
    future: launch,
    builder: (context, snapshot) {
      if (snapshot.hasData) return SkillApp(snapshot.data!);
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appTheme(Brightness.light),
        home: Scaffold(
          body: Container(
            decoration: const BoxDecoration(gradient: heroGradient),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Brand(size: 83),
                  const SizedBox(height: 15),
                  const Text(
                    'Skill Exchange AI',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 25,
                    ),
                  ),
                  const SizedBox(height: 22),
                  if (snapshot.hasError) ...[
                    const Text(
                      'Your workspace could not be opened.',
                      style: TextStyle(color: Colors.white),
                    ),
                    TextButton(
                      onPressed: () => setState(() => launch = initialize()),
                      child: const Text(
                        'Try again',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ] else
                    const SizedBox.square(
                      dimension: 25,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class SkillApp extends StatelessWidget {
  const SkillApp(this.state, {super.key});
  final ExchangeState state;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => MaterialApp(
      title: 'Skill Exchange AI',
      debugShowCheckedModeBanner: false,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      themeMode: state.theme,
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        child: state.member == null ? EntryScreen(state) : Shell(state),
      ),
    ),
  );
}
