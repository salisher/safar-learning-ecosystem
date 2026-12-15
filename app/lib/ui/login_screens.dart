import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../auth/phone.dart';
import '../config.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'safar_theme.dart';

/// Phone OTP sign-in: phone number → code. One question per screen.
class LoginFlow extends StatefulWidget {
  const LoginFlow({super.key});

  @override
  State<LoginFlow> createState() => _LoginFlowState();
}

class _LoginFlowState extends State<LoginFlow> {
  String? _phone;
  String? _devCode;
  String? _lastNumber;

  @override
  Widget build(BuildContext context) {
    final phone = _phone;
    if (phone == null) {
      return PhoneScreen(
        initialNumber: _lastNumber,
        onCodeSent: (phone, devCode) => setState(() {
          _phone = phone;
          _lastNumber = phone;
          _devCode = devCode;
        }),
      );
    }
    return CodeScreen(
      phone: phone,
      devCode: _devCode,
      onChangeNumber: () => setState(() {
        _phone = null;
        _devCode = null;
      }),
    );
  }
}

class PhoneScreen extends StatefulWidget {
  const PhoneScreen({super.key, required this.onCodeSent, this.initialNumber});

  final String? initialNumber;

  /// [phone] is normalised (+923…); [devCode] is non-null only from a development
  /// server.
  final void Function(String phone, String? devCode) onCodeSent;

