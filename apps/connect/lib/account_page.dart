import 'package:flutter/material.dart';
import 'account_api.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({
    super.key,
    required this.register,
    required this.homeBuilder,
  });
  final bool register;
  final Widget Function(String name, String token, String memberId) homeBuilder;
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  late bool register = widget.register;
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false, hidden = true;
  String? feedback;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      feedback = null;
    });
    bool created = false;
    try {
      final displayName = register ? name.text.trim() : null;
      final token = await authenticate(
        email.text.trim(),
        password.text,
        name: displayName,
      );
      created = register;
      final profile = await openProfile(token, name: displayName);
      if (!mounted) return;
      if (register) {
        setState(() {
          register = false;
          password.clear();
          feedback = 'Account created. Sign in to continue.';
        });
      } else {
        final home = widget.homeBuilder(profile.name, token, profile.memberId);
        Navigator.of(
          context,
        ).pushReplacement(MaterialPageRoute(builder: (_) => home));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (created) {
          register = false;
          password.clear();
          feedback =
              'Your account was created. Sign in to finish opening your profile.';
        } else {
          feedback = error is AccountError
              ? error.message
              : 'Could not reach the service. Check your connection and try again.';
        }
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = register ? 'Create account' : 'Sign in';
    return Scaffold(
      appBar: AppBar(title: const Text('JAYTRIX Connect')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ClipOval(
                        child: Image.asset(
                          'assets/jaytrix-official-icon.png',
                          width: 52,
                          height: 52,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      register ? 'Create your account' : 'Welcome back',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 22),
                    if (register)
                      TextFormField(
                        controller: name,
                        enabled: !busy,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Full name',
                        ),
                        maxLength: 80,
                        validator: (v) => (v ?? '').trim().isEmpty
                            ? 'Enter your name.'
                            : null,
                      ),
                    TextFormField(
                      controller: email,
                      enabled: !busy,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      decoration: const InputDecoration(labelText: 'Email'),
                      validator: (v) =>
                          RegExp(
                            r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                          ).hasMatch((v ?? '').trim())
                          ? null
                          : 'Enter a valid email address.',
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: password,
                      enabled: !busy,
                      obscureText: hidden,
                      onFieldSubmitted: (_) => submit(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        suffixIcon: IconButton(
                          tooltip: hidden ? 'Show password' : 'Hide password',
                          onPressed: () => setState(() => hidden = !hidden),
                          icon: Icon(
                            hidden
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (v) => (v ?? '').isEmpty
                          ? 'Enter your password.'
                          : register && v!.length < 8
                          ? 'Use at least 8 characters.'
                          : null,
                    ),
                    if (feedback != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(feedback!),
                        ),
                      ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: busy ? null : submit,
                      child: Text(busy ? 'Please wait…' : title),
                    ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              register = !register;
                              password.clear();
                              feedback = null;
                            }),
                      child: Text(
                        register
                            ? 'Already have an account? Sign in'
                            : 'New to Connect? Create account',
                      ),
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
