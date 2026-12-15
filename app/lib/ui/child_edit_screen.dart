import 'dart:async';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../l10n/gen/app_localizations.dart';
import '../onboarding/onboarding_answers.dart';
import '../services.dart';
import 'avatar_badge.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'onboarding/labels.dart';
import 'safar_theme.dart';

Future<bool?> openChildEdit(BuildContext context, ChildSummary child) {
  return Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(builder: (_) => ChildEditScreen(child: child)),
  );
}

class ChildEditScreen extends StatefulWidget {
  const ChildEditScreen({super.key, required this.child});

  final ChildSummary child;

  @override
  State<ChildEditScreen> createState() => _ChildEditScreenState();
}

class _ChildEditScreenState extends State<ChildEditScreen> {
  static const _avatars = ['fox', 'owl', 'panda', 'robot', 'star'];
  static const _languages = [
    'urdu',
    'english',
    'punjabi',
    'pashto',
    'sindhi',
    'other',
  ];

  late final TextEditingController _name;
  late DateTime _dob;
  late DateTime _originalDob;
  late String? _avatar;
  late List<String> _homeLanguages;

  bool _updateConsent = false;
  bool _consentAudio = false;
  bool _consentVideo = false;
  bool _consentTeacher = false;

  bool _saving = false;
  ApiErrorKind? _errorKind;
  String? _generalError;
  final _fieldErrors = <String, String>{};

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.child.name);
    _dob = DateTime.tryParse(widget.child.dateOfBirth) ?? DateTime(2018, 1, 1);
    _originalDob = _dob;
    _avatar = widget.child.avatar;
    _homeLanguages = List<String>.from(widget.child.homeLanguages);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob,
      firstDate: DateTime(now.year - 13, 1, 1),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(() {
        _dob = DateTime(picked.year, picked.month, picked.day);
        _fieldErrors.remove('date_of_birth');
      });
    }
  }

  void _toggleLanguage(String lang) {
    setState(() {
      if (_homeLanguages.contains(lang)) {
        _homeLanguages.remove(lang);
      } else {
        _homeLanguages.add(lang);
      }
      _fieldErrors.remove('home_languages');
    });
  }

  bool _validateLocally(AppLocalizations l10n) {
    final errors = <String, String>{};
    if (_name.text.trim().isEmpty) {
      errors['name'] = l10n.onbChildNameRequired;
    }
    if (_dob != _originalDob && !isSupportedAge(_dob, DateTime.now())) {
      errors['date_of_birth'] = l10n.onbDobOutOfRange;
    }
    if (_homeLanguages.isEmpty) {
      errors['home_languages'] = l10n.onbLanguagesRequired;
    }
    if (errors.isNotEmpty) {
      setState(() {
        _fieldErrors
          ..clear()
          ..addAll(errors);
        _errorKind = null;
        _generalError = null;
      });
      return false;
    }
    return true;
  }

  Future<void> _save() async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context);
    if (!_validateLocally(l10n)) return;

    final services = ServicesScope.of(context);
    final patch = <String, dynamic>{};
    final trimmedName = _name.text.trim();
    if (trimmedName != widget.child.name) patch['name'] = trimmedName;
    if (_dob != _originalDob) patch['date_of_birth'] = isoDate(_dob);
    if (_avatar != widget.child.avatar) patch['avatar'] = _avatar;
    final origLangs = widget.child.homeLanguages;
    if (_homeLanguages.length != origLangs.length ||
        !_homeLanguages.every(origLangs.contains)) {
      patch['home_languages'] = _homeLanguages;
    }

    if (patch.isEmpty && !_updateConsent) {
      Navigator.of(context).pop(false);
      return;
    }

    setState(() {
      _saving = true;
      _errorKind = null;
      _generalError = null;
      _fieldErrors.clear();
    });

    try {
      if (patch.isNotEmpty) {
        await services.api.updateChild(widget.child.id, patch);
      }
      if (_updateConsent) {
        await services.api.updateConsent(
          widget.child.id,
          audio: _consentAudio,
          video: _consentVideo,
          teacherShare: _consentTeacher,
        );
      }
      await services.children.refresh();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorKind = e.kind;
        if (e.kind == ApiErrorKind.validation) {
          for (final fe in e.fieldErrors) {
            final field = fe.path.isEmpty ? 'general' : fe.path.first;
            final translated = translatedOnboardingError(l10n, fe);
            final msg =
                translated ??
                (fe.message.startsWith('Value error, ')
                    ? fe.message.substring('Value error, '.length)
                    : fe.message);
            if (field == 'general') {
              _generalError = msg;
            } else {
              _fieldErrors[field] = msg;
            }
          }
          if (_fieldErrors.isEmpty && _generalError == null) {
            _generalError = l10n.onbSubmitNeedsLook;
          }
        } else if (e.kind == ApiErrorKind.forbidden || e.statusCode == 404) {
          _generalError = l10n.accessChangedError;
        } else {
          _generalError = apiErrorMessage(l10n, e);
        }
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _returnToList() async {
    final services = ServicesScope.of(context);
    services.children.stopPlaying();
    unawaited(services.children.refresh());
    if (mounted) Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final accessChanged = _errorKind == ApiErrorKind.forbidden;
    final offline = _errorKind == ApiErrorKind.network;

    return ColorBlocksPage(
      title: l10n.editProfileTitle,
      subtitle: Text(widget.child.name),
      onBack: _saving ? null : Navigator.of(context).pop,
      maxWidth: 620,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafarPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.onbReviewChild,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const Key('edit-child-name'),
                  controller: _name,
                  enabled: !_saving,
                  decoration: InputDecoration(
                    labelText: l10n.onbChildNameTitle,
                    errorText: _fieldErrors['name'],
                  ),
                  onChanged: (_) {
                    if (_fieldErrors.containsKey('name')) {
                      setState(() => _fieldErrors.remove('name'));
                    }
                  },
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.onbReviewDob,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const Key('edit-child-dob'),
                  onPressed: _saving ? null : _pickDob,
                  icon: const Icon(Icons.calendar_today_rounded),
                  label: Text(isoDate(_dob)),
                ),
                if (_fieldErrors['date_of_birth'] case final msg?) ...[
                  const SizedBox(height: 6),
                  Text(
                    msg,
                    key: const Key('edit-dob-error'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  l10n.onbReviewAvatar,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final key in _avatars)
                      ChoiceChip(
                        key: Key('edit-avatar-$key'),
                        avatar: AvatarBadge(
                          avatar: key,
                          size: 28,
                          monochrome: true,
                        ),
                        label: Text(l10n.avatar(key)),
                        selected: _avatar == key,
                        onSelected: _saving
                            ? null
                            : (_) => setState(() => _avatar = key),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.onbReviewLanguages,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final lang in _languages)
                      FilterChip(
                        key: Key('edit-lang-$lang'),
                        label: Text(l10n.language(lang)),
                        selected: _homeLanguages.contains(lang),
                        onSelected: _saving
                            ? null
                            : (_) => _toggleLanguage(lang),
                      ),
                  ],
                ),
                if (_fieldErrors['home_languages'] case final msg?) ...[
                  const SizedBox(height: 6),
                  Text(
                    msg,
                    key: const Key('edit-languages-error'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          SafarPanel(
            color: SafarColors.lavender,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  key: const Key('edit-consent-toggle'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.editConsentSection),
                  subtitle: Text(l10n.editConsentHelp),
                  value: _updateConsent,
                  onChanged: _saving
                      ? null
                      : (v) => setState(() => _updateConsent = v),
                ),
                if (_updateConsent) ...[
                  CheckboxListTile(
                    key: const Key('edit-consent-audio'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.onbConsentAudio),
                    value: _consentAudio,
                    onChanged: _saving
                        ? null
                        : (v) => setState(() => _consentAudio = v ?? false),
                  ),
                  CheckboxListTile(
                    key: const Key('edit-consent-video'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.onbConsentVideo),
                    value: _consentVideo,
                    onChanged: _saving
                        ? null
                        : (v) => setState(() => _consentVideo = v ?? false),
                  ),
                  CheckboxListTile(
                    key: const Key('edit-consent-teacher'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.onbConsentTeacher),
                    value: _consentTeacher,
                    onChanged: _saving
                        ? null
                        : (v) => setState(() => _consentTeacher = v ?? false),
                  ),
                ],
              ],
            ),
          ),
          if (_generalError case final msg?) ...[
            const SizedBox(height: 12),
            SafarNotice(msg, key: const Key('edit-general-error'), error: true),
          ],
          const SizedBox(height: 16),
          if (accessChanged)
            BigButton(
              key: const Key('edit-return-children'),
              label: l10n.returnToChildren,
              onPressed: _returnToList,
            )
          else
            BigButton(
              key: const Key('edit-child-save'),
              label: offline ? l10n.reconnectAndSave : l10n.editProfileSave,
              busy: _saving,
              busyLabel: l10n.onbSaving,
              onPressed: _save,
            ),
        ],
      ),
    );
  }
}