  @override
  State<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends State<PhoneScreen> {
  late final _controller = TextEditingController(text: widget.initialNumber);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final phone = normalizePakistaniMobile(_controller.text);
    if (phone == null) {
      setState(() => _error = l10n.loginPhoneInvalid);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ServicesScope.of(context).auth.requestCode(phone);
      if (mounted) widget.onCodeSent(phone, result.devCode);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e.kind == ApiErrorKind.validation
            ? l10n.loginPhoneInvalid
            : apiErrorMessage(l10n, e),
      );
    } on Object {
      if (mounted) setState(() => _error = l10n.errorGeneric);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _LoginPage(
      title: l10n.loginPhonePrompt,
      icon: Icons.phone_rounded,
      color: SafarColors.mint,
      children: [
        Semantics(
          container: true,
          explicitChildNodes: true,
          child: TextField(
            key: const Key('phone-field'),
            controller: _controller,
            readOnly: _busy,
            autofillHints: const [AutofillHints.telephoneNumber],
            keyboardType: TextInputType.phone,
            // Digits read left-to-right in Urdu too.
            textDirection: TextDirection.ltr,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9+ \-]')),
            ],
            style: const TextStyle(fontSize: 28, letterSpacing: 2),
            decoration: InputDecoration(
              labelText: l10n.loginPhoneLabel,
              hintText: '03XX XXXXXXX',
              hintTextDirection: TextDirection.ltr,
              errorText: _error,
              errorMaxLines: 3,
            ),
            onSubmitted: (_) => _submit(),
          ),
        ),
        const SizedBox(height: 18),
        BigButton(
          key: const Key('send-code'),
          label: l10n.loginSendCode,
          busy: _busy,
          busyLabel: l10n.loginSending,
          onPressed: _submit,
        ),
        if (AppConfig.showDevCode) ...[
          const SizedBox(height: 12),
          ExpansionTile(
            key: const Key('dev-accounts'),
            tilePadding: EdgeInsets.zero,
            title: Text(l10n.devAccounts),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final (role, label, phone) in [
                    ('guardian', l10n.devAccountGuardian, '03000000010'),
                    ('teacher', l10n.devAccountTeacher, '03000000003'),
                    ('therapist', l10n.devAccountTherapist, '03000000002'),
                    ('admin', l10n.devAccountAdmin, '03000000001'),
                  ])
                    ActionChip(
                      key: Key('dev-account-$role'),
                      label: Text(label),
                      onPressed: _busy
                          ? null
                          : () {
                              _controller.text = phone;
                              setState(() => _error = null);
                            },
                    ),
                ],
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class CodeScreen extends StatefulWidget {
  const CodeScreen({
    super.key,
    required this.phone,
    required this.onChangeNumber,
    this.devCode,
  });

  final String phone;
  final String? devCode;
  final VoidCallback onChangeNumber;

  @override
  State<CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends State<CodeScreen> {
  final _controller = TextEditingController();
  bool _busy = false;
  bool _resending = false;
  bool _resent = false;
  String? _error;
  late String? _devCode = widget.devCode;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final code = _controller.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _error = l10n.loginCodeInvalid);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _resent = false;
    });
    try {
      // On success the app swaps this screen for home (AuthController notifies).
      await ServicesScope.of(context).auth.verifyCode(widget.phone, code);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(
        () => _error = switch (e.kind) {
          ApiErrorKind.unauthorized ||
          ApiErrorKind.validation => l10n.loginWrongCode,
          _ => apiErrorMessage(l10n, e),
        },
      );
    } on Object {
      if (mounted) setState(() => _error = l10n.errorGeneric);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _resending = true;
      _resent = false;
      _error = null;
    });
    try {
      final result = await ServicesScope.of(context).auth
          .requestCode(widget.phone);
      if (!mounted) return;
      _controller.clear();
      setState(() {
        _devCode = result.devCode;
        _resent = true;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = apiErrorMessage(l10n, error));
    } on Object {
      if (mounted) setState(() => _error = l10n.errorGeneric);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _resending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final devCode = _devCode;
    return _LoginPage(
      title: l10n.loginCodeLabel,
      subtitle: l10n.loginCodePrompt(ltrIsolate(widget.phone)),
      icon: Icons.sms_rounded,
      color: SafarColors.lavender,
      children: [
        Semantics(
          container: true,
          explicitChildNodes: true,
          child: TextField(
            key: const Key('code-field'),
            controller: _controller,
            readOnly: _busy,
            autofillHints: const [AutofillHints.oneTimeCode],
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(fontSize: 28, letterSpacing: 4),
            decoration: InputDecoration(
              labelText: l10n.loginCodeField,
              counterText: '',
              errorText: _error,
              errorMaxLines: 3,
            ),
            onSubmitted: (_) => _submit(),
          ),
        ),
        if (AppConfig.showDevCode && devCode != null) ...[
          const SizedBox(height: 12),
          Text(
            l10n.loginDevCode(ltrIsolate(devCode)),
            key: const Key('dev-code'),
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.tertiary),
          ),
        ],
        if (_resent) ...[
          const SizedBox(height: 12),
          SafarNotice(l10n.loginResent),
        ],
        const SizedBox(height: 16),
        BigButton(
          key: const Key('verify-code'),
          label: l10n.loginVerify,
          busy: _busy && !_resending,
          busyLabel: l10n.loginChecking,
          onPressed: _busy ? null : _submit,
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            TextButton(
              key: const Key('resend-code'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: _busy ? null : _resend,
              child: Semantics(
                liveRegion: _resending,
                child: Text(_resending ? l10n.loginSending : l10n.loginResend),
              ),
            ),
            TextButton(
              key: const Key('change-number'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: _busy ? null : widget.onChangeNumber,
              child: Text(l10n.loginChangeNumber),
            ),
          ],
        ),
      ],
    );
  }
}

class _LoginPage extends StatelessWidget {
  const _LoginPage({
    required this.title,
    required this.icon,
    required this.color,
    required this.children,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ColorBlocksPage(
    title: title,
    subtitle: subtitle == null ? null : Text(subtitle!),
    maxWidth: 520,
    body: SafarPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (MediaQuery.sizeOf(context).height >= 680 &&
              MediaQuery.viewInsetsOf(context).bottom == 0) ...[
            SafarMark(icon, color),
            const SizedBox(height: 20),
          ],
          ...children,
        ],
      ),
    ),
  );
}
