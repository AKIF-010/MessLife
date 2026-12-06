// File: lib/screens/shared_info_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'bazar_screen.dart';
import 'chats_screen.dart';
import 'daily_screen.dart';
import 'dashboard_screen.dart';
import 'requests_screen.dart';

// ───────── Model ─────────

class _Info {
  _Info({
    required this.id,
    required this.label,
    required this.company,
    required this.details,
    this.password = '',
  });

  final int id;
  String label;
  String company;
  String details;
  String password;
}

class _Template {
  const _Template({
    required this.emoji,
    required this.title,
    required this.label,
    required this.companyHint,
    required this.detailsHint,
    this.hasPassword = false,
  });

  final String emoji;
  final String title;
  final String label;
  final String companyHint;
  final String detailsHint;
  final bool hasPassword;
}

const _templates = <_Template>[
  _Template(
    emoji: '📶',
    title: 'WiFi',
    label: 'WiFi',
    companyHint: 'e.g. Link3',
    detailsHint: 'Network: name',
    hasPassword: true,
  ),
  _Template(
    emoji: '📱',
    title: 'Mobile Banking',
    label: 'Mobile Banking',
    companyHint: 'e.g. bKash',
    detailsHint: '01712-345678',
  ),
  _Template(
    emoji: '⚡',
    title: 'Electricity',
    label: 'Electricity',
    companyHint: 'e.g. DESCO',
    detailsHint: 'Account: 1234567890',
  ),
  _Template(
    emoji: '🔥',
    title: 'Gas',
    label: 'Gas',
    companyHint: 'e.g. Titas Gas',
    detailsHint: 'Customer: 9876543210',
  ),
];

// ───────── Screen ─────────

class SharedInfoScreen extends StatefulWidget {
  const SharedInfoScreen({super.key});

  @override
  State<SharedInfoScreen> createState() => _SharedInfoScreenState();
}

class _SharedInfoScreenState extends State<SharedInfoScreen> {
  final _scroll = ScrollController();
  final _label = TextEditingController();
  final _company = TextEditingController();
  final _details = TextEditingController();
  final _password = TextEditingController();

  bool _formOpen = false;
  bool _showPassword = false; // eye toggle
  bool _hasPasswordField = false;
  int? _editingId;
  int? _templateIndex;
  int _nextId = 5;

  // Sample data until it is stored in Firestore.
  final List<_Info> _items = [
    _Info(
      id: 1,
      label: 'WiFi',
      company: 'Link3',
      details: 'Network: MessLife',
      password: 'MessLife2026@',
    ),
    _Info(
      id: 2,
      label: 'Electricity',
      company: 'DESCO',
      details: 'Account: 1234567890',
    ),
    _Info(
      id: 3,
      label: 'Mobile Banking',
      company: 'bKash',
      details: '01712-345678',
    ),
    _Info(
      id: 4,
      label: 'Gas',
      company: 'Titas Gas',
      details: 'Customer: 9876543210',
    ),
  ];

  bool get _editing => _editingId != null;

  bool get _canSave =>
      _label.text.trim().isNotEmpty && _details.text.trim().isNotEmpty;

  @override
  void dispose() {
    _scroll.dispose();
    _label.dispose();
    _company.dispose();
    _details.dispose();
    _password.dispose();
    super.dispose();
  }

  // ── actions ──

  void _clearForm() {
    _label.clear();
    _company.clear();
    _details.clear();
    _password.clear();
    _showPassword = false;
    _hasPasswordField = false;
    _editingId = null;
    _templateIndex = null;
  }

  void _toggleForm() {
    setState(() {
      if (_formOpen) {
        _clearForm();
        _formOpen = false;
      } else {
        _clearForm();
        _formOpen = true;
      }
    });
  }

  void _pickTemplate(int i) {
    final t = _templates[i];
    setState(() {
      _templateIndex = i;
      _label.text = t.label;
      _hasPasswordField = t.hasPassword;
      if (!t.hasPassword) _password.clear();
    });
  }

