import 'package:flutter/services.dart';
import 'package:dead_district/core/progress.dart';
import 'package:dead_district/core/quality.dart';
import 'package:dead_district/core/settings.dart';
import 'package:dead_district/game/game_controller.dart';
import 'package:dead_district/sim/district.dart';
import 'package:dead_district/sim/game_sim.dart';
import 'package:dead_district/sim/stealth.dart';
import 'package:dead_district/ui/hud.dart';
import 'package:dead_district/ui/icons.dart';
import 'package:dead_district/ui/screens.dart';
import 'package:dead_district/ui/theme.dart';
import 'package:dead_district/ui/touch_controls.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Phone screens in landscape, from the smallest supported to a tablet.
const screens = [Size(568, 320), Size(740, 360), Size(932, 430), Size(1180, 820)];

GameController controller({bool french = true}) => GameController(Settings()..french = french)..sim = (GameSim(maxZombies: 0)..zombies.clear());

Future<void> show(WidgetTester t, Widget child, {Size size = const Size(800, 380)}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: Look.theme(), home: Scaffold(body: Stack(fit: StackFit.expand, children: [child]))));
}

/// The menus alone, following the stage of the game.
Widget layer(GameController g) => ListenableBuilder(listenable: Listenable.merge([g, g.settings, g.campaign]), builder: (_, _) => MenuLayer(g, key: ValueKey(g.stage)));

const won = Score(time: 200, accuracy: .4, success: true, quick: true, precise: false);

Finder glyph(Glyph g) => find.byWidgetPredicate((w) => w is GlyphIcon && w.glyph == g);

