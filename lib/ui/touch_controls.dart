import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../core/settings.dart';
import '../core/strings.dart';
import '../game/game_controller.dart';
import '../sim/echo.dart';
import '../sim/game_sim.dart';
import '../sim/stealth.dart';
import 'icons.dart';
import 'theme.dart';

enum Control { stick, fire, aim, sprint, reload, heal, light, vision, interact, crouch, dodge, throwItem, bark, view, pause }

/// Where each control sits and how large it is, for every screen size.
class ControlLayout {
  ControlLayout(this.area, this.settings);

  /// The safe part of the screen.
  final Rect area;
  final Settings settings;

  // Distance from the right (or left) and bottom edges, in logical pixels,
  // for a right-handed player.
  static const _spots = <Control, (bool right, double dx, double dy, double radius)>{
    Control.stick: (false, 112, 104, 62),
    Control.fire: (true, 96, 108, 42),
    Control.aim: (true, 190, 74, 31),
    Control.sprint: (true, 40, 196, 27),
    Control.reload: (true, 186, 152, 26),
    Control.heal: (true, 116, 200, 26),
    Control.light: (false, 34, 206, 24),
    Control.vision: (false, 98, 220, 24),
    Control.interact: (true, 252, 130, 33),
    Control.crouch: (false, 202, 132, 26),
    Control.dodge: (true, 38, 40, 27),
    Control.throwItem: (true, 192, 214, 26),
    Control.bark: (false, 160, 198, 24),
  };

  double get _fit => (area.shortestSide / 380).clamp(.72, 1.35).toDouble();

  double radius(Control c) => switch (c) {
        Control.pause || Control.view => 24,
        _ => math.max(_spots[c]!.$4 * _fit * settings.buttonScale, 22),
      };

  Offset centre(Control c) {
    if (settings.layout[c.name] case final o?) return Offset(area.left + o.dx * area.width, area.top + o.dy * area.height);
    if (c == Control.pause) return Offset(area.right - 30, area.top + 30);
    if (c == Control.view) return Offset(area.right - 86, area.top + 30);
    final (right, dx, dy, _) = _spots[c]!;
    final fromRight = right != settings.leftHanded;
    return Offset(fromRight ? area.right - dx * _fit : area.left + dx * _fit, area.bottom - dy * _fit);
  }

  Offset toFraction(Offset p) => Offset(((p.dx - area.left) / area.width).clamp(.04, .96).toDouble(), ((p.dy - area.top) / area.height).clamp(.06, .94).toDouble());
}

Glyph itemGlyph(ThrowKind k) => switch (k) { ThrowKind.bottle => Glyph.bottle, ThrowKind.radio => Glyph.radio, ThrowKind.flare => Glyph.flare };

Glyph controlGlyph(Control c, {bool firstPerson = false, ThrowKind item = ThrowKind.bottle}) => switch (c) {
      Control.crouch => Glyph.crouch,
      Control.dodge => Glyph.dodge,
      Control.throwItem => itemGlyph(item),
      Control.bark => Glyph.dog,
      Control.stick => Glyph.stick,
      Control.fire => Glyph.fire,
      Control.aim => Glyph.aim,
      Control.sprint => Glyph.sprint,
      Control.reload => Glyph.reload,
      Control.heal => Glyph.heal,
      Control.light => Glyph.light,
      Control.vision => Glyph.vision,
      Control.interact => Glyph.interact,
      Control.view => firstPerson ? Glyph.thirdPerson : Glyph.firstPerson,
      Control.pause => Glyph.pause,
    };

String controlLabel(Control c, Strings s) => switch (c) {
      Control.crouch => s.crouch,
      Control.dodge => s.dodge,
      Control.throwItem => s.throwItem,
      Control.bark => s.bark,
      Control.stick => s.move,
      Control.fire => s.fire,
      Control.aim => s.aim,
      Control.sprint => s.sprint,
      Control.reload => s.reload,
      Control.heal => s.heal,
      Control.light => s.light,
      Control.vision => s.vision,
      Control.interact => s.interact,
      Control.view => s.camera,
      Control.pause => s.pauseKey,
    };

/// Reads every finger on the screen: one may walk while another aims, and
/// the finger on the trigger can keep turning the view.
class TouchControls extends StatefulWidget {
  const TouchControls(this.game, {super.key});
  final GameController game;

  @override
  State<TouchControls> createState() => _TouchControlsState();
}

class _TouchControlsState extends State<TouchControls> {
  final Map<int, Control?> _fingers = {};
  Offset? _stickFrom;
  Offset _stick = Offset.zero;
  bool _sprintLock = false;

  /// How far the thumb slid on the throw button: far enough changes the item.
  double _slide = 0;

  GameController get game => widget.game;

  ControlLayout _layout(BuildContext context) {
    final size = MediaQuery.sizeOf(context), pad = MediaQuery.paddingOf(context);
    return ControlLayout(pad.deflateRect(Offset.zero & size), game.settings);
  }