  void _startEdit(_Info item) {
    setState(() {
      _clearForm();
      _formOpen = true;
      _editingId = item.id;
      _label.text = item.label;
      _company.text = item.company;
      _details.text = item.details;
      _password.text = item.password;
      _hasPasswordField = item.password.isNotEmpty;
      _templateIndex = _templates.indexWhere(
            (t) => t.label.toLowerCase() == item.label.toLowerCase(),
      );
      if (_templateIndex == -1) _templateIndex = null;
    });
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  void _save() {
    if (!_canSave) return;
    final label = _label.text.trim();
    final company = _company.text.trim();
    final details = _details.text.trim();
    final password = _hasPasswordField ? _password.text.trim() : '';

    setState(() {
      if (_editing) {
        final item = _items.firstWhere((e) => e.id == _editingId);
        item
          ..label = label
          ..company = company
          ..details = details
          ..password = password;
      } else {
        _items.add(_Info(
          id: _nextId++,
          label: label,
          company: company,
          details: details,
          password: password,
        ));
      }
      _clearForm();
      _formOpen = false;
    });

    _snack(_editing ? 'Information updated' : 'Added to board');
  }

  Future<void> _delete(_Info item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Delete information?',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        content: Text(
          '${item.label} · ${item.company.isEmpty ? item.details : item.company} '
              'will be removed for everyone.',
          style: const TextStyle(color: MessLifeColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: MessLifeColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _items.removeWhere((e) => e.id == item.id);
      if (_editingId == item.id) {
        _clearForm();
        _formOpen = false;
      }
    });
  }

