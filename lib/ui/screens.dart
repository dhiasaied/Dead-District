import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/progress.dart';
import '../core/strings.dart';
import '../game/game_controller.dart';
import '../sim/district.dart';
import '../sim/game_sim.dart';
import 'city_map.dart';
import 'icons.dart';
import 'layout_editor.dart';
import 'parental.dart';
import 'settings_screen.dart';
import 'theme.dart';
import 'touch_controls.dart';

class TitleScreen extends StatelessWidget {
  const TitleScreen(this.game, {super.key});
  final GameController game;

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    return Semantics(
      button: true,
      label: game.strings.tapToStart,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: game.begin,
        child: SidePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              GameTitle(width: (h * .78).clamp(200, 330).toDouble()),
              const SizedBox(height: 20),
              Text(game.strings.tagline, style: Look.body),
              const SizedBox(height: 18),
              Text(game.strings.tapToStart, style: Look.label.copyWith(color: Look.accent)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Menus, city map, briefing, pause and result, over the living level.
class MenuLayer extends StatefulWidget {
  const MenuLayer(this.game, {super.key});
  final GameController game;

  @override
  State<MenuLayer> createState() => _MenuLayerState();
}

enum _Page { home, settings, controls, layout }

class _MenuLayerState extends State<MenuLayer> {
  _Page _page = _Page.home;

  GameController get game => widget.game;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent e) {
    if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.escape) return false;
    // A dialog above this layer closes first.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    return _back();
  }

  /// One step back. False when there is nowhere to go back to.
  bool _back() {
    switch (_page) {
      case _Page.layout:
        _open(_Page.settings);
      case _Page.settings || _Page.controls:
        _open(_Page.home);
      case _Page.home:
        switch (game.stage) {
          case Stage.paused:
            game.resume();
          case Stage.map:
            game.closeMap();
          case Stage.briefing:
            game.openMap();
          case _:
            return false;
        }
    }
    return true;
  }

  void _open(_Page p) {
    game.audio?.ui();
    setState(() => _page = p);
  }

  void _do(VoidCallback action) {
    game.audio?.ui();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final s = game.strings;
    final home = _page == _Page.home;
    final page = switch (_page) {
      _Page.settings => SettingsScreen(game, onBack: () => _open(_Page.home), onMoveButtons: () => _open(_Page.layout)),
      _Page.controls => ControlsHelp(game, onBack: () => _open(_Page.home)),
      _Page.layout => LayoutEditor(game, onDone: () => _open(_Page.settings)),
      _Page.home when !game.settings.introduced => _AgeQuestion(game),
      _Page.home when game.settings.timeIsUp => _TimeUp(game),
      _Page.home => switch (game.stage) {
          Stage.over => _Result(game),
          Stage.map => CityMap(game, onBack: () => _do(game.closeMap)),
          Stage.briefing => Briefing(game),
          Stage.paused => _pause(context, s),
          _ => SidePanel(
              width: 330,
              child: _column([
                GameTitle(width: ((MediaQuery.sizeOf(context).height - 236) / .8).clamp(112, 270).toDouble()),
                const SizedBox(height: 14),
                ActionButton(s.play, Glyph.play, main: true, autofocus: true, expand: true, onTap: () => _do(game.openMap)),
                ActionButton(s.settings, Glyph.settings, expand: true, onTap: () => _open(_Page.settings)),
                ActionButton(s.howTo, Glyph.controls, expand: true, onTap: () => _open(_Page.controls)),
              ]),
            ),
        },
    };
    return PopScope(
      canPop: home && game.stage == Stage.menu,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: page,
    );
  }

  Widget _pause(BuildContext context, Strings s) {
    final low = MediaQuery.sizeOf(context).height < 400;
    final resume = ActionButton(s.resume, Glyph.play, main: true, autofocus: true, expand: true, onTap: () => _do(game.resume));
    final others = [
      ActionButton(s.restart, Glyph.replay, expand: true, onTap: () => _do(game.startGame)),
      ActionButton(s.settings, Glyph.settings, expand: true, onTap: () => _open(_Page.settings)),
      ActionButton(s.howTo, Glyph.controls, expand: true, onTap: () => _open(_Page.controls)),
      ActionButton(s.quit, Glyph.menu, expand: true, onTap: () => _do(game.leave)),
    ];
    return SidePanel(
      width: low ? 420 : 300,
      child: _column(width: low ? 380 : 280, [
        Semantics(header: true, child: Text(s.paused, style: Look.title)),
        const SizedBox(height: 4),
        Text('${s.levelName(game.sim.district.id)}  ${clockText(game.sim.time)}', style: Look.body.copyWith(color: Look.ash)),
        const SizedBox(height: 14),
        resume,
        // Two by two where there is little height.
        if (low)
          for (var i = 0; i < 4; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: others[i]), const SizedBox(width: 8), Expanded(child: others[i + 1])])),
            )
        else
          ...others,
      ]),
    );
  }

  Widget _column(List<Widget> children, {double width = 280}) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [for (final c in children) c is ActionButton ? Padding(padding: const EdgeInsets.only(bottom: 8), child: c) : c],
        ),
      );
}

class _AgeQuestion extends StatelessWidget {
  const _AgeQuestion(this.game);
  final GameController game;

