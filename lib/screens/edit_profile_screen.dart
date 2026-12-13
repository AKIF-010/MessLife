// File: lib/screens/edit_profile_screen.dart
import 'package:firebase_auth/firebase_auth.dart' show FirebaseException;
import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/language_controller.dart';
import '../services/auth_service.dart';
import '../services/user_service.dart';
import '../widgets/busy_overlay.dart';
import '../widgets/common_widgets.dart';
import '../widgets/phone_field.dart';
import 'dashboard_screen.dart' show MessLifeColors, RingsOverlay;

/// Opened from Settings -> Edit Profile. Everything here is saved to
/// users/{uid} (private), public_profiles/{uid}, and - when the user is in a
/// mess - to the copy other members can see (messes/{id}/members/{uid}).
///
/// Not editable here: email (sign-in), gender (plan 4.7: only with no mess and
/// no pending request, with a cooldown) and photo (Cloudinary, coming later).
/// Returns true to the caller when something was saved.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  static const _religions = [
    'islam',
    'hinduism',
    'christianity',
    'buddhism',
    'other',
  ];
  static const _bloods = ['A+', 'A-', 'B+', 'B-', 'O+', 'O-', 'AB+', 'AB-'];
  static const _occupations = [
    'student',
    'job',
    'business',
    'freelance',
    'other',
  ];
  static const _occupationLabels = {
    'student': 'Student',
    'job': 'Professional',
    'business': 'Business',
    'freelance': 'Freelancer',
    'other': 'Other',
  };
  static const _occupationIcons = {
    'student': Icons.school_outlined,
    'job': Icons.work_outline_rounded,
    'business': Icons.apartment_outlined,
    'freelance': Icons.laptop_mac_outlined,
    'other': Icons.account_circle_outlined,
  };
  static const _relations = [
    'father',
    'mother',
    'sibling',
    'spouse',
    'friend',
    'guardian',
    'other',
  ];
  static const int _minYear = 1950;

  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emNameCtrl = TextEditingController();
  final _emPhoneCtrl = TextEditingController();
  Country _phoneCountry = kBangladesh;
  Country _emCountry = kBangladesh;

  bool _loading = true;
  bool _loadFailed = false;
  bool _saving = false;
  bool _occError = false;

  int _day = 15;
  int _month = 1;
  int _year = 2000;
  String? _religion;
  String? _blood;
  String? _occupation;
  String? _relation;

  String _initialSig = '';

  /// Youngest allowed birth year (user must be at least 15, like registration).
  int get _maxYear => DateTime.now().year - 15;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _emNameCtrl.dispose();
    _emPhoneCtrl.dispose();
    super.dispose();
  }

  String _sig() => [
    _nameCtrl.text.trim(),
    _phoneCountry.iso,
    _phoneCtrl.text.trim(),
    '$_day-$_month-$_year',
    _religion ?? '',
    _blood ?? '',
    _occupation ?? '',
    _emNameCtrl.text.trim(),
    _emCountry.iso,
    _emPhoneCtrl.text.trim(),
    _relation ?? '',
  ].join('|');

  bool get _dirty => _sig() != _initialSig;

  bool get _emergencyStarted =>
      _emNameCtrl.text.trim().isNotEmpty ||
          _emPhoneCtrl.text.trim().isNotEmpty ||
          _relation != null;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    final user = AuthService.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    Map<String, dynamic>? d;
    try {
      d = await UserService.instance.getUser(user.uid);
    } catch (_) {
      d = null;
    }
    if (!mounted) return;
    if (d == null) {
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
      return;
    }

    _emailCtrl.text = (d['email'] as String?) ?? user.email ?? '';
    final name = '${d['first_name'] ?? ''} ${d['last_name'] ?? ''}'.trim();
    _nameCtrl.text = name.isNotEmpty ? name : (user.displayName ?? '');

    final p = d['phone'];
    if (p is String) {
      final parts = PhoneRules.fromE164(p);
      if (parts != null) {
        _phoneCountry = parts.$1;
        _phoneCtrl.text = parts.$2;
      }
    }

    final bd = d['birth_day'];
    final bm = d['birth_month'];
    final by = d['birth_year'];
    if (bd is num && bm is num && by is num) {
      _day = bd.toInt();
      _month = bm.toInt();
      _year = by.toInt().clamp(_minYear, _maxYear);
    }

    final bg = d['blood_group'];
    if (bg is String && _bloods.contains(bg)) _blood = bg;
    final rl = d['religion'];
    if (rl is String && _religions.contains(rl)) _religion = rl;
    final ot = d['occupation_type'];
    if (ot is String && _occupations.contains(ot)) _occupation = ot;

    final em = d['emergency_contact'];
    if (em is Map) {
      _emNameCtrl.text = '${em['name'] ?? ''}';
      final rel = em['relation'];
      if (rel is String && _relations.contains(rel)) _relation = rel;
      final ep = em['phone'];
      if (ep is String) {
        final parts = PhoneRules.fromE164(ep);
        if (parts != null) {
          _emCountry = parts.$1;
          _emPhoneCtrl.text = parts.$2;
        }
      }
    }

    setState(() {
      _loading = false;
      _initialSig = _sig();
    });
  }

  // ---------- actions ----------

  Future<void> _onBack() async {
    if (_saving) return;
    if (!_dirty) {
      Navigator.of(context).pop(false);
      return;
    }
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('Your changes have not been saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.of(context).pop(false);
  }

  Future<void> _pickDob() async {
    final last = DateTime(_maxYear, 12, 31);
    var initial = DateTime(_year, _month, _day);
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(_minYear),
      lastDate: last,
      initialDatePickerMode: DatePickerMode.year,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _day = picked.day;
      _month = picked.month;
      _year = picked.year;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    final ok = _formKey.currentState!.validate();
    setState(() => _occError = _occupation == null);
    if (!ok || _occupation == null) return;

    final user = AuthService.instance.currentUser;
    if (user == null) return;

    if (!_dirty) {
      Navigator.of(context).pop(false);
      return;
    }

    Map<String, String>? emergency;
    if (_emergencyStarted) {
      emergency = {
        'name': _emNameCtrl.text.trim(),
        'phone': PhoneRules.toE164(_emCountry, _emPhoneCtrl.text)!,
        'relation': _relation!,
      };
    }

    final edit = ProfileEdit(
      fullName: _nameCtrl.text.trim(),
      phone: PhoneRules.toE164(_phoneCountry, _phoneCtrl.text)!,
      birthDay: _day,
      birthMonth: _month,
      birthYear: _year,
      bloodGroup: _blood,
      religion: _religion,
      occupationType: _occupation!,
      occupationLabel: _occupationLabels[_occupation]!,
      emergency: emergency,
    );

    setState(() => _saving = true);
    try {
      await Busy.run(() => UserService.instance.updateProfile(user, edit));
      if (!mounted) return;
      showAppSnack(context, 'Profile updated', error: false);
      Navigator.of(context).pop(true);
    } on FirebaseException catch (e) {
      if (!mounted) return;
      showAppSnack(
        context,
        e.code == 'permission-denied'
            ? 'Not allowed. Publish the latest Firestore rules and try again.'
            : context.tr('errSave'),
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(context, context.tr('errSave'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        backgroundColor: MessLifeColors.background,
        body: Column(
          children: [
            _Header(onBack: _onBack),
            Expanded(child: _body(context)),
            if (!_loading && !_loadFailed) _bottomBar(context),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: MessLifeColors.primary),
      );
    }
    if (_loadFailed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 38,
                color: MessLifeColors.primary,
              ),
              const SizedBox(height: 12),
              const Text(
                "Couldn't load your profile",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'Check your connection and try again.',
                style: TextStyle(color: MessLifeColors.textSecondary),
              ),
              const SizedBox(height: 14),
              OutlinedButton(onPressed: _load, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    return Form(
      key: _formKey,
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                children: [
                  _personalCard(context),
                  _phoneCard(context),
                  _bloodCard(context),
                  _religionCard(context),
                  _occupationCard(context),
                  _emergencyCard(context),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _personalCard(BuildContext context) {
    final monthName = context.tr('month$_month');
    return SectionCard(
      title: context.tr('regPersonal'),
      child: Column(
        children: [
          AppTextField(
            label: context.tr('fullNameReq'),
            hint: context.tr('fullNameHint'),
            controller: _nameCtrl,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.name],
            validator: (v) => (v?.trim().length ?? 0) < 2
                ? context.tr('nameRequired')
                : null,
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: context.tr('emailLabel'),
            hint: '',
            controller: _emailCtrl,
            readOnly: true,
            suffix: const Icon(
              Icons.lock_outline_rounded,
              size: 18,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: FieldLabel(context.tr('dob')),
          ),
          const SizedBox(height: 6),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _pickDob,
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.mintBorder, width: 1.2),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '$_day $monthName $_year',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.dark,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 18,
                    color: AppColors.muted,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _phoneCard(BuildContext context) {
    return SectionCard(
      title: context.tr('regContact'),
      child: PhoneField(
        label: context.tr('phoneNumberLabel'),
        controller: _phoneCtrl,
        country: _phoneCountry,
        onCountryChanged: (c) => setState(() => _phoneCountry = c),
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.telephoneNumber],
      ),
    );
  }

  Widget _bloodCard(BuildContext context) {
    return SectionCard(
      title: context.tr('bloodGroup'),
      trailing: Text(
        context.tr('optional'),
        style: const TextStyle(fontSize: 11, color: AppColors.muted),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final b in _bloods)
            ChoiceTile(
              label: b,
              center: true,
              width: 54,
              selected: _blood == b,
              // Tap again to clear (optional).
              onTap: () => setState(() => _blood = _blood == b ? null : b),
            ),
        ],
      ),
    );
  }

  Widget _religionCard(BuildContext context) {
    return SectionCard(
      title: context.tr('religion'),
      trailing: Text(
        context.tr('optional'),
        style: const TextStyle(fontSize: 11, color: AppColors.muted),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final w = (c.maxWidth - 8) / 2;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in _religions)
                ChoiceTile(
                  label: context.tr('rel_$r'),
                  width: w,
                  selected: _religion == r,
                  onTap: () =>
                      setState(() => _religion = _religion == r ? null : r),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _occupationCard(BuildContext context) {
    return SectionCard(
      title: context.tr('iAmA'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, c) {
              final w = (c.maxWidth - 8) / 2;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final o in _occupations)
                    ChoiceTile(
                      label: context.tr('occ_$o'),
                      icon: _occupationIcons[o],
                      width: w,
                      selected: _occupation == o,
                      onTap: () => setState(() {
                        _occupation = o;
                        _occError = false;
                      }),
                    ),
                ],
              );
            },
          ),
          if (_occError)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                context.tr('occRequired'),
                style: const TextStyle(color: AppColors.error, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  Widget _emergencyCard(BuildContext context) {
    return SectionCard(
      title: context.tr('emergency'),
      trailing: Text(
        context.tr('optional'),
        style: const TextStyle(fontSize: 11, color: AppColors.muted),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: AppTextField(
                  label: context.tr('name'),
                  hint: context.tr('emNameHint'),
                  controller: _emNameCtrl,
                  textInputAction: TextInputAction.next,
                  validator: (v) =>
                  _emergencyStarted && (v?.trim().isEmpty ?? true)
                      ? context.tr('fieldRequired')
                      : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FieldLabel(context.tr('relation')),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: _relation,
                      isExpanded: true,
                      hint: Text(
                        context.tr('select'),
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 14,
                        ),
                      ),
                      items: [
                        for (final r in _relations)
                          DropdownMenuItem(
                            value: r,
                            child: Text(
                              context.tr('relf_$r'),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() => _relation = v),
                      validator: (v) => _emergencyStarted && v == null
                          ? context.tr('fieldRequired')
                          : null,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 16,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppColors.mintBorder,
                            width: 1.2,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppColors.accent,
                            width: 1.8,
                          ),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppColors.error,
                            width: 1.2,
                          ),
                        ),
                        focusedErrorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppColors.error,
                            width: 1.8,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          PhoneField(
            label: context.tr('phoneNumberLabel'),
            controller: _emPhoneCtrl,
            country: _emCountry,
            onCountryChanged: (c) => setState(() => _emCountry = c),
            isRequired: () => _emergencyStarted,
            requiredKey: 'fieldRequired',
            textInputAction: TextInputAction.done,
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        12 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: AppColors.mintBorder.withValues(alpha: 0.8)),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: PrimaryButton(
            label: 'Save Changes',
            loading: _saving,
            onPressed: _saving ? null : _save,
          ),
        ),
      ),
    );
  }
}

// ───────── Header (same look as Settings) ─────────

class _Header extends StatelessWidget {
  const _Header({required this.onBack});
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: MessLifeColors.headerGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      clipBehavior: Clip.antiAlias,
      child: RingsOverlay(
        alignment: const Alignment(0.95, 0.1),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(context).top + 28,
            16,
            20,
          ),
          child: Row(
            children: [
              Material(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: onBack,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2),
                      ),
                    ),
                    child: const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              const Text(
                'Edit Profile',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}