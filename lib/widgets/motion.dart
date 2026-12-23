import 'package:flutter/material.dart';

/// Motion-szabályok egy helyen:
/// feedback 100 ms alatt, kész 300 ms alatt, 150–300 ms ease-out,
/// spring jelleg ~1,5% overshootal, press touchdownra 95% scale,
/// stagger 40–70 ms, disableAnimations (reduced motion) tisztelete.
class Motion {
  static const feedback = Duration(milliseconds: 100);
  static const standard = Duration(milliseconds: 240);
  static const done = Duration(milliseconds: 300);
  static const curve = Curves.easeOutCubic;
  // Spring jellegű, enyhe túllövéssel.
  static const spring = Curves.easeOutBack;

  static bool reduced(BuildContext context) =>
      MediaQuery.of(context).disableAnimations;

  static Duration dur(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;
}

/// Nyomásra 95%-ra zsugorodik touchdownkor, felengedésre visszarugózik.
class PressScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const PressScale({super.key, required this.child, this.onTap});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down ? 0.95 : 1.0,
        duration: Motion.dur(context, Motion.feedback),
        curve: Motion.curve,
        child: widget.child,
      ),
    );
  }
}

/// Lista-elem belépése: fade + 8px emelkedés, indexenként 50 ms stagger.
class StaggerIn extends StatefulWidget {
  final int index;
  final Widget child;
  const StaggerIn({super.key, required this.index, required this.child});

  @override
  State<StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<StaggerIn> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    final delay = Duration(milliseconds: 50 * widget.index.clamp(0, 8));
    Future.delayed(delay, () {
      if (mounted) setState(() => _shown = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (Motion.reduced(context)) return widget.child;
    return AnimatedOpacity(
      opacity: _shown ? 1 : 0,
      duration: Motion.standard,
      curve: Motion.curve,
      child: AnimatedSlide(
        offset: _shown ? Offset.zero : const Offset(0, 0.04),
        duration: Motion.standard,
        curve: Motion.curve,
        child: widget.child,
      ),
    );
  }
}

/// Loading skeleton a tartalom alakjával (nem spinner).
class TodoSkeleton extends StatelessWidget {
  const TodoSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.surfaceContainerHighest;
    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(8),
          ),
        );
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          bar(160, 28),
          const SizedBox(height: 24),
          for (var i = 0; i < 3; i++) ...[
            Row(children: [
              bar(56, 20),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [bar(180, 16), const SizedBox(height: 8), bar(120, 14)],
              ),
            ]),
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }
}
