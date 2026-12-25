import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import 'icons.dart';
import 'theme.dart';
import 'touch_controls.dart';

/// Lets the player drag every button to a new place.
class LayoutEditor extends StatefulWidget {
  const LayoutEditor(this.game, {super.key, required this.onDone});
  final GameController game;
  final VoidCallback onDone;

  @override
  State<LayoutEditor> createState() => _LayoutEditorState();
}

class _LayoutEditorState extends State<LayoutEditor> {
  Control? _held;

  @override
  Widget build(BuildContext context) {
    final game = widget.game, s = game.strings;
    final l = ControlLayout(MediaQuery.paddingOf(context).deflateRect(Offset.zero & MediaQuery.sizeOf(context)), game.settings);
    return ColoredBox(
      color: const Color(0x9907090B),
      child: Stack(
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 90),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(s.moveHint, textAlign: TextAlign.center, style: Look.label.copyWith(shadows: Look.shadow)),
                  const SizedBox(height: 14),
                  Wrap(spacing: 12, children: [ActionButton(s.done, Glyph.check, main: true, onTap: widget.onDone), ActionButton(s.reset, Glyph.replay, onTap: () => game.settings.edit((x) => x.layout = {}))]),
                ],
              ),
            ),
          ),
          for (final c in Control.values)
            Positioned.fromRect(
              rect: Rect.fromCircle(center: l.centre(c), radius: l.radius(c)),
              child: GestureDetector(
                onPanStart: (_) => setState(() => _held = c),
                onPanUpdate: (e) => game.settings.edit((x) => x.layout = {...x.layout, c.name: l.toFraction(l.centre(c) + e.delta)}),
                onPanEnd: (_) => setState(() => _held = null),
                child: ControlButton(c, label: controlLabel(c, s), on: _held == c),
              ),
            ),
        ],
      ),
    );
  }
}
