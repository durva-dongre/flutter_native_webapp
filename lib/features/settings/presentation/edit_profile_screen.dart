import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/gallery/gallery_models.dart' show initialsOf;
import '../../../domain/progress/progress_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/app_icon.dart';
import '../../../shared/widgets/app_primary_button.dart';
import '../controllers/profile_form_controller.dart';
import '../services/profile_settings_actions.dart';

/// The profile's language code (`en`) as its name (`English`). An unknown value
/// is shown as it is.
String languageName(String code) =>
    const {
      'en': 'English',
      'hi': 'Hindi',
      'kn': 'Kannada',
      'mr': 'Marathi',
      'pa': 'Punjabi',
    }[code.trim().toLowerCase()] ??
    code;

/// The language in the field: its English name in an English app, its own
/// script in any other (the copy sheet writes "हिंदी"), so no English word stays
/// in a Hindi screen.
String _languageText(BuildContext context, String code) {
  if (Localizations.localeOf(context).languageCode == 'en') {
    return languageName(code);
  }
  if (code == 'hi') return 'हिंदी';
  return AppConstants.supportedLanguages
      .firstWhere(
        (l) => l.code == code,
        orElse: () => AppConstants.supportedLanguages.first,
      )
      .nativeLabel;
}

/// Figma "98XXXXXX21": only the first and last 2 digits show. With no number, or
/// too few digits, nothing shows. The Worker's `98******68` is masked already.
String maskPhone(String phone) {
  if (phone.contains('*')) return phone.replaceAll('*', 'X');
  final d = phone.replaceAll(RegExp(r'\D'), '');
  if (d.length < 5) return '•' * (d.length < 4 ? 10 : d.length);
  return '${d.substring(0, 2)}${'X' * (d.length - 4)}${d.substring(d.length - 2)}';
}

/// Figma "Edit Profile Form/mobile" (M-ME-03), opened by "Edit profile" on Me.
// "Save and continue" is on only after a change.
// shortcut: only the language can be changed. The name and the sibling question
// are read only until the backend takes them.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({this.wide = false, super.key});

  /// Desktop (Figma ME-03): only the card, for the right column of Me.
  final bool wide;

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _form = ProfileFormController();
  String _phone = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await const ProfileSettingsActions().load(ref);
      if (!mounted) return;
      setState(() {
        _form.sync(
          activeProfile: s.activeProfile,
          learnerState: s.learnerState,
        );
        _phone = s.activeProfile?.phone ?? '';
      });
    } catch (e) {
      // The form stays empty: the student can still go back.
      debugPrint('Failed to load profile for Edit profile: $e');
    }
    await _loadPhone();
  }

  /// The masked number comes from the Worker. Without it the field shows dots.
  Future<void> _loadPhone() async {
    try {
      final profile = await ref.read(progressRepositoryProvider).getProfile();
      if (!mounted || profile.phone.isEmpty) return;
      setState(() => _phone = profile.phone);
    } catch (e) {
      debugPrint('Failed to load the phone number: $e');
    }
  }

  Future<void> _save(String? name, String? language) async {
    await const ProfileSettingsActions().save(
      ref,
      name: name,
      language: language,
    );
    if (mounted) context.go(AppRoutes.me);
  }

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => EditProfileForm(
    firstName: _form.firstName,
    lastName: _form.lastName,
    language: _form.languageValue,
    phone: _phone,
    onBack: () => context.go(AppRoutes.me),
    onSave: _save,
    wide: widget.wide,
  );
}

class EditProfileForm extends StatefulWidget {
  const EditProfileForm({
    required this.firstName,
    required this.lastName,
    required this.language,
    required this.onBack,
    this.onSave,
    this.phone = '',
    this.wide = false,
    super.key,
  });

  /// Desktop (Figma ME-03 "Profile Card/desktop", edit state): a 350 wide card.
  final bool wide;

  final TextEditingController firstName;
  final TextEditingController lastName;
  final String language;
  final String phone;
  final VoidCallback onBack;

  /// Gets only what changed (null for the rest). Throws if it could not save.
  final Future<void> Function(String? name, String? language)? onSave;

  @override
  State<EditProfileForm> createState() => _EditProfileFormState();
}