  Future<void> _copy(_Info item) async {
    final text = StringBuffer(item.details);
    if (item.password.isNotEmpty) text.write('\nPassword: ${item.password}');
    await Clipboard.setData(ClipboardData(text: text.toString()));
    if (mounted) _snack('Copied');
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void _go(Widget screen) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => screen),
          (route) => route.isFirst,
    );
  }

  void _onNav(int index) {
    switch (index) {
      case 0:
        Navigator.of(context).popUntil((route) => route.isFirst);
      case 1:
        _go(const DailyScreen());
      case 2:
        _go(const RequestsScreen());
      case 3:
        _go(const ChatsScreen());
      case 4:
        _go(const BazarScreen());
    }
  }

  // ── build ──

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: buildMessLifeTheme(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
        child: Scaffold(
          backgroundColor: MessLifeColors.background,
          body: Column(
            children: [
              const _Header(),
              Expanded(
                child: ListView(
                  controller: _scroll,
                  padding: EdgeInsets.zero,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
                      child: _ToggleButton(open: _formOpen, onTap: _toggleForm),
                    ),
                    if (_formOpen) _form(),
                    _list(),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
              // "Home" is highlighted because Shared Info opens from Home.
              DashboardBottomNavigation(selectedIndex: 0, onSelected: _onNav),
            ],
          ),
        ),
      ),
    );
  }

  Widget _form() {
    final t = _templateIndex == null ? null : _templates[_templateIndex!];

    return Container(
      width: double.infinity,
      color: MessLifeColors.paleGreen.withValues(alpha: 0.7),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionLabel('QUICK TEMPLATES'),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 3.6,
            children: [
              for (var i = 0; i < _templates.length; i++)
                _TemplateChip(
                  template: _templates[i],
                  selected: _templateIndex == i,
                  onTap: () => _pickTemplate(i),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Field(
                  caption: 'LABEL',
                  controller: _label,
                  hint: 'e.g. Gas bill',
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Field(
                  caption: 'COMPANY',
                  controller: _company,
                  hint: t?.companyHint ?? 'e.g. DESCO',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Field(
            caption: 'DETAILS',
            controller: _details,
            hint: t?.detailsHint ?? 'Account number, phone or other details',
            onChanged: (_) => setState(() {}),
          ),
          if (_hasPasswordField) ...[
            const SizedBox(height: 12),
            _Field(
              caption: 'PASSWORD',
              controller: _password,
              hint: 'Password',
              obscure: !_showPassword,
              suffix: IconButton(
                splashRadius: 18,
                icon: Icon(
                  _showPassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 19,
                  color: MessLifeColors.textSecondary,
                ),
                onPressed: () =>
                    setState(() => _showPassword = !_showPassword),
              ),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: _canSave ? _save : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: MessLifeColors.primary,
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFFC3D8CE),
                disabledForegroundColor: const Color(0xFF5E7B80),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Text(_editing ? 'Save Changes' : 'Add to Board'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _list() {
    if (_items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(
          child: Text(
            'Nothing shared yet. Tap "Add Information" to start.',
            textAlign: TextAlign.center,
            style: TextStyle(color: MessLifeColors.textSecondary),
          ),
        ),
      );
    }
    return Container(
      color: MessLifeColors.background,
      child: Column(
        children: [
          for (var i = 0; i < _items.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: MessLifeColors.border),
            _InfoRow(
              item: _items[i],
              onEdit: () => _startEdit(_items[i]),
              onCopy: () => _copy(_items[i]),
              onDelete: () => _delete(_items[i]),
            ),
          ],
        ],
      ),
    );
  }
}

// ───────── Pieces ─────────

class _Header extends StatelessWidget {
  const _Header();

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
            MediaQuery.paddingOf(context).top + 16,
            16,
            22,
          ),
          child: Row(
            children: [
              Material(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => Navigator.of(context).maybePop(),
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
              const Expanded(
                child: Text(
                  'Shared Info',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Green "Add Information" when closed, dark "Cancel" when the form is open.
class _ToggleButton extends StatelessWidget {
  const _ToggleButton({required this.open, required this.onTap});
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: open ? MessLifeColors.navy : MessLifeColors.primary,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: (open ? MessLifeColors.navy : MessLifeColors.primary)
                .withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: SizedBox(
            height: 52,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  open ? Icons.close_rounded : Icons.add_rounded,
                  color: Colors.white,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Text(
                  open ? 'Cancel' : 'Add Information',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.7,
      color: MessLifeColors.textSecondary,
    ),
  );
}

class _TemplateChip extends StatelessWidget {
  const _TemplateChip({
    required this.template,
    required this.selected,
    required this.onTap,
  });

  final _Template template;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF7FBFA),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? MessLifeColors.primary : MessLifeColors.border,
            width: selected ? 1.6 : 1.2,
          ),
        ),
        child: Row(
          children: [
            Text(template.emoji, style: const TextStyle(fontSize: 15)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                template.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: MessLifeColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.caption,
    required this.controller,
    required this.hint,
    this.onChanged,
    this.obscure = false,
    this.suffix,
  });

  final String caption;
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final bool obscure;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder b(Color c, [double w = 1.2]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: w),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel(caption),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscure,
          onChanged: onChanged,
          style: const TextStyle(
            fontSize: 13.5,
            color: MessLifeColors.textPrimary,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              fontSize: 13,
              color: MessLifeColors.textSecondary,
              fontWeight: FontWeight.w400,
            ),
            isDense: true,
            filled: true,
            fillColor: const Color(0xFFF7FBFA),
            suffixIcon: suffix,
            contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            border: b(MessLifeColors.border),
            enabledBorder: b(MessLifeColors.border),
            focusedBorder: b(MessLifeColors.primary, 1.6),
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.item,
    required this.onEdit,
    required this.onCopy,
    required this.onDelete,
  });

  final _Info item;
  final VoidCallback onEdit;
  final VoidCallback onCopy;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: MessLifeColors.paleGreen,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.assignment_outlined,
              size: 18,
              color: MessLifeColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: MessLifeColors.textSecondary,
                  ),
                ),
                if (item.company.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(
                      item.company,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: MessLifeColors.primary,
                      ),
                    ),
                  ),
                const SizedBox(height: 2),
                Text(
                  item.details,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: MessLifeColors.textPrimary,
                  ),
                ),
                if (item.password.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text.rich(
                      TextSpan(
                        text: 'Password: ',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: MessLifeColors.textSecondary,
                        ),
                        children: [
                          TextSpan(
                            text: item.password,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: MessLifeColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _ActionButton(icon: Icons.edit_outlined, onTap: onEdit),
          const SizedBox(width: 6),
          _ActionButton(icon: Icons.copy_rounded, onTap: onCopy),
          const SizedBox(width: 2),
          InkWell(
            customBorder: const CircleBorder(),
            onTap: onDelete,
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Icon(
                Icons.close_rounded,
                size: 18,
                color: MessLifeColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MessLifeColors.paleGreen,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(icon, size: 16, color: MessLifeColors.primary),
        ),
      ),
    );
  }
}