  @override
  Widget build(BuildContext context) {
    final s = game.strings;
    Widget choice(String title, String hint, Glyph icon, bool gentle) => Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ActionButton(title, icon, expand: true, onTap: () => game.settings.edit((s) => s
                ..gentle = gentle
                ..introduced = true)),
              const SizedBox(height: 6),
              Text(hint, style: Look.small.copyWith(color: Look.ash)),
            ],
          ),
        );
    return SidePanel(
      width: 620,
      share: .9,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(header: true, child: Text(s.whoPlays, style: Look.title)),
          const SizedBox(height: 8),
          Text(s.whoPlaysHint, style: Look.body),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: choice(s.young, s.youngHint, Glyph.shield, true)),
              const SizedBox(width: 16),
              Expanded(child: choice(s.older, s.olderHint, Glyph.infected, false)),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimeUp extends StatelessWidget {
  const _TimeUp(this.game);
  final GameController game;

  @override
  Widget build(BuildContext context) {
    final s = game.strings;
    return SidePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const GlyphIcon(Glyph.time, size: 36, color: Look.accent),
          const SizedBox(height: 12),
          Semantics(header: true, child: Text(s.timeUp, style: Look.title)),
          const SizedBox(height: 8),
          Text(s.timeUpHint, style: Look.body),
          const SizedBox(height: 18),
          ActionButton(s.moreTime, Glyph.shield, onTap: () async {
            if (await askPin(context, game)) game.settings.resetPlayTime();
          }),
        ],
      ),
    );
  }
}

/// Time, accuracy, stars, and where to go from here.
class _Result extends StatelessWidget {
  const _Result(this.game);
  final GameController game;

  @override
  Widget build(BuildContext context) {
    final s = game.strings, sim = game.sim, id = sim.district.id, won = sim.phase == GamePhase.won, score = sim.score, rules = sim.rules;
    final accuracy = score.accuracy;
    final next = Campaign.after(id);
    Widget line(bool got, String text, String value) => Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Look.line))),
          child: Row(
            children: [
              GlyphIcon(Glyph.star, size: 26, filled: got, color: got ? Look.accent : const Color(0xFF788086)),
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: Look.body.copyWith(color: got ? Look.bone : Look.ash))),
              const SizedBox(width: 10),
              Text(value, style: Look.number.copyWith(fontSize: 20)),
            ],
          ),
        );
    void act(VoidCallback f) {
      game.audio?.ui();
      f();
    }

    return SidePanel(
      width: 504,
      footer: Wrap(
        spacing: 10,
        runSpacing: 8,
        children: [
          if (won && next != null) ActionButton(s.nextLevel, Glyph.next, main: true, autofocus: true, onTap: () => act(() => game.openLevel(next))),
          ActionButton(s.replay, Glyph.replay, main: !won, autofocus: !won, onTap: () => act(game.startGame)),
          ActionButton(s.mainMenu, Glyph.menu, onTap: () => act(game.leave)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${s.levelNumber(id)}, ${s.levelName(id)}', style: Look.label.copyWith(color: Look.ash)),
          const SizedBox(height: 4),
          Semantics(header: true, child: Text(won ? s.missionDone : s.missionFailed, style: Look.title.copyWith(color: won ? Look.bone : Look.alertText))),
          if (won && id == LevelId.harbour) Padding(padding: const EdgeInsets.only(top: 8), child: Text(s.campaignDone, style: Look.body)),
          const SizedBox(height: 8),
          Semantics(label: s.starsOf(score.stars), child: const SizedBox.shrink()),
          line(score.success, s.starSuccess, won ? '' : s.goalCount(sim.goal)),
          line(score.success && score.quick, s.starTime(clockText(rules.par)), clockText(score.time)),
          line(score.success && score.precise, s.starAccuracy((rules.accuracy * 100).round()), accuracy == null ? s.noShot : s.percent((accuracy * 100).round())),
          Padding(padding: const EdgeInsets.only(top: 9), child: Text(s.pair(s.infectedDown, '${sim.kills}'), style: Look.small.copyWith(color: Look.ash))),
        ],
      ),
    );
  }
}

/// What each button and key does.
class ControlsHelp extends StatelessWidget {
  const ControlsHelp(this.game, {super.key, required this.onBack});
  final GameController game;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final s = game.strings;
    const rows = [
      (Control.stick, 'W A S D, arrows'), (Control.fire, 'Space'), (Control.aim, 'Ctrl, X'), (Control.sprint, 'Shift'), (Control.interact, 'E'), //
      (Control.reload, 'R'), (Control.heal, 'H'), (Control.light, 'F'), (Control.vision, 'V'), (Control.crouch, 'C'), (Control.dodge, 'J'), //
      (Control.throwItem, 'G'), (Control.bark, 'B'), (Control.view, 'P'), (Control.pause, 'Esc'),
    ];
    Widget entry(Widget icon, String text, String? key) => SizedBox(
          width: 300,
          child: Row(
            children: [
              SizedBox.square(dimension: 46, child: icon),
              const SizedBox(width: 14),
              Expanded(child: Text(text, style: Look.body)),
              if (key != null) Text(key, style: Look.label.copyWith(fontSize: 15, color: Look.ash)),
            ],
          ),
        );
    return ColoredBox(
      color: Look.panel,
      child: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PageHeader(s.howTo, back: s.back, onBack: onBack),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 44,
                      runSpacing: 10,
                      children: [
                        for (final (c, key) in rows) entry(ControlButton(c, label: controlLabel(c, s)), c == Control.throwItem ? s.throwHelp : controlLabel(c, s), key),
                        entry(const Center(child: GlyphIcon(Glyph.swipe, size: 28)), s.pair(s.look, s.dragScreen), null),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(s.visionTip, style: Look.body.copyWith(color: Look.toxic)),
                    const SizedBox(height: 8),
                    Text(s.stealthTip, style: Look.body),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
