import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/enums.dart';
import '../../providers/session_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import 'start_screens.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Form(
      key: _form,
      child: PageBody(
        padding: const EdgeInsets.fromLTRB(24, 80, 24, 24),
        children: [
          const Center(child: Brand()),
          const SizedBox(height: 40),
          Text('Welcome back', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: Gap.md),
          AppField(
            controller: _email,
            label: 'Email',
            icon: Icons.mail_outline,
            keyboard: TextInputType.emailAddress,
            capital: TextCapitalization.none,
            autofill: AutofillHints.email,
            validator: Validators.email,
          ),
          PasswordField(
            controller: _password,
            label: 'Password',
            validator: (v) => Validators.required(v, 'Password'),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => context.push('/forgot-password'),
              child: const Text('Forgot password?'),
            ),
          ),
          const SizedBox(height: Gap.sm),
          AsyncButton(
            label: 'Sign in',
            onPressed: () async {
              if (!_form.currentState!.validate()) return;
              await context.read<SessionProvider>().signIn(
                _email.text,
                _password.text,
              );
            },
          ),
          const SizedBox(height: Gap.md),
          TextButton(
            onPressed: () => context.push('/register'),
            child: const Text('New to ShareMeal? Create an account'),
          ),
        ],
      ),
    ),
  );
}

class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    required this.validator,
  });
  final TextEditingController controller;
  final String label;
  final String? Function(String?) validator;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => AppField(
    controller: widget.controller,
    label: widget.label,
    icon: Icons.lock_outline,
    obscure: _hidden,
    capital: TextCapitalization.none,
    validator: widget.validator,
    suffix: IconButton(
      tooltip: _hidden ? 'Show password' : 'Hide password',
      icon: Icon(
        _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
      ),
      onPressed: () => setState(() => _hidden = !_hidden),
    ),
  );
}

class RoleSelector extends StatelessWidget {
  const RoleSelector({super.key, required this.value, required this.onChanged});
  final UserRole? value;
  final ValueChanged<UserRole> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final role in UserRole.selectable)
        Semantics(
          selected: role == value,
          child: AppCard(
            color: role == value ? AppColors.primarySoft : null,
            onTap: () => onChanged(role),
            child: Row(
              children: [
                Icon(switch (role) {
                  UserRole.restaurant => Icons.storefront_outlined,
                  UserRole.ngo => Icons.volunteer_activism_outlined,
                  _ => Icons.pedal_bike_outlined,
                }, color: AppColors.primary),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        role.label,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        role.description,
                        style: const TextStyle(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                Icon(
                  role == value
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: role == value ? AppColors.primary : AppColors.border,
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  UserRole? _role;

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _repeat]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_role == null) {
      showMessage(context, 'Choose how you want to use ShareMeal.');
      return;
    }
    await context.read<SessionProvider>().register(
      name: _name.text,
      email: _email.text,
      password: _password.text,
      role: _role!,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Create account')),
    body: Form(
      key: _form,
      child: PageBody(
        children: [
          Text('I am a…', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: Gap.sm),
          RoleSelector(
            value: _role,
            onChanged: (r) => setState(() => _role = r),
          ),
          const SectionTitle('Your details'),
          AppField(
            controller: _name,
            label: 'Full name',
            icon: Icons.person_outline,
            capital: TextCapitalization.words,
            validator: Validators.length('Name', min: 2, max: 80),
          ),
          AppField(
            controller: _email,
            label: 'Email',
            icon: Icons.mail_outline,
            keyboard: TextInputType.emailAddress,
            capital: TextCapitalization.none,
            validator: Validators.email,
          ),
          PasswordField(
            controller: _password,
            label: 'Password',
            validator: Validators.password,
          ),
          PasswordField(
            controller: _repeat,
            label: 'Repeat password',
            validator: (v) =>
                v == _password.text ? null : 'Passwords do not match',
          ),
          const SizedBox(height: Gap.sm),
          AsyncButton(label: 'Create account', onPressed: _submit),
        ],
      ),
    ),
  );
}

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Reset password')),
    body: _sent
        ? EmptyState(
            icon: Icons.mark_email_read_outlined,
            title: 'Check your email',
            message:
                'If an account exists for ${_email.text.trim()}, a reset link is on its way.',
            action: OutlinedButton(
              onPressed: () => context.pop(),
              child: const Text('Back to sign in'),
            ),
          )
        : Form(
            key: _form,
            child: PageBody(
              children: [
                const Text(
                  'Enter your email and we will send you a link to choose a new password.',
                ),
                const SizedBox(height: Gap.md),
                AppField(
                  controller: _email,
                  label: 'Email',
                  icon: Icons.mail_outline,
                  keyboard: TextInputType.emailAddress,
                  capital: TextCapitalization.none,
                  validator: Validators.email,
                ),
                AsyncButton(
                  label: 'Send reset link',
                  onPressed: () async {
                    if (!_form.currentState!.validate()) return;
                    await context.read<SessionProvider>().sendPasswordReset(
                      _email.text,
                    );
                    if (mounted) setState(() => _sent = true);
                  },
                ),
              ],
            ),
          ),
  );
}

/// For accounts whose profile was not saved during registration.
class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  UserRole? _role;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Choose your role'),
      actions: [
        TextButton(
          onPressed: context.read<SessionProvider>().signOut,
          child: const Text('Sign out'),
        ),
      ],
    ),
    body: Form(
      key: _form,
      child: PageBody(
        children: [
          const Text('One more step to finish creating your account.'),
          const SizedBox(height: Gap.md),
          RoleSelector(
            value: _role,
            onChanged: (r) => setState(() => _role = r),
          ),
          AppField(
            controller: _name,
            label: 'Full name',
            icon: Icons.person_outline,
            capital: TextCapitalization.words,
            validator: Validators.length('Name', min: 2, max: 80),
          ),
          AsyncButton(
            label: 'Continue',
            onPressed: () async {
              if (!_form.currentState!.validate()) return;
              if (_role == null) {
                showMessage(context, 'Choose a role first.');
                return;
              }
              await context.read<SessionProvider>().createProfile(
                name: _name.text,
                role: _role!,
              );
            },
          ),
        ],
      ),
    ),
  );
}

class SuspendedScreen extends StatelessWidget {
  const SuspendedScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: EmptyState(
      icon: Icons.block,
      title: 'Account suspended',
      message: 'An admin has suspended this account. Contact ShareMeal support if you think this is a mistake.',
      action: OutlinedButton(
        onPressed: context.read<SessionProvider>().signOut,
        child: const Text('Sign out'),
      ),
    ),
  );
}
