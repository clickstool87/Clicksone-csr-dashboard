import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';
import 'data/csr_auth.dart';
import 'data/csr_models.dart';
import 'data/csr_repository.dart';
import 'screens/csr_shell.dart';

/// The Clicksone CSR dashboard: a small web app for the support team, on the
/// same Firebase data as the mobile app.
class CsrApp extends StatelessWidget {
  const CsrApp({required this.auth, required this.repositoryFor, super.key});

  final CsrAuth auth;
  final CsrRepository Function(CsrMember member) repositoryFor;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Clicksone CSR',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: ClicksoneColors.purple,
        primary: ClicksoneColors.purple,
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: const Color(0xFFF6F4FB),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF5F1FF),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    ),
    home: _Gate(auth: auth, repositoryFor: repositoryFor),
  );
}

class _Gate extends StatefulWidget {
  const _Gate({required this.auth, required this.repositoryFor});

  final CsrAuth auth;
  final CsrRepository Function(CsrMember member) repositoryFor;

  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  CsrMember? _member;
  bool _checking = true;

  String? _startError;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    CsrMember? member;
    try {
      // Opened from the emailed sign-in link.
      member = await widget.auth.completeSignInLink(Uri.base);
    } on Object catch (error) {
      _startError = csrSignInError(error);
    }
    // Signed in before on this browser: straight to the dashboard.
    member ??= await widget.auth.current();
    if (member != null) _startError = null;
    if (!mounted) return;
    setState(() {
      _member = member;
      _checking = false;
    });
  }

  Future<void> _signOut() async {
    await widget.auth.signOut();
    if (mounted) setState(() => _member = null);
  }

  @override
  Widget build(BuildContext context) {
    final member = _member;
    if (_checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (member == null) {
      return CsrLoginScreen(
        key: const ValueKey('login'),
        auth: widget.auth,
        initialError: _startError,
        onSignedIn: (member) => setState(() => _member = member),
      );
    }
    return CsrShell(
      key: ValueKey(member.uid),
      member: member,
      repository: widget.repositoryFor(member),
      onSignOut: _signOut,
    );
  }
}

class CsrLoginScreen extends StatefulWidget {
  const CsrLoginScreen({
    required this.auth,
    required this.onSignedIn,
    this.initialError,
    super.key,
  });

  final CsrAuth auth;
  final ValueChanged<CsrMember> onSignedIn;

  /// E.g. an invite link that was already used.
  final String? initialError;

  @override
  State<CsrLoginScreen> createState() => _CsrLoginScreenState();
}

class _CsrLoginScreenState extends State<CsrLoginScreen> {
  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  final _email = TextEditingController();
  final _password = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _busy = false;
  bool _showPassword = false;
  String? _emailError;
  String? _passwordError;
  late String? _error = widget.initialError;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final email = _email.text.trim();
    final emailError = email.isEmpty
        ? 'Email is required'
        : _emailPattern.hasMatch(email)
        ? null
        : 'Enter a valid email address';
    final passwordError = _password.text.isEmpty
        ? 'Password is required'
        : null;
    final valid = emailError == null && passwordError == null;
    setState(() {
      _emailError = emailError;
      _passwordError = passwordError;
      _error = null;
      _busy = valid;
    });
    if (!valid) {
      (emailError != null ? _emailFocus : _passwordFocus).requestFocus();
      return;
    }
    try {
      final member = await widget.auth.signInWithPassword(
        email,
        _password.text,
      );
      TextInput.finishAutofillContext();
      if (mounted) widget.onSignedIn(member);
    } on Object catch (error) {
      if (mounted) {
        setState(() => _error = csrSignInError(error));
        _passwordFocus.requestFocus();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 480;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F2FC),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.85, -0.85),
            radius: 0.9,
            colors: [Color(0xFFD8C1FA), Color(0x00D8C1FA)],
          ),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0.9, 0.9),
              radius: 0.9,
              colors: [Color(0xFFEFC9F6), Color(0x00EFC9F6)],
            ),
          ),
          child: Center(
            child: SingleChildScrollView(
              // Keeps the card's shadow whole.
              clipBehavior: Clip.none,
              padding: const EdgeInsets.all(16),
              child: Container(
                key: const ValueKey('csr-login-card'),
                constraints: const BoxConstraints(maxWidth: 420),
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 24 : 40,
                  vertical: compact ? 32 : 38,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: const Color(0xFFEAE4F3)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x2E4B2A7B),
                      blurRadius: 48,
                      offset: Offset(0, 16),
                    ),
                  ],
                ),
                child: AutofillGroup(child: _form()),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _form() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Center(
        child: Image.asset(
          'assets/brand/clicksone-wordmark.png',
          width: 170,
          fit: BoxFit.contain,
          semanticLabel: 'ClicksOne',
        ),
      ),
      const SizedBox(height: 24),
      Semantics(
        header: true,
        child: const Text(
          'Team Login',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.black,
            fontSize: 36,
            height: 1.2,
            letterSpacing: -0.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      const SizedBox(height: 10),
      const Text(
        'Sign in to your CSR dashboard.',
        textAlign: TextAlign.center,
        style: TextStyle(color: Color(0xFF706B7B), fontSize: 14.5),
      ),
      const SizedBox(height: 32),
      _LoginField(
        fieldKey: const ValueKey('csr-email'),
        label: 'Email',
        hint: 'Enter your email',
        controller: _email,
        focusNode: _emailFocus,
        error: _emailError,
        readOnly: _busy,
        autofocus: true,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.username, AutofillHints.email],
        onChanged: () => setState(() => _emailError = null),
        onSubmitted: () {
          if (_password.text.isNotEmpty) _submit();
        },
      ),
      const SizedBox(height: 22),
      _LoginField(
        fieldKey: const ValueKey('csr-password'),
        label: 'Password',
        hint: 'Enter your password',
        controller: _password,
        focusNode: _passwordFocus,
        error: _passwordError,
        readOnly: _busy,
        obscure: !_showPassword,
        keyboardType: TextInputType.visiblePassword,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.password],
        onChanged: () => setState(() => _passwordError = null),
        onSubmitted: _submit,
        suffix: TextButton(
          key: const ValueKey('csr-show-password'),
          onPressed: () => setState(() => _showPassword = !_showPassword),
          style: TextButton.styleFrom(
            foregroundColor: _loginPurple,
            textStyle: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          child: Text(
            _showPassword ? 'Hide' : 'Show',
            semanticsLabel: _showPassword ? 'Hide password' : 'Show password',
          ),
        ),
      ),
      if (_error != null) ...[
        const SizedBox(height: 18),
        Semantics(
          liveRegion: true,
          child: Text(
            _error!,
            key: const ValueKey('csr-error'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: _loginError, fontSize: 14),
          ),
        ),
      ],
      const SizedBox(height: 26),
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(
            colors: _busy
                ? const [Color(0xFFA47DE8), Color(0xFFC07CE2)]
                : const [Color(0xFF6D28D9), Color(0xFF9A24CF)],
          ),
        ),
        child: FilledButton(
          key: const ValueKey('csr-sign-in'),
          onPressed: _busy ? null : _submit,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            visualDensity: VisualDensity.standard,
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          child: _busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                    semanticsLabel: 'Signing in',
                  ),
                )
              : const Text('Sign In'),
        ),
      ),
    ],
  );
}

