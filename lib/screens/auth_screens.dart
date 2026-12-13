import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({
    super.key,
    required this.onLogin,
    required this.onRegister,
  });
  final VoidCallback onLogin;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final logoSize = constraints.maxHeight < 680 ? 104.0 : 148.0;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 12),
                    Image.asset(
                      'assets/brand/locentra-logo.png',
                      width: logoSize,
                      height: logoSize,
                      fit: BoxFit.contain,
                      semanticLabel: 'Locentra logo',
                    ),
                    const Spacer(),
                    SoftCard(
                      color: const Color(0xFF24382C),
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PHILIPPINE LOCAL STORE LOCATOR',
                            style: TextStyle(
                              color: appColor(context, champagne),
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.4,
                            ),
                          ),
                          SizedBox(height: 12),
                          Text(
                            'Find it nearby.\nBuy it there.',
                            style: TextStyle(
                              fontFamily: 'Georgia',
                              fontSize: 34,
                              height: 1.08,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(height: 12),
                          Text(
                            'Search participating sari-sari stores, market stalls and vendors. Locentra does not take orders or deliveries.',
                            style: TextStyle(
                              color: Color(0xFFD8D0C4),
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    PrimaryButton('Create an account', onPressed: onRegister),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: onLogin,
                        child: const Text('Sign in'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.onBack,
    required this.onSuccess,
    required this.onRegister,
  });
  final VoidCallback onBack;
  final VoidCallback onSuccess;
  final VoidCallback onRegister;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController(text: '');
  final password = TextEditingController();
  String? error;
  String? emailError;
  String? passwordError;
  var busy = false;

  Future<void> _googleSignIn(AppState app) async {
    setState(() {
      busy = true;
      error = null;
    });
    final message = await app.loginWithGoogle();
    if (!mounted) return;
    setState(() {
      busy = false;
      error = message;
    });
    if (message == null) widget.onSuccess();
  }

  Future<void> _forgotPassword(AppState app) async {
    final value = email.text.trim();
    if (!value.contains('@')) {
      setState(() => emailError = 'Enter your email first.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final apiError = await app.resetPassword(value);
    if (!mounted) return;
    setState(() {
      busy = false;
      error =
          apiError == null
              ? 'Password reset email sent.'
              : shortErrorMessage(apiError);
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        PageHeader('Sign in', onBack: widget.onBack),
        InfoBanner(
          app.apiOnline
              ? app.connectionNote
              : '${app.connectionNote} Demo accounts use the password demo1234.',
          icon: Icons.lock_outline,
        ),
        const SizedBox(height: 16),
        SoftCard(
          child: Column(
            children: [
              LabeledField(
                'Email',
                email,
                keyboardType: TextInputType.emailAddress,
              ),
              if (emailError != null)
                Text(
                  emailError!,
                  style: TextStyle(
                    color: appColor(context, clay),
                    fontSize: 12,
                  ),
                ),
              const SizedBox(height: 12),
              PasswordField('Password', password),
              if (passwordError != null)
                Text(
                  passwordError!,
                  style: TextStyle(
                    color: appColor(context, clay),
                    fontSize: 12,
                  ),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: busy ? null : () => _forgotPassword(app),
                  child: const Text('Forgot password?'),
                ),
              ),
            ],
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              error!,
              style: TextStyle(color: appColor(context, clay)),
            ),
          ),
        const SizedBox(height: 18),
        PrimaryButton(
          'Sign in',
          onPressed:
              busy
                  ? null
                  : () async {
                    setState(() {
                      busy = true;
                      emailError =
                          email.text.contains('@')
                              ? null
                              : 'Enter a valid email.';
                      passwordError =
                          password.text.isEmpty ? 'Enter your password.' : null;
                      error = null;
                    });
                    if (emailError != null || passwordError != null) {
                      setState(() => busy = false);
                      return;
                    }
                    final message = await app.login(
                      email.text.trim(),
                      password.text,
                    );
                    if (!mounted) return;
                    setState(() {
                      busy = false;
                      error = message;
                    });
                    if (message == null) widget.onSuccess();
                  },
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: busy ? null : () => _googleSignIn(app),
          icon: const Icon(Icons.account_circle_outlined),
          label: const Text('Continue with Google'),
        ),
        if (!kReleaseMode) ...[
          const SizedBox(height: 22),
          const Eyebrow('QUICK DEMO ACCESS'),
          const SizedBox(height: 10),
          SoftCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < app.users.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  MenuRow(
                    icon: switch (app.users[i].role) {
                      AppRole.customer => Icons.person_outline,
                      AppRole.owner => Icons.storefront_outlined,
                      AppRole.staff => Icons.badge_outlined,
                      AppRole.admin => Icons.admin_panel_settings_outlined,
                    },
                    title: app.users[i].name,
                    subtitle:
                        '${app.users[i].email} · ${roleLabel(app.users[i].role)}',
                    onTap: () async {
                      final user = app.users[i];
                      final message = await app.login(
                        user.email,
                        user.password.isEmpty ? 'demo1234' : user.password,
                      );
                      if (!mounted) return;
                      if (message != null) {
                        setState(() => error = message);
                      } else {
                        widget.onSuccess();
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
        TextButton(
          onPressed: widget.onRegister,
          child: const Text('Need an account? Register'),
        ),
      ],
    );
  }
}

class ChangeInitialPasswordPage extends StatefulWidget {
  const ChangeInitialPasswordPage({super.key, required this.onComplete});
  final VoidCallback onComplete;

  @override
  State<ChangeInitialPasswordPage> createState() =>
      _ChangeInitialPasswordPageState();
}

class _ChangeInitialPasswordPageState extends State<ChangeInitialPasswordPage> {
  final password = TextEditingController();
  final confirmation = TextEditingController();
  String? error;
  var busy = false;

  @override
  void dispose() {
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        const PageHeader('Set your password'),
        const InfoBanner(
          'This is your first sign-in. Create a new password to continue.',
          icon: Icons.lock_reset_outlined,
        ),
        const SizedBox(height: 16),
        SoftCard(
          child: Column(
            children: [
              PasswordField('New password', password),
              const SizedBox(height: 12),
              PasswordField('Confirm new password', confirmation),
            ],
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              error!,
              style: TextStyle(color: appColor(context, clay)),
            ),
          ),
        const SizedBox(height: 18),
        PrimaryButton(
          busy ? 'Saving…' : 'Save password',
          onPressed:
              busy
                  ? null
                  : () async {
                    final next = password.text;
                    setState(() {
                      error =
                          next.length < 8
                              ? 'Use at least 8 characters.'
                              : next != confirmation.text
                              ? 'Passwords do not match.'
                              : null;
                      busy = error == null;
                    });
                    if (!busy) return;
                    final message = await app.changeInitialPassword(next);
                    if (!mounted) return;
                    if (message != null) {
                      setState(() {
                        busy = false;
                        error = message;
                      });
                    } else {
                      widget.onComplete();
                    }
                  },
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: busy ? null : app.logout,
          child: const Text('Sign out'),
        ),
      ],
    );
  }
}

class RegisterPage extends StatefulWidget {
  const RegisterPage({
    super.key,
    required this.onBack,
    required this.onSuccess,
  });
  final VoidCallback onBack;
  final VoidCallback onSuccess;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  String? nameError;
  String? emailError;
  String? passwordError;
  String? submitError;
  var busy = false;

  Future<void> _googleSignIn(AppState app) async {
    setState(() {
      busy = true;
      submitError = null;
    });
    final message = await app.loginWithGoogle();
    if (!mounted) return;
    if (message != null) {
      setState(() {
        busy = false;
        submitError = message;
      });
      return;
    }
    widget.onSuccess();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        PageHeader('Create account', onBack: widget.onBack),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LabeledField('Full name', name),
              if (nameError != null)
                Text(
                  nameError!,
                  style: TextStyle(
                    color: appColor(context, clay),
                    fontSize: 12,
                  ),
                ),
              const SizedBox(height: 12),
              LabeledField(
                'Email',
                email,
                keyboardType: TextInputType.emailAddress,
              ),
              if (emailError != null)
                Text(
                  emailError!,
                  style: TextStyle(
                    color: appColor(context, clay),
                    fontSize: 12,
                  ),
                ),
              const SizedBox(height: 12),
              PasswordField('Password', password),
              if (passwordError != null)
                Text(
                  passwordError!,
                  style: TextStyle(
                    color: appColor(context, clay),
                    fontSize: 12,
                  ),
                ),
              const SizedBox(height: 12),
              const InfoBanner(
                'New accounts start with customer access. Owner access follows business application approval; staff access requires an invitation.',
                icon: Icons.verified_user_outlined,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (submitError != null) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              submitError!,
              textAlign: TextAlign.center,
              style: TextStyle(color: appColor(context, clay), fontSize: 13),
            ),
          ),
          const SizedBox(height: 12),
        ],
        PrimaryButton(
          busy ? 'Creating account…' : 'Register',
          onPressed:
              busy
                  ? null
                  : () async {
                    setState(() {
                      busy = true;
                      submitError = null;
                      nameError =
                          name.text.trim().isEmpty ? 'Enter your name.' : null;
                      emailError =
                          email.text.trim().contains('@')
                              ? null
                              : 'Enter a valid email.';
                      passwordError =
                          password.text.length < 4
                              ? 'Use at least 4 characters.'
                              : null;
                    });
                    if (nameError != null ||
                        emailError != null ||
                        passwordError != null) {
                      setState(() => busy = false);
                      return;
                    }
                    final apiError = await app.register(
                      name: name.text.trim(),
                      email: email.text.trim(),
                      password: password.text,
                    );
                    if (!context.mounted) return;
                    if (apiError != null) {
                      setState(() {
                        busy = false;
                        submitError = shortErrorMessage(apiError);
                        nameError = apiError.field('name') ?? nameError;
                        emailError = apiError.field('email') ?? emailError;
                        passwordError =
                            apiError.field('password') ?? passwordError;
                      });
                      return;
                    }
                    widget.onSuccess();
                  },
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: busy ? null : () => _googleSignIn(app),
          icon: const Icon(Icons.account_circle_outlined),
          label: const Text('Continue with Google'),
        ),
        if (app.api.token != null &&
            app.authProfileStatus == AuthProfileStatus.failed)
          TextButton(
            onPressed:
                busy
                    ? null
                    : () async {
                      setState(() {
                        busy = true;
                        submitError = null;
                      });
                      await app.retryProfileLoad();
                      if (!context.mounted) return;
                      if (app.authProfileStatus == AuthProfileStatus.loaded) {
                        widget.onSuccess();
                      } else {
                        setState(() {
                          busy = false;
                          submitError =
                              app.authProfileError ??
                              'Account setup is still unavailable. Please retry shortly.';
                        });
                      }
                    },
            child: const Text('Retry account setup'),
          ),
      ],
    );
  }
}
