import 'package:material_ui/material_ui.dart';

import '../core/quality.dart';
import '../core/settings.dart';
import '../game/game_controller.dart';
import 'icons.dart';
import 'parental.dart';
import 'theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen(this.game, {super.key, required this.onBack, required this.onMoveButtons});
  final GameController game;
  final VoidCallback onBack, onMoveButtons;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _tab = 0;

  GameController get game => widget.game;
  Settings get set => game.settings;

  Future<void> _select(int i) async {
    // The last section belongs to the parents.
    if (i == 3 && _tab != 3 && !await askPin(context, game)) return;
    if (mounted) setState(() => _tab = i);
  }

  @override
  Widget build(BuildContext context) {
    final s = game.strings;
    final tabs = [(s.graphics, Glyph.settings), (s.controls, Glyph.controls), (s.sound, Glyph.sound), (s.parental, Glyph.shield)];
    final narrow = MediaQuery.sizeOf(context).width < 620;
    return Material(
      color: Look.panel,
      child: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PageHeader(s.settings, back: s.back, onBack: widget.onBack),
            const SizedBox(height: 8),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: narrow ? 56 : 216,
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [for (var i = 0; i < tabs.length; i++) _tabEntry(i, tabs[i].$1, tabs[i].$2, narrow)],
                      ),
                    ),
                  ),
                  const SizedBox(width: 22),
                  Expanded(
                    child: SingleChildScrollView(
                      key: ValueKey(_tab),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 620),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_graphics, _controls, _sound, _parental][_tab]()),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabEntry(int i, String text, Glyph icon, bool narrow) {
    final on = i == _tab;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Tooltip(
        message: narrow ? text : '',
        child: Pressable(
          onTap: () => _select(i),
          label: text,
          selected: on,
          builder: (context, pressed, focused) {
            final front = pressed ? Look.ink : (on ? Look.accent : Look.bone);
            return Container(
              constraints: const BoxConstraints(minHeight: 50),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: ShapeDecoration(
                color: pressed ? Look.bone : (on ? Look.raised : Colors.transparent),
                shape: Look.shape.copyWith(side: BorderSide(color: focused ? Look.bone : (on ? Look.accent : Colors.transparent), width: focused ? 2.5 : 1.5)),
              ),
              child: Row(
                mainAxisAlignment: narrow ? MainAxisAlignment.center : MainAxisAlignment.start,
                children: [
                  GlyphIcon(icon, size: 22, color: front),
                  if (!narrow) ...[const SizedBox(width: 12), Expanded(child: Text(text, style: Look.label.copyWith(color: front)))],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _line(String label, Widget control, {String? hint}) => Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Look.line))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Expanded(flex: 4, child: Text(label, style: Look.body)),
                const SizedBox(width: 10),
                Expanded(flex: 6, child: Align(alignment: Alignment.centerRight, child: control)),
              ],
            ),
            if (hint != null) Padding(padding: const EdgeInsets.only(top: 4, bottom: 4), child: Text(hint, style: Look.small.copyWith(color: Look.ash))),
          ],
        ),
      );

  Widget _choice<T>(List<(T, String)> options, T value, ValueChanged<T> pick) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (v, text) in options)
              Pressable(
                onTap: () => pick(v),
                label: text,
                selected: v == value,
                builder: (context, pressed, focused) => Container(
                  constraints: const BoxConstraints(minHeight: 46, minWidth: 54),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: pressed || v == value ? Look.bone : const Color(0x00000000),
                    border: Border.all(color: focused ? (v == value ? Look.focusOnLight : Look.accent) : const Color(0xFF6C757A), width: focused ? 2.5 : 1.5),
                  ),
                  child: Text(text, style: Look.label.copyWith(fontSize: 16, color: pressed || v == value ? Look.ink : Look.bone)),
                ),
              ),
          ],
        ),
      );

  Widget _switch(String label, bool value, ValueChanged<bool> change, {String? hint}) => _line(label, Semantics(label: label, child: Switch(value: value, onChanged: change, activeTrackColor: Look.accent, activeThumbColor: Look.ink, inactiveThumbColor: Look.ash, inactiveTrackColor: Look.raised)), hint: hint);

  Widget _slider(String label, double value, double min, double max, ValueChanged<double> change) => _line(
        label,
        Row(
          children: [
            Expanded(child: Slider(value: value, min: min, max: max, label: label, onChanged: change)),
            SizedBox(width: 60, child: Text(game.strings.percent((value * 100).round()), textAlign: TextAlign.right, style: Look.label.copyWith(fontSize: 16))),
          ],
        ),
      );

  List<Widget> _graphics() {
    final s = game.strings;
    return [
      _line(s.quality, _choice([for (final q in Quality.values) (q, s.qualities[q.index])], set.quality, (q) => set.edit((x) => x.quality = q)), hint: s.qualityHint),
      _line(s.camera, _choice([(false, s.cameras[0]), (true, s.cameras[1])], set.firstPerson, (v) => set.edit((x) => x.firstPerson = v))),
      _line(s.hud, _choice([(false, s.hudModes[0]), (true, s.hudModes[1])], set.fullHud, (v) => set.edit((x) => x.fullHud = v))),
      _line(s.language, _choice(const [(false, 'English'), (true, 'Français')], set.french, (v) => set.edit((x) => x.french = v))),
    ];
  }

  List<Widget> _controls() {
    final s = game.strings;
    return [
      _slider(s.sensitivity, set.sensitivity, .3, 2.5, (v) => set.edit((x) => x.sensitivity = v)),
      _switch(s.invertY, set.invertY, (v) => set.edit((x) => x.invertY = v)),
      _switch(s.aimAssist, set.aimAssist, (v) => set.edit((x) => x.aimAssist = v)),
      _switch(s.leftHanded, set.leftHanded, (v) => set.edit((x) => x.leftHanded = v)),
      _slider(s.buttonScale, set.buttonScale, .7, 1.4, (v) => set.edit((x) => x.buttonScale = v)),
      _slider(s.buttonOpacity, set.buttonOpacity, .2, 1, (v) => set.edit((x) => x.buttonOpacity = v)),
      _switch(s.vibration, set.vibration, (v) => set.edit((x) => x.vibration = v)),
      const SizedBox(height: 14),
      Align(alignment: Alignment.centerLeft, child: ActionButton(s.moveButtons, Glyph.stick, onTap: widget.onMoveButtons)),
      const SizedBox(height: 14),
    ];
  }

  List<Widget> _sound() {
    final s = game.strings;
    return [
      _slider(s.music, set.musicVolume, 0, 1, (v) => set.edit((x) => x.musicVolume = v)),
      _slider(s.effects, set.effectsVolume, 0, 1, (v) => set.edit((x) => x.effectsVolume = v)),
    ];
  }

  List<Widget> _parental() {
    final s = game.strings;
    return [
      _switch(s.gentleMode, set.gentle, (v) => set.edit((x) => x.gentle = v), hint: s.gentleHint),
      _line(s.dailyLimit, _choice([for (final m in const [0, 30, 60, 90, 120]) (m, s.minutes(m))], set.dailyMinutes, (v) => set.edit((x) => x.dailyMinutes = v))),
      _line(
        s.pin,
        set.pin == null
            ? ActionButton(s.setPin, Glyph.lock, onTap: () async {
                final pin = await choosePin(context, game);
                if (pin != null) set.edit((x) => x.pin = pin);
              })
            : ActionButton(s.removePin, null, onTap: () => set.edit((x) => x.pin = null)),
      ),
      _line(
        s.resetCampaign,
        ActionButton(s.erase, null, onTap: () async {
          if (await confirm(context, s.confirmErase, s.erase, s.cancel)) game.campaign.reset();
        }),
        hint: s.resetCampaignHint,
      ),
    ];
  }
}
