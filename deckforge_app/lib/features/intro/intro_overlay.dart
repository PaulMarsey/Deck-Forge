import 'dart:async';

import 'package:deckforge/features/intro/intro_painter.dart';
import 'package:deckforge/features/intro/intro_scene.dart';
import 'package:deckforge/features/intro/intro_timeline.dart';
import 'package:deckforge/l10n/app_localizations.dart';
import 'package:deckforge/theme/lab_colors.dart';
import 'package:deckforge/theme/lab_motion.dart';
import 'package:deckforge/theme/lab_shapes.dart';
import 'package:flutter/material.dart';

/// The opening sequence, covering the app until it finishes.
///
/// A tap anywhere skips straight to the end. When the phone asks for less
/// motion, the finished frame shows briefly with nothing moving. With
/// [freezeAt] set, it holds that frame and never finishes, for screenshots.
class IntroOverlay extends StatefulWidget {
  /// Creates the opening.
  const IntroOverlay({required this.onFinished, this.freezeAt, super.key});

  /// Called once the opening has faded away.
  final VoidCallback onFinished;

  /// A point on the 0–1 timeline to hold, or null to play.
  final double? freezeAt;

  @override
  State<IntroOverlay> createState() => _IntroOverlayState();
}

class _IntroOverlayState extends State<IntroOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _run = AnimationController(vsync: this);
  late final AnimationController _exit = AnimationController(vsync: this);
  Timer? _hold;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _run.addStatusListener(_onRunStatus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final motion = LabMotion.of(context);
    _exit.duration = resolveMotion(context, motion.introExit);
    final freeze = widget.freezeAt;
    if (freeze != null) {
      _run.value = freeze;
    } else if (MediaQuery.disableAnimationsOf(context)) {
      // The hold starts before the jump to the end, so reaching the end
      // doesn't finish early.
      _hold = Timer(motion.introHold, _finish);
      _run.value = 1;
    } else {
      _run.duration = motion.intro;
      unawaited(_run.forward());
    }
  }

  void _onRunStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && widget.freezeAt == null) {
      if (_hold == null) _finish();
    }
  }

  void _skip() {
    if (widget.freezeAt != null) return;
    if (_run.value < 1) {
      _run.value = 1;
    } else {
      _finish();
    }
  }

  void _finish() {
    if (!mounted || _exit.isAnimating || _exit.isCompleted) return;
    if (_exit.duration == Duration.zero) {
      widget.onFinished();
      return;
    }
    unawaited(
      _exit.forward().then((_) {
        if (mounted) widget.onFinished();
      }),
    );
  }

  @override
  void dispose() {
    _hold?.cancel();
    _run
      ..removeStatusListener(_onRunStatus)
      ..dispose();
    _exit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = LabColors.of(context);
    return FadeTransition(
      opacity: ReverseAnimation(_exit),
      child: Semantics(
        label: AppLocalizations.of(context).introSemantics,
        button: true,
        onTap: _skip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _skip,
          child: ExcludeSemantics(
            child: Stack(
              fit: StackFit.expand,
              children: [
                RepaintBoundary(
                  child: CustomPaint(
                    painter: IntroPainter(
                      scene: IntroScene.from(colors),
                      progress: _run,
                    ),
                    isComplex: true,
                    willChange: true,
                  ),
                ),
                _IntroTitle(progress: _run),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The name, flickering on like a lamp warming up.
class _IntroTitle extends StatelessWidget {
  const _IntroTitle({required this.progress});

  final Animation<double> progress;

  @override
  Widget build(BuildContext context) {
    final colors = LabColors.of(context);
    final shapes = LabShapes.of(context);
    final style = Theme.of(context).textTheme.displayMedium?.copyWith(
      color: colors.glowCore,
      shadows: [
        Shadow(color: colors.glow, blurRadius: shapes.gutter),
        Shadow(color: colors.glow, blurRadius: shapes.gutter * 3),
      ],
    );
    final title = Text(
      AppLocalizations.of(context).appTitle,
      style: style,
      textAlign: TextAlign.center,
    );
    return Align(
      alignment: const Alignment(0, -0.8),
      child: AnimatedBuilder(
        animation: progress,
        builder: (context, child) =>
            Opacity(opacity: IntroBeats(progress.value).title, child: child),
        child: title,
      ),
    );
  }
}