  bool _shown(Control c) => game.sim.player.hiding != null ? const {Control.interact, Control.view, Control.pause}.contains(c) : switch (c) {
        Control.throwItem => game.sim.player.items.values.any((n) => n > 0),
        Control.interact => game.sim.interaction != null,
        Control.heal => game.sim.player.medkits > 0,
        _ => true,
      };

  void _down(PointerDownEvent e, ControlLayout l) {
    final mouse = e.kind == PointerDeviceKind.mouse;
    if (!mouse) game.touched();
    game.world?.skipCrane();
    Control? hit;
    var best = double.infinity;
    for (final c in Control.values) {
      if (game.keyboardInUse && c != Control.pause && c != Control.view) continue;
      if (!_shown(c)) continue;
      final d = (e.localPosition - l.centre(c)).distance, r = l.radius(c) + (c == Control.stick ? 26 : 6);
      if (d < r && d / r < best) {
        best = d / r;
        hit = c;
      }
    }
    // The stick follows the thumb anywhere in the lower outer corner.
    final stickSide = game.settings.leftHanded ? e.localPosition.dx > l.area.width * .62 : e.localPosition.dx < l.area.width * .38;
    if (hit == null && !mouse && !_fingers.containsValue(Control.stick) && stickSide && e.localPosition.dy > l.area.height * .45) hit = Control.stick;
    if (mouse && e.buttons & kSecondaryButton != 0) hit = Control.aim;

    _fingers[e.pointer] = hit;
    final input = game.input;
    switch (hit) {
      case Control.stick:
        _stickFrom = (e.localPosition - l.centre(Control.stick)).distance < l.radius(Control.stick) ? l.centre(Control.stick) : e.localPosition;
        _moveStick(e.localPosition, l);
      case Control.fire:
        input.fire = true;
      case Control.aim:
        // A tap toggles, so the thumb is free to fire.
        input.aim = mouse || !input.aim;
      case Control.sprint:
        _sprintLock = !_sprintLock;
        input.sprint = _sprintLock;
        if (_sprintLock) input.crouch = false;
      case Control.crouch:
        game.toggleCrouch();
        _sprintLock = false;
      case Control.dodge:
        input.dodge = true;
      case Control.throwItem:
        _slide = 0;
      case Control.bark:
        input.bark = true;
      case Control.reload:
        input.reload = true;
      case Control.heal:
        input.heal = true;
      case Control.light:
        input.toggleLight = true;
      case Control.vision:
        input.toggleVision = true;
      case Control.interact:
        input.interact = true;
      case Control.view:
        game.toggleCamera();
      case Control.pause:
        game.pause();
      case null:
        break;
    }
    setState(() {});
  }

  void _moveStick(Offset p, ControlLayout l) {
    final r = l.radius(Control.stick);
    var d = (p - _stickFrom!) / r;
    if (d.distance > 1) d = d / d.distance;
    _stick = d;
    game.input
      ..moveX = d.dx
      ..moveY = -d.dy;
    // Easing off the stick ends the sprint, whichever way it points.
    if (_sprintLock && d.distance < .35) {
      _sprintLock = false;
      game.input.sprint = false;
    }
  }

  void _move(PointerMoveEvent e, ControlLayout l) {
    if (!_fingers.containsKey(e.pointer)) return;
    switch (_fingers[e.pointer]) {
      case Control.stick:
        setState(() => _moveStick(e.localPosition, l));
      case Control.throwItem:
        final before = _slide.abs() > 22;
        _slide += e.localDelta.dx;
        if (!before && _slide.abs() > 22) game.input.nextItem = true;
      case null || Control.fire || Control.aim:
        game.look(e.localDelta.dx, e.localDelta.dy);
      default:
        break;
    }
  }

