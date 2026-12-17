import 'package:flutter/material.dart';

import 'auth.dart';
import 'device_store_native.dart'
    if (dart.library.js_interop) 'device_store_web.dart';
import 'design.dart';
import 'shell.dart';
import 'messages.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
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
      builder: (context, child) => kIsWeb && state.online
          ? _WebCalls(key: ValueKey(state.uid), state: state, child: child!)
          : child!,
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        child: state.member == null ? EntryScreen(state) : Shell(state),
      ),
    ),
  );
}

class _WebCalls extends StatefulWidget {
  const _WebCalls({super.key, required this.state, required this.child});
  final ExchangeState state;
  final Widget child;
  @override
  State<_WebCalls> createState() => _WebCallsState();
}

class _WebCallsState extends State<_WebCalls> {
  final dismissed = <String>{};
  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final cutoff = s.now().subtract(const Duration(minutes: 2));
    final invites =
        s.notes
            .where(
              (n) =>
                  n.to == s.uid &&
                  n.time.isAfter(cutoff) &&
                  !dismissed.contains(n.id) &&
                  n.text.startsWith(callPrefix) &&
                  callId.hasMatch(n.text.substring(callPrefix.length)),
            )
            .toList()
          ..sort((a, b) => b.time.compareTo(a.time));
    final call = invites.firstOrNull;
    return Stack(
      children: [
        widget.child,
        if (call != null)
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Card(
                elevation: 8,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Icon(Icons.phone_in_talk),
                      Text(
                        ' Incoming call from ${s.person(call.from)?.name ?? 'your partner'}  ',
                      ),
                      TextButton(
                        onPressed: () => setState(() => dismissed.add(call.id)),
                        child: const Text('Dismiss'),
                      ),
                      FilledButton(
                        onPressed: () {
                          joinCall(
                            context,
                            Uri.parse(
                              call.text.substring('Call invitation: '.length),
                            ),
                          );
                          setState(() => dismissed.add(call.id));
                        },
                        child: const Text('Answer'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
