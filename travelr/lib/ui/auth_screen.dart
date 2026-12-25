import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/backend.dart';
import '../data/demo_tools.dart';
import 'common.dart';
import 'theme.dart';

/// Sign in or register, then pass the SMS second factor.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.backend});

  final Backend backend;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

/// One input, its rule and what to say when the rule is broken.
class _Field {
  _Field(
    this.label,
    this.error,
    this.valid, {
    this.secret = false,
    this.keyboard,
  });

  final String label;
  final String error;
  final bool Function(String) valid;
  final bool secret;
  final TextInputType? keyboard;
  final controller = TextEditingController();

  String get text => controller.text;
}

class _AuthScreenState extends State<AuthScreen> {
  static final _light = buildSignInTheme(Brightness.light);
  static final _dark = buildSignInTheme(Brightness.dark);

  final _name = _Field('Name', 'Enter your name', (v) => v.isNotEmpty);
  final _email = _Field(
    'Email',
    'Enter a valid email address',
    (v) => v.contains('@'),
    keyboard: TextInputType.emailAddress,
  );
  final _password = _Field(
    'Password',
    'Use at least 6 characters',
    (v) => v.length >= 6,
    secret: true,
  );
  final _phone = _Field(
    'Phone number',
    'Enter a valid phone number',
    (v) => RegExp(r'^\+?[\d ()-]{7,}$').hasMatch(v),
    keyboard: TextInputType.phone,
  );
  final _code = _Field(
    'SMS code',
    'Enter the 6-digit code',
    (v) => v.length == 6,
    keyboard: TextInputType.number,
  );

  /// Fields whose error is showing.
  var _invalid = <_Field>{};
  var _registering = false;

  /// A call is on its way, so the buttons wait.
  var _busy = false;

  Backend get _backend => widget.backend;

  @override
  void dispose() {
    for (final f in [_name, _email, _password, _phone, _code]) {
      f.controller.dispose();
    }
    super.dispose();
  }

  Future<bool> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    final done = await attempt(context, action);
    if (mounted) setState(() => _busy = false);
    return done;
  }

  /// Drops old errors, then runs [action] if the [fields] are valid. The
  /// password has to be typed again after any failure.
  Future<void> _submit(
    List<_Field> fields,
    Future<void> Function() action,
  ) async {
    ScaffoldMessenger.of(context).clearSnackBars();
    setState(
      () => _invalid = {
        for (final f in fields)
          if (!f.valid(f.text.trim())) f,
      },
    );
    if (_invalid.isEmpty && await _run(action)) return;
    if (mounted) _password.controller.clear();
  }

  Widget _input(_Field field) => TextField(
    key: ValueKey(field.label),
    controller: field.controller,
    obscureText: field.secret,
    keyboardType: field.keyboard,
    decoration: InputDecoration(
      labelText: field.label,
      errorText: _invalid.contains(field) ? field.error : null,
    ),
    // The message is out of date as soon as the text changes.
    onChanged: (_) {
      if (_invalid.contains(field)) setState(() => _invalid.remove(field));
    },
  );

  List<Widget> _step(BuildContext context) => switch (_backend.authStep) {
    AuthStep.loading || AuthStep.signedOut || AuthStep.signedIn => [
      if (_registering) _input(_name),
      _input(_email),
      _input(_password),
      FilledButton(
        onPressed: _busy
            ? null
            : () => _submit(
                [if (_registering) _name, _email, _password],
                () => _registering
                    ? _backend.register(_name.text, _email.text, _password.text)
                    : _backend.signIn(_email.text, _password.text),
              ),
        child: Text(_registering ? 'Create account' : 'Sign in'),
      ),
      for (final provider in ['Google', 'Apple'])
        OutlinedButton(
          onPressed: _busy
              ? null
              : () => _run(() => _backend.signInWithProvider(provider)),
          child: Text('Continue with $provider'),
        ),
      TextButton(
        onPressed: () => setState(() {
          _registering = !_registering;
          _invalid = {};
        }),
        child: Text(
          _registering ? 'I already have an account' : 'Create an account',
        ),
      ),
    ],
    AuthStep.verifyEmail => [
      const Text('Open the link we emailed you to verify your address.'),
      FilledButton(
        onPressed: _busy ? null : () => _run(_backend.confirmEmail),
        child: const Text("I've verified my email"),
      ),
    ],
    AuthStep.enrollPhone => [
      const Text('Add a phone number for two-factor sign-in.'),
      _input(_phone),
      FilledButton(
        onPressed: _busy
            ? null
            : () => _submit([_phone], () => _backend.enrollPhone(_phone.text)),
        child: const Text('Send code'),
      ),
    ],
    AuthStep.enterCode => [
      Text(switch (_backend) {
        final DemoTools demo => demo.codeHint,
        _ => 'Enter the code we sent to your phone.',
      }),
      _input(_code),
      FilledButton(
        onPressed: _busy
            ? null
            : () => _submit([_code], () => _backend.submitCode(_code.text)),
        child: const Text('Verify'),
      ),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final theme = dark ? _dark : _light;
    return Theme(
      data: theme,
      // There is no app bar here to keep the status bar icons readable.
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    Text(
                      'Travelr',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    ..._step(context),
                    if (_backend.authStep != AuthStep.signedOut)
                      TextButton(
                        onPressed: () {
                          _code.controller.clear();
                          _invalid = {};
                          attempt(context, _backend.signOut);
                        },
                        child: const Text('Start over'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