class _EditProfileFormState extends State<EditProfileForm> {
  static const _secondary = Color(0xFF6E6E7A);
  static const _readOnlyFill = Color(0xFFEEEEF1);
  static final _readOnlyBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: AppTheme.borderColor),
  );
  bool _saving = false;
  late String _name;
  late String _savedLanguage;
  late String _language;

  @override
  void initState() {
    super.initState();
    // The form may open before the profile is read: the saved values are the
    // first ones it is given.
    _name = _fullName;
    _savedLanguage = _language = AppConstants.languageCodeFor(widget.language);
    widget.firstName.addListener(_rebuild);
    widget.lastName.addListener(_rebuild);
  }

  // The screen loads the profile after the form opens, then rebuilds it: the
  // saved name and language are the loaded ones. A language the student picked
  // and has not saved yet stays.
  @override
  void didUpdateWidget(EditProfileForm old) {
    super.didUpdateWidget(old);
    _name = _fullName;
    final saved = AppConstants.languageCodeFor(widget.language);
    if (_language == _savedLanguage) _language = saved;
    _savedLanguage = saved;
  }

  @override
  void dispose() {
    widget.firstName.removeListener(_rebuild);
    widget.lastName.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() => setState(() {});

  String get _fullName => [
    widget.firstName.text.trim(),
    widget.lastName.text.trim(),
  ].where((v) => v.isNotEmpty).join(' ');

  bool get _canSave =>
      !_saving &&
      widget.onSave != null &&
      _fullName.isNotEmpty &&
      (_fullName != _name || _language != _savedLanguage);

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.onSave!(
        _fullName == _name ? null : _fullName,
        _language == _savedLanguage ? null : _language,
      );
    } catch (e) {
      debugPrint('Failed to save profile: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.editProfileSaveFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (widget.wide) return _wideCard(l);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkResponse(
                  key: const ValueKey('edit-back'),
                  onTap: widget.onBack,
                  child: Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEEEEF1),
                      shape: BoxShape.circle,
                    ),
                    child: const AppIcon(AppIcons.arrowLeft, size: 24),
                  ),
                ),
                const SizedBox(height: 8),
                _header(),
                const SizedBox(height: 16),
                Text(l.settingsPersonal, style: AppText.heading()),
                const SizedBox(height: 16),
                _field(l.settingsFirstName, widget.firstName),
                const SizedBox(height: 16),
                _field(l.settingsLastName, widget.lastName),
                const SizedBox(height: 16),
                _dropdown(
                  l.settingsLanguage,
                  _languageText(context, _language),
                ),
                const SizedBox(height: 16),
                _siblingQuestion(),
                const SizedBox(height: 16),
                _phone(),
                const SizedBox(height: 16),
                AppPrimaryButton(
                  label: l.editUpdate,
                  tall: true,
                  onPressed: _canSave ? _save : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Figma ME-03: padding 24, gap 16; avatar 48; fields with an 18 / 24 label and
  // an 18 / 27 value in a 12 radius box (padding 16 x 12); a 56 high button.
  Widget _wideCard(AppLocalizations l) {
    TextStyle t18(Color c, {FontWeight? w, double line = 27}) =>
        AppText.bodyLarge(
          color: c,
        ).copyWith(fontSize: 18, height: line / 18, fontWeight: w);
    Widget label(String text) =>
        Text(text, style: t18(_secondary, w: FontWeight.w500, line: 24));
    final box = BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppTheme.borderColor),
    );
    Widget field(String text, TextEditingController c) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        label(text),
        const SizedBox(height: 4),
        TextField(
          controller: c,
          enabled: false,
          style: t18(_secondary),
          decoration: InputDecoration(
            filled: true,
            fillColor: _readOnlyFill,
            disabledBorder: _readOnlyBorder,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppTheme.borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppTheme.borderColor),
            ),
          ),
        ),
      ],
    );
    Widget radio(String text, bool on) => Opacity(
      opacity: 0.5,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            key: ValueKey('sibling-$text${on ? '-on' : ''}'),
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(
                color: on ? const Color(0xFF5B5BD6) : const Color(0xFFC3C3CC),
                width: 2,
              ),
            ),
            child: on
                ? Container(
                    width: 14,
                    height: 14,
                    decoration: const BoxDecoration(
                      color: Color(0xFF5B5BD6),
                      shape: BoxShape.circle,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Text(text, style: t18(on ? AppTheme.textColor : _secondary)),
        ],
      ),
    );
    const gap = SizedBox(height: 24);
    return Container(
      key: const ValueKey('me-profile-card'),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListenableBuilder(
            listenable: Listenable.merge([widget.firstName, widget.lastName]),
            builder: (context, _) => Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Color(0xFFE8E8FB),
                    shape: BoxShape.circle,
                  ),
                  // R-60: initials, never a photo of the student.
                  child: Text(
                    initialsOf(
                      '${widget.firstName.text} ${widget.lastName.text}',
                    ),
                    style: t18(
                      const Color(0xFF3E3EA8),
                    ).copyWith(fontSize: 20, height: 30 / 20),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.editProfile,
                        style: t18(
                          AppTheme.textColor,
                          w: FontWeight.w500,
                          line: 24,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l.editProfileSubtitle,
                        style: AppText.body(color: _secondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          gap,
          Text(
            l.settingsPersonal,
            style: AppText.heading().copyWith(fontSize: 22, height: 32 / 22),
          ),
          gap,
          field(l.settingsFirstName, widget.firstName),
          gap,
          field(l.settingsLastName, widget.lastName),
          gap,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              label(l.settingsLanguage),
              const SizedBox(height: 4),
              PopupMenuButton<String>(
                key: const ValueKey('edit-language'),
                enabled: !_saving,
                onSelected: (code) => setState(() => _language = code),
                itemBuilder: (_) => [
                  for (final lang in AppConstants.supportedLanguages)
                    PopupMenuItem(
                      value: lang.code,
                      child: Text(lang.nativeLabel),
                    ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: box,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _languageText(context, _language),
                          style: t18(AppTheme.textColor),
                        ),
                      ),
                      const Icon(Icons.keyboard_arrow_down_rounded, size: 24),
                    ],
                  ),
                ),
              ),
            ],
          ),
          gap,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              label(l.settingsSibling),
              const SizedBox(height: 4),
              Row(
                children: [
                  radio(l.settingsNo, true),
                  const SizedBox(width: 16),
                  radio(l.settingsYes, false),
                ],
              ),
            ],
          ),
          gap,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              label(l.settingsPhone),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: box,
                      child: Text(
                        maskPhone(widget.phone),
                        style: t18(AppTheme.textColor),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l.settingsVerified,
                          style: AppText.body(color: _secondary),
                        ),
                        const SizedBox(width: 4),
                        const AppIcon(
                          AppIcons.successSolid,
                          size: 16,
                          color: AppTheme.successGreen,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          gap,
          SizedBox(
            height: 56,
            child: AppPrimaryButton(
              label: l.editUpdate,
              tall: true,
              labelStyle: t18(Colors.white, w: FontWeight.w500, line: 24),
              onPressed: _canSave ? _save : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() => ListenableBuilder(
    listenable: Listenable.merge([widget.firstName, widget.lastName]),
    builder: (context, _) => Row(
      children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: Color(0xFFE8E8FB),
            shape: BoxShape.circle,
          ),
          // R-60: initials, never a photo of the student.
          child: Text(
            initialsOf('${widget.firstName.text} ${widget.lastName.text}'),
            style: AppText.body(color: const Color(0xFF3E3EA8)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.editProfile, style: AppText.title()),
              const SizedBox(height: 2),
              Text(
                context.l10n.editProfileSubtitle,
                style: AppText.caption(color: _secondary),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _label(String text) =>
      Text(text, style: AppText.label(color: _secondary));

  BoxDecoration get _box => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(12),
    border: Border.all(color: AppTheme.borderColor),
  );

  Widget _field(String label, TextEditingController c) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _label(label),
      const SizedBox(height: 4),
      TextField(
        controller: c,
        enabled: false,
        style: AppText.body(color: _secondary),
        decoration: InputDecoration(
          filled: true,
          fillColor: _readOnlyFill,
          disabledBorder: _readOnlyBorder,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppTheme.borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppTheme.borderColor),
          ),
        ),
      ),
    ],
  );

  Widget _dropdown(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _label(label),
      const SizedBox(height: 4),
      PopupMenuButton<String>(
        key: const ValueKey('edit-language'),
        enabled: !_saving,
        onSelected: (code) => setState(() => _language = code),
        itemBuilder: (_) => [
          for (final l in AppConstants.supportedLanguages)
            PopupMenuItem(value: l.code, child: Text(l.nativeLabel)),
        ],
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: _box,
          child: Row(
            children: [
              Expanded(child: Text(value, style: AppText.body())),
              const Icon(Icons.keyboard_arrow_down_rounded, size: 24),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _siblingQuestion() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(context.l10n.settingsSibling, style: AppText.label()),
      const SizedBox(height: 8),
      Row(
        children: [
          _radio(context.l10n.settingsNo, true),
          const SizedBox(width: 24),
          _radio(context.l10n.settingsYes, false),
        ],
      ),
    ],
  );

  Widget _radio(String label, bool on) => Opacity(
    opacity: 0.5,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            key: ValueKey('sibling-$label${on ? '-on' : ''}'),
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(
                color: on ? const Color(0xFF5B5BD6) : const Color(0xFFC3C3CC),
                width: 2,
              ),
            ),
            child: on
                ? Container(
                    width: 14,
                    height: 14,
                    decoration: const BoxDecoration(
                      color: Color(0xFF5B5BD6),
                      shape: BoxShape.circle,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Text(label, style: AppText.body()),
        ],
      ),
    ),
  );

  // The Worker sends no phone number yet, so it stays hidden until it does.
  Widget _phone() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _label(context.l10n.settingsPhone),
      const SizedBox(height: 4),
      Container(
        height: 44,
        width: double.infinity,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: _box,
        child: Text(maskPhone(widget.phone), style: AppText.body()),
      ),
      const SizedBox(height: 4),
      Text(
        '${context.l10n.settingsVerified} ✓',
        style: AppText.caption(color: AppTheme.successGreen),
      ),
    ],
  );
}
