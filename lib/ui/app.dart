import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart' show SceneView, ReducedMotionPolicy;
import 'package:material_ui/material_ui.dart';

import '../core/progress.dart';
import '../core/settings.dart';
import '../game/game_controller.dart';
import '../sim/game_sim.dart' show GamePhase;
import 'hud.dart';
import 'screens.dart';
import 'theme.dart';
import 'touch_controls.dart';

class DeadDistrictApp extends StatelessWidget {
  const DeadDistrictApp(this.settings, this.campaign, {super.key});
  final Settings settings;
  final Campaign campaign;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'DEAD DISTRICT',
        debugShowCheckedModeBanner: false,
        theme: Look.theme(),
        home: GameRoot(settings, campaign),
      );
}

/// The 3D view with the interface of the current stage above it.
class GameRoot extends StatefulWidget {
  const GameRoot(this.settings, this.campaign, {super.key});
  final Settings settings;
  final Campaign campaign;

  @override
  State<GameRoot> createState() => _GameRootState();
}

class _GameRootState extends State<GameRoot> with WidgetsBindingObserver {
  late final GameController game = GameController(widget.settings, widget.campaign);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(game.onKey);
    game.load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) game.pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(game.onKey);
    game.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        resizeToAvoidBottomInset: false,
        body: ListenableBuilder(
          listenable: game,
          builder: (context, _) => Stack(
            fit: StackFit.expand,
            children: [
              if (game.world case final w?)
                SceneView(
                  w.scene,
                  cameraBuilder: (_) => game.camera(),
                  onTick: (_, dt) => game.tick(dt),
                  warmUp: true,
                  warmUpExtraNodes: w.latecomers,
                  onWarmUpProgress: (p) => game.progress.value = p.fraction,
                  // The game has its own motion settings; the world never freezes.
                  reducedMotion: ReducedMotionPolicy.ignore,
                  loadingBuilder: (_, _) => const SizedBox.expand(),
                  errorBuilder: (_, e, _) => _Failure(game, '$e'),
                ),
              ValueListenableBuilder(
                valueListenable: game.black,
                builder: (context, v, _) {
                  final cut = game.sim.phase == GamePhase.attract ? game.world?.shotFade ?? 0 : 0.0;
                  return IgnorePointer(child: ColoredBox(color: Colors.black.withValues(alpha: math.max(v, cut).clamp(0, 1).toDouble())));
                },
              ),
              if (game.stage == Stage.playing) ...[
                _AfterIntro(game, child: Stack(fit: StackFit.expand, children: [HidingView(game), TouchControls(game), Hud(game)])),
                CinemaBars(game),
              ],
              if (game.stage == Stage.title) TitleScreen(game),
              if (game.stage case Stage.menu || Stage.map || Stage.briefing || Stage.paused || Stage.over) MenuLayer(game, key: ValueKey(game.stage)),
              if (game.stage == Stage.loading) _Loading(game),
              if (game.stage == Stage.failed) _Failure(game, game.failure ?? ''),
            ],
          ),
        ),
      );
}

/// Keeps the controls away until the opening shot has landed.
class _AfterIntro extends StatelessWidget {
  const _AfterIntro(this.game, {required this.child});
  final GameController game;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: game.pulse,
        child: child,
        builder: (context, child) {
          final hidden = (game.world?.crane ?? 0) > .05;
          return IgnorePointer(
            ignoring: hidden,
            child: AnimatedOpacity(opacity: hidden ? 0 : 1, duration: const Duration(milliseconds: 420), child: child),
          );
        },
      );
}

/// Letterbox during the opening crane shot.
class CinemaBars extends StatelessWidget {
  const CinemaBars(this.game, {super.key});
  final GameController game;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: ListenableBuilder(
          listenable: game.pulse,
          builder: (context, _) {
            final on = (game.world?.crane ?? 0) > .05;
            final h = on ? MediaQuery.sizeOf(context).height * .11 : 0.0;
            Widget bar(Alignment a) => Align(alignment: a, child: AnimatedContainer(duration: const Duration(milliseconds: 420), curve: Curves.easeOut, height: h, color: Colors.black));
            return Stack(children: [bar(Alignment.topCenter), bar(Alignment.bottomCenter)]);
          },
        ),
      );
}

class _Loading extends StatelessWidget {
  const _Loading(this.game);
  final GameController game;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Look.ink,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GameTitle(width: 230),
              const SizedBox(height: 18),
              SizedBox(
                width: 230,
                child: ValueListenableBuilder(
                  valueListenable: game.progress,
                  builder: (_, v, _) => LinearProgressIndicator(value: v == 0 ? null : v, minHeight: 3, backgroundColor: Look.line, color: Look.accent),
                ),
              ),
              const SizedBox(height: 10),
              Text(game.strings.loading, style: Look.body.copyWith(color: Look.ash)),
            ],
          ),
        ),
      );
}

class _Failure extends StatelessWidget {
  const _Failure(this.game, this.detail);
  final GameController game;
  final String detail;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Look.ink,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(game.strings.loadError, textAlign: TextAlign.center, style: Look.heading),
                const SizedBox(height: 10),
                Text(detail, textAlign: TextAlign.center, maxLines: 6, overflow: TextOverflow.ellipsis, style: Look.small.copyWith(color: Look.ash)),
              ],
            ),
          ),
        ),
      );
}
