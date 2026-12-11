import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data.dart';
import 'design.dart';
import 'state.dart';

const intro = [
  (
    'Skills worth\nsharing.',
    'Teach what you know. Learn what you love. Find a partner for your next skill exchange.',
    Icons.swap_horiz_rounded,
  ),
  (
    'Find your\nlearning match.',
    'Discover partners with complementary skills, compatible schedules and a learning style that works for you.',
    Icons.group_work_outlined,
  ),
  (
    'Learn a little\nevery day.',
    'Set your pace, plan sessions, and build a roadmap with the learning assistant.',
    Icons.auto_awesome_rounded,
  ),
];

class EntryScreen extends StatefulWidget {
  const EntryScreen(this.state, {super.key});
  final ExchangeState state;
  @override
  State<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends State<EntryScreen> {
  int index = 0;
  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(23, 14, 23, 18),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 32).clamp(
                      0,
                      double.infinity,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Brand(),
                          const SizedBox(width: 11),
                          const Expanded(
                            child: Text(
                              'Skill Exchange AI',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 17,
                              ),
                            ),
                          ),
                          if (!state.onboardingSeen && index < intro.length - 1)
                            TextButton(
                              onPressed: () =>
                                  setState(() => index = intro.length - 1),
                              child: const Text('Skip'),
                            ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 280),
                          child: Column(
                            key: ValueKey(index),
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(27),
                                child: Container(
                                  height: 207,
                                  decoration: const BoxDecoration(
                                    gradient: heroGradient,
                                  ),
                                  child: const Center(child: OrbitArt()),
                                ),
                              ),
                              const SizedBox(height: 24),
                              Text(
                                intro[index].$1,
                                style: Theme.of(context).textTheme.headlineLarge
                                    ?.copyWith(fontSize: 45),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                intro[index].$2,
                                style: Theme.of(context).textTheme.bodyLarge
                                    ?.copyWith(color: colors.onSurfaceVariant),
                              ),
                              if (!state.onboardingSeen) ...[
                                const SizedBox(height: 16),
                                Row(
                                  children: List.generate(
                                    intro.length,
                                    (i) => Padding(
                                      padding: const EdgeInsets.only(right: 5),
                                      child: InkWell(
                                        onTap: () => setState(() => index = i),
                                        child: SizedBox(
                                          height: 23,
                                          width: 25,
                                          child: Center(
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 240,
                                              ),
                                              height: 6,
                                              width: i == index ? 23 : 7,
                                              decoration: BoxDecoration(
                                                color: i == index
                                                    ? colors.primary
                                                    : colors.outlineVariant,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (!state.onboardingSeen && index < intro.length - 1)
                        OutlinedButton.icon(
                          onPressed: () => setState(() => index++),
                          icon: const Icon(Icons.arrow_forward_rounded),
                          label: const Text('Next'),
                        )
                      else
                        const SizedBox.shrink(),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: state.busy
                            ? null
                            : () => perform(context, state, () async {
                                await state.preferences(onboarding: true);
                                await state.enterDemo();
                              }),
                        icon: const Icon(Icons.rocket_launch_outlined),
                        label: const Text('Explore offline demo'),
                      ),
                      const SizedBox(height: 4),
                      TextButton(
                        onPressed: state.busy
                            ? null
                            : () => openPage(context, AuthScreen(state)),
                        child: const Text('Sign in or create an account'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen(this.state, {super.key});
  final ExchangeState state;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController(),
      password = TextEditingController(),
      name = TextEditingController(),
      recovery = TextEditingController();
  bool register = false,
      reset = false,
      visible = false,
      useCloud = FirebaseGateway.configured;
  @override
  void dispose() {
    for (final controller in [email, password, name, recovery]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    final state = widget.state;
    final address = email.text.trim().toLowerCase();
    String? recoveryCode;
    final okay = await perform(context, state, () async {
      if (reset) {
        await state.resetPassword(
          address,
          useCloud: useCloud,
          recovery: recovery.text.trim(),
          newPassword: password.text,
        );
        return;
      }
      recoveryCode = await state.authenticate(
        address,
        password.text,
        useCloud: useCloud,
        name: register ? name.text.trim() : null,
      );
      await state.preferences(onboarding: true);
    });
    if (!mounted || !okay) return;
    if (reset) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            useCloud
                ? 'If the account exists, check your email for a reset link.'
                : 'Password updated. You can sign in now.',
          ),
        ),
      );
      setState(() {
        reset = false;
        password.clear();
      });
      return;
    }
    if (recoveryCode != null) {
      final code = recoveryCode!;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialog) => AlertDialog(
          title: const Text('Save your recovery code'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Use this code to reset the password for this device-only account.',
              ),
              const SizedBox(height: 12),
              SelectableText(code),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Clipboard.setData(ClipboardData(text: code)),
              child: const Text('Copy code'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final busy = widget.state.busy;
      final heading = reset
          ? 'Reset password'
          : register
          ? 'Create your account'
          : 'Welcome back';
      return Scaffold(
        appBar: AppBar(),
        body: PageBody(
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: Brand(size: 55),
            ),
            const SizedBox(height: 20),
            Text(heading, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 7),
            Text(
              useCloud
                  ? 'Use your email to access the online community.'
                  : 'This account and its demo activity stay on this device.',
            ),
            const SizedBox(height: 21),
            if (FirebaseGateway.configured)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Use Firebase account'),
                value: useCloud,
                onChanged: busy ? null : (v) => setState(() => useCloud = v),
              ),
            Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (register && !reset) ...[
                    TextFormField(
                      controller: name,
                      maxLength: 60,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Name',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      validator: (value) => (value ?? '').trim().length < 2
                          ? 'Enter your name.'
                          : null,
                    ),
                    const SizedBox(height: 8),
                  ],
                  TextFormField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.mail_outline),
                    ),
                    validator: (value) =>
                        RegExp(
                          r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                        ).hasMatch((value ?? '').trim())
                        ? null
                        : 'Enter a valid email address.',
                  ),
                  if (reset && !useCloud) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: recovery,
                      decoration: const InputDecoration(
                        labelText: 'Recovery code',
                      ),
                      validator: (value) => (value ?? '').trim().isEmpty
                          ? 'Enter your recovery code.'
                          : null,
                    ),
                  ],
                  if (!reset || !useCloud) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: password,
                      obscureText: !visible,
                      maxLength: 128,
                      decoration: InputDecoration(
                        labelText: reset ? 'New password' : 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: visible ? 'Hide password' : 'Show password',
                          onPressed: () => setState(() => visible = !visible),
                          icon: Icon(
                            visible ? Icons.visibility_off : Icons.visibility,
                          ),
                        ),
                      ),
                      validator: (value) => (value ?? '').length < 8
                          ? 'Use at least 8 characters.'
                          : null,
                    ),
                  ],
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: busy ? null : submit,
                    child: Text(
                      busy
                          ? 'Please wait…'
                          : reset
                          ? (useCloud ? 'Send reset link' : 'Set new password')
                          : register
                          ? 'Register'
                          : 'Sign in',
                    ),
                  ),
                  if (!reset && !register)
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => setState(() => reset = true),
                      child: const Text('Forgot password?'),
                    ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => setState(() {
                            if (reset) {
                              reset = false;
                            } else {
                              register = !register;
                            }
                          }),
                    child: Text(
                      reset || register
                          ? 'Back to sign in'
                          : 'Create an account',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
