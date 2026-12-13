
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../core/app_colors.dart';
import '../core/language_controller.dart';
import '../services/auth_service.dart';
import '../services/join_service.dart';
import '../widgets/busy_overlay.dart';
import '../widgets/common_widgets.dart';
import 'home_screen.dart';

class JoinWithCodeScreen extends StatefulWidget {
  const JoinWithCodeScreen({super.key});

  @override
  State<JoinWithCodeScreen> createState() =>
      _JoinWithCodeScreenState();
}

class _JoinWithCodeScreenState extends State<JoinWithCodeScreen> {
  final _code = TextEditingController();
  final _msg = TextEditingController();

  MessPreview? _preview;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _msg.dispose();
    super.dispose();
  }

  String _explain(Object e) {
    debugPrint('join error: $e');

    if (e is JoinException) return e.message;

    if (e is TimeoutException) {
      return 'Taking too long. Check your internet and try again.';
    }

    if (e is FirebaseException) {
      if (e.code == 'unavailable') {
        return 'No connection. Check your internet.';
      }

      if (e.code == 'permission-denied') {
        return 'The server did not accept this request. Please try again later.';
      }

      return 'Something went wrong (${e.code}).';
    }

    return 'Something went wrong. Please try again.';
  }

  Future<void> _find() async {
    FocusScope.of(context).unfocus();

    setState(() {
      _error = null;
      _preview = null;
    });

    try {
      final p = await Busy.run(
            () => JoinService.instance.previewCode(_code.text),
      );

      if (mounted) {
        setState(() => _preview = p);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = _explain(e));
      }
    }
  }

  Future<void> _send() async {
    final p = _preview;
    final user = AuthService.instance.currentUser;

    if (p == null || user == null) return;

    try {
      await Busy.run(
            () => JoinService.instance.sendRequest(
          user,
          p,
          message: _msg.text,
        ),
      );

      if (!mounted) return;

      setState(() {
        _preview = null;
        _error = null;
        _code.clear();
        _msg.clear();
      });

      showAppSnack(
        context,
        'Request sent to the admin',
        error: false,
      );
    } catch (e) {
      if (mounted) {
        showAppSnack(context, _explain(e));
      }
    }
  }

  Future<void> _cancel(MyJoinRequest r) async {
    final user = AuthService.instance.currentUser;

    if (user == null) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel request?'),
        content: Text(
          'Your request to join "${r.messName}" will be withdrawn.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Cancel request'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    try {
      await Busy.run(
            () => JoinService.instance.cancel(user, r.id),
      );
    } catch (e) {
      if (mounted) {
        showAppSnack(context, _explain(e));
      }
    }
  }

  /// Admin accept korar por user Enter the Mess button chapbe.
  Future<void> _enter(MyJoinRequest r) async {
    final user = AuthService.instance.currentUser;

    if (user == null) return;

    final nav = Navigator.of(context);

    try {
      await Busy.run(
            () => JoinService.instance.enterMess(user, r.id),
      );

      if (!mounted) return;

      nav.pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const HomeScreen(),
        ),
            (_) => false,
      );
    } catch (e) {
      if (mounted) {
        showAppSnack(context, _explain(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = AuthService.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          GradientHeader(
            child: HeaderTitleRow(
              leading: HeaderIconButton(
                icon: Icons.arrow_back_rounded,
                onTap: () => Navigator.of(context).pop(),
              ),
              title: context.tr('joinCode'),
              subtitle: context.tr('joinCodeSub'),
            ),
          ),
          Expanded(
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: uid == null
                        ? const SizedBox.shrink()
                        : StreamBuilder<List<MyJoinRequest>>(
                      stream: JoinService.instance.watchMine(uid),
                      builder: (context, snap) {
                        final list =
                            snap.data ?? const <MyJoinRequest>[];

                        final open =
                        list.where((r) => r.isOpen).toList();

                        final last =
                        list.isEmpty ? null : list.first;

                        if (open.isNotEmpty) {
                          return _RequestCard(
                            request: open.first,
                            onCancel: () => _cancel(open.first),
                            onEnter: () => _enter(open.first),
                          );
                        }

                        return _form(
                          rejected: (last != null &&
                              last.status == 'rejected')
                              ? last
                              : null,
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _form({MyJoinRequest? rejected}) {
    final p = _preview;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (rejected != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFCE8E9),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'Your last request to "${rejected.messName}" was not accepted'
                  '${(rejected.rejectionReason ?? '').isEmpty ? '.' : ': ${rejected.rejectionReason}'}',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.error,
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        const FieldLabel('MESS CODE'),
        const SizedBox(height: 8),
        TextField(
          controller: _code,
          textAlign: TextAlign.center,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _find(),
          onChanged: (_) {
            if (_preview != null || _error != null) {
              setState(() {
                _preview = null;
                _error = null;
              });
            }
          },
          inputFormatters: [
            FilteringTextInputFormatter.allow(
              RegExp(r'[A-Za-z0-9]'),
            ),
            LengthLimitingTextInputFormatter(6),
            TextInputFormatter.withFunction(
                  (o, n) => n.copyWith(
                text: n.text.toUpperCase(),
              ),
            ),
          ],
          style: const TextStyle(
            fontSize: 28,
            letterSpacing: 8,
            fontWeight: FontWeight.w800,
            color: AppColors.dark,
          ),
          decoration: InputDecoration(
            hintText: '••••••',
            filled: true,
            fillColor: AppColors.fieldFill,
            contentPadding: const EdgeInsets.symmetric(
              vertical: 18,
            ),
            errorText: _error,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: AppColors.mintBorder,
                width: 1.4,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: AppColors.accent,
                width: 1.8,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: AppColors.error,
                width: 1.4,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: AppColors.error,
                width: 1.8,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (p == null)
          PrimaryButton(
            label: 'Find mess',
            onPressed: _find,
          )
        else ...[
          _PreviewCard(p: p),
          const SizedBox(height: 14),
          const FieldLabel('MESSAGE TO ADMIN (OPTIONAL)'),
          const SizedBox(height: 8),
          TextField(
            controller: _msg,
            maxLength: 200,
            minLines: 2,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'e.g. I am a student at Dhaka University',
              filled: true,
              fillColor: AppColors.fieldFill,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: AppColors.mintBorder,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          PrimaryButton(
            label: 'Send join request',
            onPressed: _send,
          ),
        ],
      ],
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.p});

  final MessPreview p;

  String get _gender => switch (p.genderType) {
    'male' => 'Male',
    'female' => 'Female',
    _ => 'Mixed',
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardMint,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.mintBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            p.name,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
          if (p.area.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              p.area,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.muted,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _Chip(_gender),
              _Chip(
                '${p.members} ${p.members == 1 ? 'member' : 'members'}',
              ),
              _Chip(
                '${p.freeSeats} free ${p.freeSeats == 1 ? 'seat' : 'seats'}',
              ),
              if (p.adminName.isNotEmpty)
                _Chip('Admin: ${p.adminName}'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: 10,
      vertical: 5,
    ),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: AppColors.dark,
      ),
    ),
  );
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.request,
    required this.onCancel,
    required this.onEnter,
  });

  final MyJoinRequest request;
  final VoidCallback onCancel;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    final accepted =
        request.status == 'accepted_pending_entry';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.cardMint,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.mintBorder),
      ),
      child: Column(
        children: [
          Icon(
            accepted
                ? Icons.check_circle_rounded
                : Icons.hourglass_top_rounded,
            size: 44,
            color: AppColors.primary,
          ),
          const SizedBox(height: 12),
          Text(
            accepted
                ? 'Request accepted!'
                : 'Waiting for the admin',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            accepted
                ? '"${request.messName}" accepted your request.'
                : 'Your request to join "${request.messName}" has been sent. '
                'You will be able to continue once the admin accepts.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.muted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          if (accepted)
            PrimaryButton(
              label: 'Enter the Mess',
              onPressed: onEnter,
            )
          else
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton(
                onPressed: onCancel,
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  side: const BorderSide(
                    color: AppColors.mintBorder,
                    width: 1.4,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Cancel request',
                  style: TextStyle(
                    color: AppColors.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
