import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zic_flutter/core/network/api_exception.dart';
import 'package:zic_flutter/core/repositories/auth_repository.dart';
import 'package:zic_flutter/core/session/session.dart';
import 'package:zic_flutter/core/theme/app_theme.dart';
import 'package:zic_flutter/shared/widgets/buttons.dart';

final usernamePattern = RegExp(r'^[a-z0-9._]{3,30}$');
final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? validateUsername(String? v) {
  final value = (v ?? '').trim().toLowerCase();
  if (value.isEmpty) return 'Required';
  if (!usernamePattern.hasMatch(value)) {
    return '3-30 characters: letters, numbers, dots, underscores';
  }
  return null;
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

enum _Availability { unknown, checking, available, taken }

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _fullname = TextEditingController();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  String? _error;
  _Availability _availability = _Availability.unknown;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _fullname.dispose();
    _username.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _onUsernameChanged(String value) {
    _debounce?.cancel();
    final username = value.trim().toLowerCase();
    if (!usernamePattern.hasMatch(username)) {
      setState(() => _availability = _Availability.unknown);
      return;
    }
    setState(() => _availability = _Availability.checking);
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      try {
        final ok = await ref
            .read(authRepositoryProvider)
            .isUsernameAvailable(username);
        if (!mounted || _username.text.trim().toLowerCase() != username) {
          return;
        }
        setState(
          () => _availability = ok
              ? _Availability.available
              : _Availability.taken,
        );
      } catch (_) {
        if (mounted) setState(() => _availability = _Availability.unknown);
      }
    });
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_availability == _Availability.taken) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(sessionProvider.notifier)
          .register(
            fullname: _fullname.text.trim(),
            username: _username.text.trim().toLowerCase(),
            email: _email.text.trim(),
            password: _password.text,
          );
      // The shell switches to the app; this route is popped by the app.
    } catch (e) {
      debugPrint('[auth] failed: $e');
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget? _availabilityIcon() => switch (_availability) {
    _Availability.unknown => null,
    _Availability.checking => const Padding(
      padding: EdgeInsets.all(14),
      child: SizedBox.square(
        dimension: 16,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
    ),
    _Availability.available => const Icon(
      Icons.check_circle,
      color: AppColors.success,
      size: 20,
    ),
    _Availability.taken => const Icon(
      Icons.cancel,
      color: AppColors.danger,
      size: 20,
    ),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Create your account',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 28),
                      TextFormField(
                        controller: _fullname,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.name],
                        decoration: const InputDecoration(hintText: 'Full name'),
                        validator: (v) {
                          final value = (v ?? '').trim();
                          if (value.isEmpty) return 'Required';
                          if (value.length > 50) return 'Too long';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _username,
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.newUsername],
                        onChanged: _onUsernameChanged,
                        decoration: InputDecoration(
                          hintText: 'Username',
                          prefixText: '@',
                          suffixIcon: _availabilityIcon(),
                          helperText: _availability == _Availability.taken
                              ? 'That username is taken'
                              : null,
                          helperStyle: const TextStyle(
                            color: AppColors.danger,
                          ),
                        ),
                        validator: validateUsername,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(hintText: 'Email'),
                        validator: (v) =>
                            _emailPattern.hasMatch((v ?? '').trim())
                            ? null
                            : 'Enter a valid email',
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _password,
                        obscureText: _obscure,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.newPassword],
                        onFieldSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          hintText: 'Password (8+ characters)',
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 20,
                            ),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                        ),
                        validator: (v) => (v ?? '').length < 8
                            ? 'At least 8 characters'
                            : null,
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          style: const TextStyle(color: AppColors.danger),
                        ),
                      ],
                      const SizedBox(height: 24),
                      AppButton(
                        label: 'Create account',
                        onPressed: _submit,
                        loading: _loading,
                        expand: true,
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
