// File: lib/widgets/busy_overlay.dart
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../core/app_colors.dart';

/// ব্যবহার:  await Busy.run(() => AuthService.instance.signOut());
class Busy {
  Busy._();
  static final ValueNotifier<int> _count = ValueNotifier<int>(0);
  static bool get isBusy => _count.value > 0;

  static Future<T> run<T>(
      Future<T> Function() task, {
        Duration timeout = const Duration(seconds: 45), // চিরকাল spinner আটকে থাকবে না
      }) async {
    FocusManager.instance.primaryFocus?.unfocus();
    _count.value++;
    try {
      return await task().timeout(timeout);
    } finally {
      _count.value--;
    }
  }
}

/// Android back button loading এর সময় বন্ধ রাখে।
class _BackBlocker with WidgetsBindingObserver {
  @override
  Future<bool> didPopRoute() async => Busy.isBusy;
}

final _blocker = _BackBlocker();
bool _blockerAdded = false;

class BusyHost extends StatelessWidget {
  const BusyHost({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!_blockerAdded) {
      WidgetsBinding.instance.addObserver(_blocker);
      _blockerAdded = true;
    }
    return Stack(
      children: [
        child,
        ValueListenableBuilder<int>(
          valueListenable: Busy._count,
          builder: (_, n, _) {
            if (n == 0) return const SizedBox.shrink();
            return Positioned.fill(
              child: Stack(
                children: [
                  BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                    child: const ModalBarrier(
                      dismissible: false,
                      color: Color(0x66000000), // সব tap আটকায়
                    ),
                  ),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const SizedBox(
                        width: 34,
                        height: 34,
                        child: CircularProgressIndicator(
                          strokeWidth: 3.2,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}