  void _up(PointerEvent e) {
    if (!_fingers.containsKey(e.pointer)) return;
    switch (_fingers.remove(e.pointer)) {
      case Control.stick:
        _stickFrom = null;
        _stick = Offset.zero;
        _sprintLock = false;
        game.input
          ..moveX = 0
          ..moveY = 0
          ..sprint = false;
      case Control.fire:
        game.input.fire = false;
      case Control.interact:
        game.input.interact = false;
      case Control.throwItem:
        // A tap throws, a slide has only changed what is held.
        if (e is PointerUpEvent && _slide.abs() <= 22) game.input.throwItem = true;
      case Control.aim:
        if (e.kind == PointerDeviceKind.mouse) game.input.aim = false;
      default:
        break;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = _layout(context);
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) => _down(e, l),
      onPointerMove: (e) => _move(e, l),
      onPointerUp: _up,
      onPointerCancel: _up,
      child: ListenableBuilder(
        listenable: game.pulse,
        builder: (context, _) => Stack(
          fit: StackFit.expand,
          children: [
            for (final c in Control.values)
              if (_shown(c) && (!game.keyboardInUse || c == Control.pause || c == Control.view))
                c == Control.stick ? _stickView(l) : _button(c, l),
          ],
        ),
      ),
    );
  }

  static double? _work(GameSim sim) {
    final i = sim.interaction;
    return i?.device?.progress ?? i?.civilian?.progress;
  }

  Widget _stickView(ControlLayout l) {
    final r = l.radius(Control.stick), at = _stickFrom ?? l.centre(Control.stick);
    return Positioned.fromRect(
      rect: Rect.fromCircle(center: at, radius: r),
      child: Semantics(label: game.strings.move, child: CustomPaint(painter: StickPainter(_stick, _stickFrom != null, game.settings.buttonOpacity))),
    );
  }

  Widget _button(Control c, ControlLayout l) {
    final p = game.sim.player;
    final on = _fingers.containsValue(c) ||
        switch (c) {
          Control.aim => p.aiming,
          Control.sprint => _sprintLock,
          Control.crouch => p.crouching,
          Control.light => p.lightOn,
          Control.vision => p.vision,
          _ => false,
        };
    return Positioned.fromRect(
      rect: Rect.fromCircle(center: l.centre(c), radius: l.radius(c)),
      child: ControlButton(
        c,
        label: controlLabel(c, game.strings),
        on: on,
        opacity: game.settings.buttonOpacity,
        firstPerson: game.settings.firstPerson,
        item: p.item,
        badge: switch (c) { Control.heal => '${p.medkits}', Control.throwItem => '${p.itemCount}', _ => null },
        progress: switch (c) {
          Control.reload when p.reloading > 0 => 1 - p.reloading / 1.35,
          Control.vision => p.visionCharge / 100,
          Control.interact => _work(game.sim),
          Control.light when game.sim.rules.batteryDrain > 0 => p.battery / 100,
          Control.bark when game.sim.echo.tired > 0 => 1 - game.sim.echo.tired / Echo.rest,
          Control.sprint when p.stamina < 99 => p.stamina / 100,
          _ => null,
        },
      ),
    );
  }
}

class ControlButton extends StatelessWidget {
  const ControlButton(this.control, {super.key, required this.label, this.on = false, this.opacity = 1, this.badge, this.progress, this.firstPerson = false, this.item = ThrowKind.bottle});
  final ThrowKind item;
  final Control control;
  final String label;
  final bool on, firstPerson;
  final double opacity;
  final String? badge;
  final double? progress;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        toggled: on,
        label: label,
        excludeSemantics: true,
        child: Opacity(
          // The trigger is always the easiest to find.
          opacity: control == Control.fire ? math.max(opacity, .8) : (on ? math.min(1, opacity + .25) : opacity),
          child: LayoutBuilder(
            builder: (context, box) {
              final r = box.maxWidth / 2, main = control == Control.fire;
              return Transform.scale(
                scale: main && on ? .93 : 1,
                child: CustomPaint(
                  painter: _ButtonPainter(on: on, main: main, urgent: control == Control.interact, progress: progress),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      GlyphIcon(controlGlyph(control, firstPerson: firstPerson, item: item), size: r * (main ? 1.05 : .92), color: on || main ? Look.ink : Look.bone),
                      if (badge != null)
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 20),
                            height: 20,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(color: Look.bone, shape: BoxShape.circle),
                            child: Text(badge!, style: Look.label.copyWith(fontSize: 14, height: 1, color: Look.ink)),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
}

/// Fire is the only solid off-white button; the others are outlines that fill
/// with grey while they are in use.
class _ButtonPainter extends CustomPainter {
  _ButtonPainter({required this.on, required this.main, required this.urgent, this.progress});
  final bool on, main, urgent;
  final double? progress;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    canvas.drawCircle(c, r - 1, Paint()..color = main ? (on ? Look.held : Look.accent) : (on ? Look.held : const Color(0x4D07090B)));
    if (!main) {
      canvas
        // A dark edge keeps the outline readable over bright ground.
        ..drawCircle(
            c,
            r - 1.5,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3.4
              ..color = const Color(0x8007090B))
        ..drawCircle(
            c,
            r - 1.5,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = urgent ? 4 : 1.6
              ..color = urgent ? Look.accent : Look.bone);
    }
    if (progress case final p? when p > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r - 4.5),
        -math.pi / 2,
        2 * math.pi * p.clamp(0, 1),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..color = on ? const Color(0xFF2C5A06) : (p < .25 && !urgent ? Look.alert : Look.toxic),
      );
    }
  }

  @override
  bool shouldRepaint(_ButtonPainter o) => o.on != on || o.progress != progress;
}

class StickPainter extends CustomPainter {
  StickPainter(this.value, this.active, this.opacity);
  final Offset value;
  final bool active;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2, a = active ? 1.0 : .7;
    canvas.drawCircle(c, r, Paint()..color = Look.ink.withValues(alpha: .38 * opacity * a));
    canvas.drawCircle(
      c,
      r - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Look.bone.withValues(alpha: .6 * opacity * a),
    );
    canvas.drawCircle(c + value * r * .62, r * .40, Paint()..color = Look.bone.withValues(alpha: .8 * opacity * a));
  }

  @override
  bool shouldRepaint(StickPainter o) => o.value != value || o.active != active || o.opacity != opacity;
}