const _loginPurple = Color(0xFF8526D3);
const _loginError = Color(0xFFC93636);

/// A labelled input of the login card, with its error underneath.
class _LoginField extends StatelessWidget {
  const _LoginField({
    required this.fieldKey,
    required this.label,
    required this.hint,
    required this.controller,
    required this.focusNode,
    required this.error,
    required this.readOnly,
    required this.keyboardType,
    required this.textInputAction,
    required this.autofillHints,
    required this.onChanged,
    required this.onSubmitted,
    this.obscure = false,
    this.autofocus = false,
    this.suffix,
  });

  final Key fieldKey;
  final String label;
  final String hint;
  final TextEditingController controller;
  final FocusNode focusNode;
  final String? error;
  final bool readOnly;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final List<String> autofillHints;
  final VoidCallback onChanged;
  final VoidCallback onSubmitted;
  final bool obscure;
  final bool autofocus;
  final Widget? suffix;

  OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ExcludeSemantics(
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.black,
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      const SizedBox(height: 9),
      ListenableBuilder(
        listenable: focusNode,
        builder: (context, child) => DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              if (focusNode.hasFocus)
                const BoxShadow(color: Color(0x298526D3), spreadRadius: 3),
            ],
          ),
          child: child,
        ),
        child: Semantics(
          label: label,
          child: TextField(
            key: fieldKey,
            controller: controller,
            focusNode: focusNode,
            autofocus: autofocus,
            readOnly: readOnly,
            obscureText: obscure,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            autofillHints: autofillHints,
            onChanged: (_) => onChanged(),
            onSubmitted: (_) => onSubmitted(),
            style: const TextStyle(color: Colors.black, fontSize: 15),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(
                color: Color(0xFF77727F),
                fontSize: 15,
              ),
              filled: true,
              fillColor: WidgetStateColor.resolveWith(
                (states) => states.contains(WidgetState.focused)
                    ? Colors.white
                    : const Color(0xFFFAF9FC),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 15,
                vertical: 15,
              ),
              enabledBorder: _border(
                error == null ? const Color(0xFFDAD6E1) : _loginError,
              ),
              focusedBorder: _border(
                error == null ? _loginPurple : _loginError,
                1.5,
              ),
              suffixIcon: suffix == null
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: suffix,
                    ),
              suffixIconConstraints: const BoxConstraints(minHeight: 40),
            ),
          ),
        ),
      ),
      if (error != null) ...[
        const SizedBox(height: 6),
        Semantics(
          liveRegion: true,
          child: Text(
            error!,
            style: const TextStyle(color: _loginError, fontSize: 13),
          ),
        ),
      ],
    ],
  );
}