void main() {
  test('levels open one after another and the campaign survives a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final c = await Campaign.load();
    expect(c.unlocked(LevelId.quarter), isTrue);
    expect(c.unlocked(LevelId.hospital), isFalse);
    c.record(LevelId.quarter, const Score(time: 99, accuracy: 1, success: false, quick: true, precise: true));
    expect(c.unlocked(LevelId.hospital), isFalse);
    c.record(LevelId.quarter, won);
    final again = await Campaign.load();
    expect(again.stars(LevelId.quarter), 2);
    expect(again.unlocked(LevelId.hospital), isTrue);
    expect(again.unlocked(LevelId.metro), isFalse);
    expect(again.next, LevelId.hospital);
    // A worse game never takes stars away.
    again.record(LevelId.quarter, const Score(time: 400, accuracy: .1, success: true, quick: false, precise: false));
    expect(again.stars(LevelId.quarter), 2);
    again.reset();
    expect((await Campaign.load()).totalStars, 0);
  });

  test('a damaged campaign starts again instead of failing', () async {
    SharedPreferences.setMockInitialValues({'campaign': '{"quarter":["x"]}'});
    expect((await Campaign.load()).totalStars, 0);
  });

  test('preferences survive a restart', () async {
    SharedPreferences.setMockInitialValues({});
    (await Settings.load()).edit((s) => s
      ..quality = Quality.high
      ..layout = {'fire': const Offset(.5, .25)}
      ..pin = '4821'
      ..gentle = false);
    final again = await Settings.load();
    expect(again.quality, Quality.high);
    expect(again.layout['fire'], const Offset(.5, .25));
    expect(again.pin, '4821');
    expect(again.gentle, isFalse);
  });

  test('damaged preferences fall back to defaults', () async {
    SharedPreferences.setMockInitialValues({'settings': '{oops'});
    expect((await Settings.load()).quality, Quality.medium);
  });

  test('the daily limit counts play time and can be extended', () {
    final s = Settings()..dailyMinutes = 1;
    s.addPlayTime(59);
    expect(s.timeIsUp, isFalse);
    s.addPlayTime(2);
    expect(s.timeIsUp, isTrue);
    s.resetPlayTime();
    expect(s.timeIsUp, isFalse);
  });

  for (final left in const [false, true]) {
    test('no two buttons overlap, ${left ? 'left' : 'right'}-handed', () {
      for (final size in screens) {
        final l = ControlLayout(Offset.zero & size, Settings()..leftHanded = left);
        for (final a in Control.values) {
          expect((Offset.zero & size).contains(l.centre(a)), isTrue, reason: '$a on $size');
          for (final b in Control.values) {
            if (a.index >= b.index) continue;
            expect((l.centre(a) - l.centre(b)).distance, greaterThanOrEqualTo(l.radius(a) + l.radius(b) - 1), reason: '$a and $b on $size');
          }
        }
      }
    });
  }

  testWidgets('two thumbs work at once', (t) async {
    final g = controller();
    const size = Size(800, 380);
    await show(t, TouchControls(g), size: size);
    final l = ControlLayout(Offset.zero & size, g.settings);
    final walk = await t.startGesture(l.centre(Control.stick), pointer: 1);
    await walk.moveBy(const Offset(0, -80));
    final trigger = await t.startGesture(l.centre(Control.fire), pointer: 2);
    expect(g.input.moveY, closeTo(1, .01));
    expect(g.input.fire, isTrue);
    await trigger.up();
    expect(g.input.fire, isFalse);
    expect(g.input.moveY, closeTo(1, .01));
    await walk.up();
    expect(g.input.moveY, 0);
  });

  testWidgets('crouch toggles, dodge and bark are single requests', (t) async {
    final g = controller();
    const size = Size(800, 380);
    await show(t, TouchControls(g), size: size);
    final l = ControlLayout(Offset.zero & size, g.settings);
    await t.tapAt(l.centre(Control.crouch));
    expect(g.input.crouch, isTrue);
    await t.tapAt(l.centre(Control.sprint));
    expect(g.input.crouch, isFalse, reason: 'running stands up');
    await t.tapAt(l.centre(Control.dodge));
    await t.tapAt(l.centre(Control.bark));
    expect(g.input.dodge && g.input.bark, isTrue);
    g.input.clearRequests();
    expect(g.input.dodge || g.input.bark, isFalse);
  });

  testWidgets('a tap throws, a slide changes what is held', (t) async {
    final g = controller();
    const size = Size(800, 380);
    await show(t, TouchControls(g), size: size);
    final at = ControlLayout(Offset.zero & size, g.settings).centre(Control.throwItem);
    await t.tapAt(at);
    expect(g.input.throwItem, isTrue);
    expect(g.input.nextItem, isFalse);
    g.input.clearRequests();
    final finger = await t.startGesture(at);
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(const Offset(-8, 0));
    }
    await finger.up();
    expect(g.input.nextItem, isTrue);
    expect(g.input.throwItem, isFalse);
  });

  testWidgets('with empty hands the throw button is gone, hidden only the door is left', (t) async {
    final g = controller();
    for (final k in ThrowKind.values) {
      g.sim.player.items[k] = 0;
    }
    await show(t, TouchControls(g));
    expect(glyph(Glyph.bottle), findsNothing);
    expect(glyph(Glyph.fire), findsOneWidget);
    g.sim.player.hiding = g.sim.district.hidingSpots.first;
    g.pulse.value++;
    await t.pump();
    expect(glyph(Glyph.fire), findsNothing);
    expect(glyph(Glyph.interact), findsOneWidget);
  });

  testWidgets('aim is a toggle and reload a single request', (t) async {
    final g = controller();
    const size = Size(800, 380);
    await show(t, TouchControls(g), size: size);
    final l = ControlLayout(Offset.zero & size, g.settings);
    await t.tapAt(l.centre(Control.aim));
    expect(g.input.aim, isTrue);
    await t.tapAt(l.centre(Control.aim));
    expect(g.input.aim, isFalse);
    await t.tapAt(l.centre(Control.reload));
    expect(g.input.reload, isTrue);
  });

  for (final size in screens) {
    testWidgets('the display fits ${size.width.round()} x ${size.height.round()}', (t) async {
      final g = controller()..settings.fullHud = true;
      g.sim.contamination = .9;
      await show(t, Hud(g), size: size);
      await t.pump();
      expect(t.takeException(), isNull);
      expect(find.textContaining('0/3'), findsOneWidget);
      expect(find.textContaining('Air toxique'), findsOneWidget);
    });

    testWidgets('menus fit ${size.width.round()} x ${size.height.round()}', (t) async {
      final g = controller();
      await show(t, layer(g), size: size);
      // The first launch asks who is playing.
      await t.tap(find.text('16 ans et plus'));
      await t.pumpAndSettle();
      expect(g.settings.gentle, isFalse);
      await t.tap(find.text('Commandes'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.tap(find.byTooltip('Retour'));
      await t.pumpAndSettle();
      await t.tap(find.text('Réglages'));
      await t.pumpAndSettle();
      for (final icon in const [Glyph.controls, Glyph.sound, Glyph.shield, Glyph.settings]) {
        await t.tap(glyph(icon));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$icon');
      }
    });
  }

  for (final size in screens) {
    for (final french in const [true, false]) {
      testWidgets('map, briefings and results fit ${size.width.round()} x ${size.height.round()} in ${french ? 'French' : 'English'}', (t) async {
        final g = controller(french: french)..settings.introduced = true;
        g.openMap();
        await show(t, layer(g), size: size);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        for (final id in LevelId.values) {
          expect(find.text(g.strings.levelName(id)), findsOneWidget);
          final box = t.getRect(find.text(g.strings.levelName(id)));
          expect((Offset.zero & size).contains(box.topLeft) && (Offset.zero & size).contains(box.bottomRight), isTrue, reason: '$id $box');
        }
        for (final id in LevelId.values) {
          g
            ..level = id
            ..sim = GameSim(level: id, maxZombies: 0)
            ..show(Stage.briefing);
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: 'briefing $id');
          expect(find.text(g.strings.start), findsOneWidget);
          for (final phase in const [GamePhase.won, GamePhase.lost]) {
            g.sim.phase = phase;
            g.show(Stage.over);
            await t.pumpAndSettle();
            expect(t.takeException(), isNull, reason: 'result $id');
            expect(find.text(g.strings.replay), findsOneWidget);
            expect(find.text(g.strings.nextLevel), phase == GamePhase.won && id != LevelId.harbour ? findsOneWidget : findsNothing);
          }
        }
      });

      testWidgets('every objective fits the display on ${size.width.round()} x ${size.height.round()} in ${french ? 'French' : 'English'}', (t) async {
        for (final id in LevelId.values) {
          final g = controller(french: french)..settings.fullHud = true;
          g.sim = GameSim(level: id, maxZombies: 0);
          await show(t, Hud(g), size: size);
          await t.pump();
          expect(t.takeException(), isNull, reason: '$id');
        }
      });
    }
  }

  for (final size in screens) {
    for (final left in const [false, true]) {
      testWidgets('the request never hides its button on ${size.width.round()} x ${size.height.round()}, left-handed $left', (t) async {
        for (final id in LevelId.values) {
          final g = controller()..settings.leftHanded = left;
          g.sim = GameSim(level: id, maxZombies: 0);
          final d = g.sim.district.devices.where(g.sim.usable).firstOrNull;
          if (d == null) continue;
          g.sim.player
            ..x = d.frontX
            ..z = d.frontZ
            ..yaw = d.yaw + 3.1416;
          expect(g.sim.interaction, isNotNull, reason: '$id');
          await show(t, Hud(g), size: size);
          await t.pump();
          expect(t.takeException(), isNull);
          final box = t.getRect(find.textContaining('Maintenir')), l = ControlLayout(Offset.zero & size, g.settings), c = l.centre(Control.interact);
          final near = Offset(c.dx.clamp(box.left, box.right), c.dy.clamp(box.top, box.bottom));
          expect((near - c).distance, greaterThan(l.radius(Control.interact)), reason: '$id $box $c');
          expect((Offset.zero & size).contains(box.topLeft), isTrue);
        }
      });
    }
  }

  testWidgets('a locked level says what to finish first', (t) async {
    final g = controller(french: false)..settings.introduced = true;
    g.openMap();
    await show(t, layer(g));
    await t.tap(find.text('Covered Market'));
    await t.pumpAndSettle();
    expect(find.text('Finish first: Metro, Line 3'), findsOneWidget);
    expect(g.stage, Stage.map);
  });

  testWidgets('the parental section stays closed without the PIN', (t) async {
    final g = controller(french: false);
    g.settings
      ..introduced = true
      ..pin = '1234';
    await show(t, layer(g));
    await t.tap(find.text('Settings'));
    await t.pumpAndSettle();
    await t.tap(find.text('Parental control'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '9999');
    await t.pumpAndSettle();
    expect(find.text('Wrong PIN. Try again.'), findsOneWidget);
    expect(find.text('Gentle mode'), findsNothing);
    await t.enterText(find.byType(TextField), '1234');
    await t.pumpAndSettle();
    expect(find.text('Gentle mode'), findsOneWidget);
  });

  testWidgets('no play once the time is up, until a parent allows it', (t) async {
    final g = controller(french: false);
    g.settings
      ..introduced = true
      ..dailyMinutes = 30
      ..addPlayTime(1800);
    await show(t, layer(g));
    expect(find.text('Play'), findsNothing);
    await t.tap(find.text('Allow more time'));
    await t.pumpAndSettle();
    expect(find.text('Play'), findsOneWidget);
  });

  test('the game speaks English until the player chooses otherwise', () {
    expect(Settings().french, isFalse);
  });

  test('the arrow keys walk, and aim while aiming', () {
    final g = controller(french: false)..startGame(instant: true);
    expect(g.stage, Stage.playing);
    for (final (key, x, y) in const [(LogicalKeyboardKey.arrowRight, 1.0, 0.0), (LogicalKeyboardKey.arrowLeft, -1.0, 0.0), (LogicalKeyboardKey.arrowUp, 0.0, 1.0), (LogicalKeyboardKey.arrowDown, 0.0, -1.0)]) {
      g.onKey(KeyDownEvent(physicalKey: PhysicalKeyboardKey.keyA, logicalKey: key, timeStamp: Duration.zero));
      expect((g.input.moveX, g.input.moveY), (x, y));
      g.onKey(KeyDownEvent(physicalKey: PhysicalKeyboardKey.keyX, logicalKey: LogicalKeyboardKey.keyX, timeStamp: Duration.zero));
      expect((g.input.moveX, g.input.moveY), (0.0, 0.0));
      g.onKey(KeyUpEvent(physicalKey: PhysicalKeyboardKey.keyX, logicalKey: LogicalKeyboardKey.keyX, timeStamp: Duration.zero));
      g.onKey(KeyUpEvent(physicalKey: PhysicalKeyboardKey.keyA, logicalKey: key, timeStamp: Duration.zero));
    }
    expect((g.input.moveX, g.input.moveY), (0.0, 0.0));
  });

  testWidgets('Escape goes one step back in the menus', (t) async {
    final g = controller(french: false);
    g.settings.introduced = true;
    await show(t, layer(g));
    await t.tap(find.text('Settings'));
    await t.pumpAndSettle();
    expect(find.text('Play'), findsNothing);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(find.text('Play'), findsOneWidget);
  });
}
