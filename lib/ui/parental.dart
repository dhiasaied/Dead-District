import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import 'theme.dart';

/// Asks for the parental PIN. True at once when none is set.
Future<bool> askPin(BuildContext context, GameController game) async {
  final pin = game.settings.pin;
  if (pin == null) return true;
  return await showDialog<bool>(context: context, builder: (_) => _PinDialog(title: game.strings.enterPin, wrong: game.strings.wrongPin, expected: pin)) ?? false;
}

/// Lets a parent choose a PIN; null when they give up.
Future<String?> choosePin(BuildContext context, GameController game) => showDialog<String>(context: context, builder: (_) => _PinDialog(title: game.strings.choosePin));

/// A yes or no question.
Future<bool> confirm(BuildContext context, String question, String yes, String no) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Look.raised,
        shape: Look.shape,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(question, style: Look.heading),
                const SizedBox(height: 18),
                Wrap(spacing: 10, runSpacing: 10, children: [ActionButton(yes, null, onTap: () => Navigator.pop(context, true)), ActionButton(no, null, onTap: () => Navigator.pop(context, false))]),
              ],
            ),
          ),
        ),
      ),
    ) ??
    false;

class _PinDialog extends StatefulWidget {
  const _PinDialog({required this.title, this.wrong, this.expected});
  final String title;
  final String? wrong, expected;

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final TextEditingController _text = TextEditingController();
  bool _failed = false;

  void _changed(String v) {
    setState(() => _failed = false);
    if (v.length < 4) return;
    if (widget.expected == null) {
      Navigator.pop(context, v);
    } else if (v == widget.expected) {
      Navigator.pop(context, true);
    } else {
      _text.clear();
      setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: Look.raised,
        shape: Look.shape,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(widget.title, textAlign: TextAlign.center, style: Look.heading),
                const SizedBox(height: 12),
                TextField(
                  controller: _text,
                  autofocus: true,
                  obscureText: widget.expected != null,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  maxLength: 4,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: Look.number.copyWith(fontSize: 30, letterSpacing: 14),
                  decoration: InputDecoration(counterText: '', errorText: _failed ? widget.wrong : null, semanticCounterText: ''),
                  onChanged: _changed,
                ),
              ],
            ),
          ),
        ),
      );
}
