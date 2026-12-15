import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'browser_text_selection.dart';
import 'account_api.dart';
import 'browser_session.dart';
import 'desktop_layout.dart';

typedef MemberSession = ({
  String name,
  String token,
  String refreshToken,
  String memberId,
});

class AccountPage extends StatefulWidget {
  const AccountPage({super.key, required this.register, this.listingTitle});
  final bool register;
  final String? listingTitle;

  static Future<MemberSession?> open(
    BuildContext context, {
    bool register = false,
    String? listingTitle,
  }) => Navigator.of(context).push<MemberSession>(
    MaterialPageRoute(
      builder: (_) =>
          AccountPage(register: register, listingTitle: listingTitle),
    ),
  );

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
      final credentials = await authenticateWithRefresh(
        email.text.trim(),
        password.text,
        name: displayName,
      );
      final token = credentials.token;
      TextInput.finishAutofillContext(shouldSave: true);
      created = register;
      final profile = await openProfile(token, name: displayName);
      if (!created) {
        saveBrowserSession({
          'refreshToken': credentials.refreshToken,
          'token': token,
          'name': profile.name,
          'memberId': profile.memberId,
        });
      }
      if (!mounted) return;
      if (register) {
        setState(() {
          register = false;
          password.clear();
          feedback = 'Account created. Sign in to continue.';
        });
      } else {
        if (ModalRoute.of(context)?.isCurrent == true) {
          Navigator.of(context).pop<MemberSession>((
            name: profile.name,
            token: token,
            refreshToken: credentials.refreshToken,
            memberId: profile.memberId,
          ));
        }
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

  Future<void> forgotPassword() => showDialog<void>(
    context: context,
    builder: (_) => _PasswordResetDialog(
      initialEmail: email.text,
      onRequested: (address) {
        if (!mounted) return;
        setState(() {
          email.text = address;
          password.clear();
          hidden = true;
          feedback = null;
        });
      },
    ),
  );

  void changeMode(bool create) {
    if (create == register || busy) return;
    setState(() {
      register = create;
      password.clear();
      hidden = true;
      feedback = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final desktop = isDesktop(context);
    final title = register ? 'Create account' : 'Sign in';
    final roomy = desktop && MediaQuery.sizeOf(context).height >= 760;
    final accountForm = Align(
      alignment: roomy ? const Alignment(0, -.25) : Alignment.center,
      child: SingleChildScrollView(
        padding: EdgeInsets.all(desktop ? 32 : 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: desktop ? 580 : 420),
          child: AutofillGroup(
            child: Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (desktop)
                    ConstrainedBox(
                      constraints: BoxConstraints(minHeight: roomy ? 66 : 50),
                      child: SegmentedButton<bool>(
                        expandedInsets: EdgeInsets.zero,
                        segments: const [
                          ButtonSegment(
                            value: false,
                            icon: Icon(Icons.person),
                            label: Text('Sign in'),
                          ),
                          ButtonSegment(
                            value: true,
                            icon: Icon(Icons.person_add_outlined),
                            label: Text('Sign up'),
                          ),
                        ],
                        style: SegmentedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          side: BorderSide.none,
                          backgroundColor: const Color(0xffeaf0fc),
                          foregroundColor: const Color(0xff102859),
                          minimumSize: const Size(0, 54),
                          textStyle: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                fontFamily: 'Roboto Home',
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                          selectedBackgroundColor: const Color(0xff0058ed),
                          selectedForegroundColor: Colors.white,
                        ),
                        showSelectedIcon: false,
                        selected: {register},
                        onSelectionChanged: busy
                            ? null
                            : (value) => changeMode(value.single),
                      ),
                    )
                  else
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
                  SizedBox(height: roomy ? 48 : 24),
                  Text(
                    register ? 'Create your account' : 'Welcome back',
                    textAlign: desktop ? TextAlign.center : TextAlign.start,
                    style: desktop
                        ? const TextStyle(
                            fontFamily: 'Roboto Home',
                            fontWeight: FontWeight.w900,
                            fontSize: 38,
                            height: 1.1,
                            color: Color(0xff07194b),
                          )
                        : Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                  ),
                  if (desktop || widget.listingTitle != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      widget.listingTitle != null
                          ? '${register ? "Create an account" : "Sign in"} to message the owner of “${widget.listingTitle}”.'
                          : register
                          ? 'Use your email to join JAYTRIX Connect.'
                          : 'Sign in to your JAYTRIX Connect account.',
                      textAlign: desktop ? TextAlign.center : TextAlign.start,
                      style: const TextStyle(
                        fontFamily: 'Roboto Home',
                        fontSize: 18,
                        color: Color(0xff25385c),
                      ),
                    ),
                  ],
                  SizedBox(height: roomy ? 42 : 22),
                  if (register)
                    TextFormField(
                      key: const ValueKey('name'),
                      controller: name,
                      enabled: !busy,
                      autofillHints: const [AutofillHints.name],
                      textInputAction: TextInputAction.next,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: 'Full name',
                        prefixIcon: desktop
                            ? const Icon(Icons.person_outline)
                            : null,
                      ),
                      maxLength: 80,
                      validator: (v) =>
                          (v ?? '').trim().isEmpty ? 'Enter your name.' : null,
                    ),
                  TextFormField(
                    key: const ValueKey('email'),
                    controller: email,
                    enabled: !busy,
                    autofillHints: [
                      register
                          ? AutofillHints.newUsername
                          : AutofillHints.username,
                    ],
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: 'Email',
                      prefixIcon: desktop
                          ? const Icon(Icons.mail_outline)
                          : null,
                    ),
                    validator: _validateEmail,
                  ),
                  SizedBox(height: roomy ? 18 : 12),
                  TextFormField(
                    key: const ValueKey('password'),
                    controller: password,
                    enabled: !busy,
                    autofillHints: [
                      register
                          ? AutofillHints.newPassword
                          : AutofillHints.password,
                    ],
                    obscureText: hidden,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => submit(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: desktop
                          ? const Icon(Icons.lock_outline)
                          : null,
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
                  if (!register)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: busy ? null : forgotPassword,
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xff004dcf),
                        ),
                        child: const Text('Forgot password?'),
                      ),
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
                    style: desktop
                        ? FilledButton.styleFrom(
                            backgroundColor: const Color(0xff0058ed),
                            foregroundColor: Colors.white,
                            textStyle: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  fontFamily: 'Roboto Home',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 18,
                                ),
                            padding: const EdgeInsets.symmetric(vertical: 17),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          )
                        : null,
                    child: Text(busy ? 'Please wait…' : title),
                  ),
                  if (desktop) ...[
                    const SizedBox(height: 26),
                    const Divider(color: Color(0xffcedbf3), height: 1),
                    const SizedBox(height: 10),
                  ],
                  TextButton(
                    style: desktop
                        ? TextButton.styleFrom(
                            foregroundColor: const Color(0xff004dcf),
                            textStyle: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  fontFamily: 'Roboto Home',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                          )
                        : null,
                    onPressed: busy ? null : () => changeMode(!register),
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
    );
    return Scaffold(
      appBar: desktop ? null : AppBar(title: const Text('JAYTRIX Connect')),
      body: SafeArea(
        child: desktop
            ? DesktopAccountLayout(
                form: Theme(
                  data: Theme.of(context).copyWith(
                    inputDecorationTheme: InputDecorationTheme(
                      labelStyle: const TextStyle(
                        fontSize: 17,
                        color: Color(0xff30466b),
                      ),
                      prefixIconColor: const Color(0xff264885),
                      contentPadding: EdgeInsets.symmetric(
                        vertical: roomy ? 22 : 18,
                        horizontal: 16,
                      ),
                      filled: true,
                      fillColor: const Color(0xfff9fbff),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xffb6c8e4)),
                      ),
                    ),
                  ),
                  child: accountForm,
                ),
              )
            : accountForm,
      ),
    );
  }
}

