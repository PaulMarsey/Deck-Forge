import 'package:deckforge/app/launch_options.dart';
import 'package:deckforge/features/intro/intro_overlay.dart';
import 'package:material_ui/material_ui.dart';

/// Shows the opening over the app once each time the app starts.
class IntroGate extends StatefulWidget {
  /// Creates the gate around [child].
  const IntroGate({required this.launch, required this.child, super.key});

  /// How the app was opened, which can turn the opening off or freeze it.
  final LaunchOptions launch;

  /// The app.
  final Widget child;

  @override
  State<IntroGate> createState() => _IntroGateState();
}

class _IntroGateState extends State<IntroGate> {
  /// Whether the opening has already played since the app started.
  static bool _playedThisLaunch = false;

  late bool _showing = !widget.launch.introOff && !_playedThisLaunch;

  void _finished() {
    _playedThisLaunch = true;
    setState(() => _showing = false);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_showing)
          IntroOverlay(
            onFinished: _finished,
            freezeAt: widget.launch.introFreezeAt,
          ),
      ],
    );
  }
}
