import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/auth/auth_bloc.dart';
import '../bloc/auth/auth_event.dart';
import '../bloc/auth/auth_state.dart';

Future<bool> showAdminAuthDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (_) => BlocProvider.value(
      value: context.read<AuthBloc>(),
      child: const AdminAuthDialog(),
    ),
  );
  return result == true;
}

class AdminAuthDialog extends StatefulWidget {
  const AdminAuthDialog({super.key});

  @override
  State<AdminAuthDialog> createState() => _AdminAuthDialogState();
}

class _AdminAuthDialogState extends State<AdminAuthDialog> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _isRegisterMode = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _submit(AuthBloc bloc) {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (email.isEmpty || password.isEmpty) return;
    if (_isRegisterMode) {
      bloc.add(AuthRegisterRequested(email: email, password: password));
    } else {
      bloc.add(AuthSignInRequested(email: email, password: password));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state.canWriteDatabase && Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
        }
      },
      builder: (context, state) {
        final bloc = context.read<AuthBloc>();

        return AlertDialog(
          title: Row(
            children: [
              Icon(
                state.canWriteDatabase
                    ? Icons.verified_user
                    : Icons.admin_panel_settings_outlined,
                color: state.canWriteDatabase
                    ? const Color(0xFF137333)
                    : theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              const Expanded(child: Text('Admin Database Access')),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Only Firebase Email & Password verified users can upload or modify Stock and Price List databases.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                if (state.errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFCE8E6),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      state.errorMessage!,
                      style: const TextStyle(
                        color: Color(0xFFC5221F),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (state.infoMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer
                          .withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      state.infoMessage!,
                      style: TextStyle(
                        color: theme.colorScheme.onPrimaryContainer,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (state.canWriteDatabase) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFE6F4EA),
                      child: Icon(Icons.check, color: Color(0xFF137333)),
                    ),
                    title: Text(state.user!.email),
                    subtitle: const Text('Verified Email & Password Account'),
                  ),
                ] else if (state.isSignedInButUnverified) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF7E0),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFFB06000).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Signed in as ${state.user!.email}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Your email address is not verified yet. Open the verification link sent to your inbox, then tap "I Have Verified".',
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: state.isBusy
                        ? null
                        : () => bloc.add(const AuthRefreshUserRequested()),
                    icon: const Icon(Icons.refresh),
                    label: const Text('I Have Verified (Refresh)'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: state.isBusy
                        ? null
                        : () => bloc.add(
                              const AuthSendVerificationEmailRequested(),
                            ),
                    icon: const Icon(Icons.mark_email_read_outlined),
                    label: const Text('Resend Verification Email'),
                  ),
                ] else ...[
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: 'Email *',
                      prefixIcon: Icon(Icons.email_outlined),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _passwordCtrl,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(bloc),
                    decoration: InputDecoration(
                      labelText: 'Password *',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        onPressed: () {
                          setState(() {
                            _obscurePassword = !_obscurePassword;
                          });
                        },
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: state.isBusy
                            ? null
                            : () {
                                setState(() {
                                  _isRegisterMode = !_isRegisterMode;
                                });
                                bloc.add(const AuthMessagesCleared());
                              },
                        child: Text(
                          _isRegisterMode
                              ? 'Already have account? Sign In'
                              : 'Create Account',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      if (!_isRegisterMode)
                        TextButton(
                          onPressed: state.isBusy ||
                                  _emailCtrl.text.trim().isEmpty
                              ? null
                              : () => bloc.add(
                                    AuthSendPasswordResetRequested(
                                      _emailCtrl.text.trim(),
                                    ),
                                  ),
                          child: const Text(
                            'Forgot Password?',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          actions: [
            if (state.isSignedIn)
              TextButton(
                onPressed: state.isBusy
                    ? null
                    : () => bloc.add(const AuthSignOutRequested()),
                child: const Text('Sign Out'),
              ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Close'),
            ),
            if (!state.isSignedIn)
              FilledButton(
                onPressed: state.isBusy ? null : () => _submit(bloc),
                child: state.isBusy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_isRegisterMode ? 'Register & Verify' : 'Sign In'),
              ),
          ],
        );
      },
    );
  }
}