String? _validateEmail(String? value) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch((value ?? '').trim())
    ? null
    : 'Enter a valid email address.';

Future<void> showAccountPasswordReset(BuildContext context) => showDialog<void>(
  context: context,
  builder: (_) => _PasswordResetDialog(initialEmail: '', onRequested: (_) {}),
);

class _PasswordResetDialog extends StatefulWidget {
  const _PasswordResetDialog({
    required this.initialEmail,
    required this.onRequested,
  });
  final ValueChanged<String> onRequested;
  final String initialEmail;

  @override
  State<_PasswordResetDialog> createState() => _PasswordResetDialogState();
}

class _PasswordResetDialogState extends State<_PasswordResetDialog> {
  final form = GlobalKey<FormState>();
  late String address = widget.initialEmail;
  bool sending = false;
  String? sentTo;
  String? error;

  Future<void> send() async {
    if (sending || !form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      sending = true;
      error = null;
    });
    try {
      final email = address.trim();
      await requestPasswordReset(email);
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        widget.onRequested(email);
        setState(() {
          sending = false;
          address = email;
          sentTo = email;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          sending = false;
          error = e is AccountError
              ? e.message
              : 'Could not reach the service. Check your connection and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => connectAlertDialog(
    scrollable: true,
    backgroundColor: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    icon: sentTo == null
        ? null
        : const CircleAvatar(
            radius: 28,
            backgroundColor: Color(0xffeaf2ff),
            child: Icon(
              Icons.mark_email_read_outlined,
              size: 30,
              color: Color(0xff0058ed),
            ),
          ),
    title: Semantics(
      header: true,
      liveRegion: true,
      child: Text(
        sentTo == null ? 'Reset your password' : 'Check your inbox',
        style: const TextStyle(
          fontFamily: 'Roboto Home',
          fontWeight: FontWeight.w700,
          color: Color(0xff07194b),
        ),
      ),
    ),
    content: SizedBox(
      width: 380,
      child: sentTo != null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(text: 'If there is an account for '),
                      TextSpan(
                        text: sentTo,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const TextSpan(
                        text:
                            ', follow the link in your email to choose a new password.',
                      ),
                    ],
                  ),
                  style: const TextStyle(
                    color: Color(0xff192e50),
                    fontSize: 17,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'If the email hasn’t arrived, check your spam folder or enter a different address.',
                ),
              ],
            )
          : Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Enter your account email to request a password reset link.',
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    autofocus: true,
                    enabled: !sending,
                    initialValue: address,
                    autofillHints: const [AutofillHints.email],
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Account email',
                      prefixIcon: Icon(Icons.mail_outline),
                      border: OutlineInputBorder(),
                    ),
                    validator: _validateEmail,
                    onChanged: (value) => address = value,
                    onFieldSubmitted: (_) => send(),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
    ),
    actions: [
      TextButton(
        onPressed: sentTo == null
            ? () => Navigator.pop(context)
            : () => setState(() => sentTo = null),
        child: Text(
          sentTo != null
              ? 'Change email'
              : sending
              ? 'Close'
              : 'Cancel',
        ),
      ),
      FilledButton(
        onPressed: sentTo != null
            ? () => Navigator.pop(context)
            : sending
            ? null
            : send,
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xff0058ed),
          foregroundColor: Colors.white,
        ),
        child: Text(
          sentTo != null
              ? 'Back to sign in'
              : sending
              ? 'Sending…'
              : 'Send reset link',
        ),
      ),
    ],
  );
}
