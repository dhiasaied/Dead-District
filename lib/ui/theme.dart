import 'package:material_ui/material_ui.dart';

import 'icons.dart';

/// Colours, type sizes and the shared pieces of the interface: flat black
/// panels, one off-white accent, condensed titles and very legible texts.
abstract final class Look {
  static const ink = Color(0xFF07090B);
  static const panel = Color(0xF00B0E10);
  static const raised = Color(0xFF171C20);
  static const line = Color(0xFF343C42);
  static const bone = Color(0xFFE9E6DC);
  static const ash = Color(0xFFABB2B5);
  static const accent = Color(0xFFF4F1EE);

  /// A solid off-white control while it is held down.
  static const held = Color(0xFFA9A6A2);

  /// Keyboard focus around a control that is already off-white.
  static const focusOnLight = Color(0xFF7E888D);
  static const alert = Color(0xFFE5342B);
  static const toxic = Color(0xFF9BE34A);

  /// Danger, light enough to be read as text.
  static const alertText = Color(0xFFFF7A6E);

  static TextStyle _title(double size, [double weight = 800]) => TextStyle(fontFamily: 'Title', fontSize: size, height: 1, color: bone, letterSpacing: .3, fontVariations: [FontVariation('wght', weight)]);
  static TextStyle _text(double size, double weight, [double height = 1.32]) => TextStyle(fontFamily: 'Text', fontSize: size, height: height, color: bone, fontVariations: [FontVariation('wght', weight)]);

  // The only sizes in use.
  static final title = _title(40);
  static final heading = _title(26, 750);
  static final label = _text(17, 650, 1.15);
  static final body = _text(16, 420);
  static final small = _text(14, 450, 1.25);
  static final number = _text(24, 700, 1);

  static const shadow = [Shadow(blurRadius: 5, color: Color(0xE6000000)), Shadow(offset: Offset(0, 1), color: Color(0xB3000000))];

  /// One corner is cut on every button and panel.
  static const shape = BeveledRectangleBorder(borderRadius: BorderRadius.only(bottomRight: Radius.circular(10)));

  static ThemeData theme() => ThemeData(
        brightness: Brightness.dark,
        fontFamily: 'Text',
        scaffoldBackgroundColor: ink,
        colorScheme: const ColorScheme.dark(primary: accent, onPrimary: ink, secondary: toxic, surface: ink, onSurface: bone, error: alertText, outline: line),
        sliderTheme: const SliderThemeData(trackHeight: 4, inactiveTrackColor: line, activeTrackColor: bone, thumbColor: accent, overlayColor: Color(0x33F4F1EE)),
        textTheme: TextTheme(bodyMedium: body, bodyLarge: body),
      );
}

/// The logo, drawn by `tool/bake_logo.py`: worn capitals over a brush stroke.
class GameTitle extends StatelessWidget {
  const GameTitle({super.key, this.width = 300});
  final double width;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        label: 'Dead District',
        excludeSemantics: true,
        child: Image.asset('assets/images/logo.png', width: width, height: width * .8, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
      );
}

/// Reacts the instant a finger lands, before the tap is confirmed.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.onTap, required this.label, required this.builder, this.autofocus = false, this.selected});
  final VoidCallback? onTap;
  final String label;
  final bool autofocus;
  final bool? selected;
  final Widget Function(BuildContext context, bool pressed, bool focused) builder;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false, _hover = false, _focus = false;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: widget.onTap != null,
        selected: widget.selected,
        label: widget.label,
        excludeSemantics: true,
        onTap: widget.onTap,
        child: FocusableActionDetector(
          enabled: widget.onTap != null,
          autofocus: widget.autofocus,
          mouseCursor: widget.onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
          onShowHoverHighlight: (v) => setState(() => _hover = v),
          onShowFocusHighlight: (v) => setState(() => _focus = v),
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
              widget.onTap?.call();
              return null;
            }),
            // Enter, in the browser.
            ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: (_) {
              widget.onTap?.call();
              return null;
            }),
          },
          child: Listener(
            onPointerDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
            onPointerUp: (_) => setState(() => _down = false),
            onPointerCancel: (_) => setState(() => _down = false),
            child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: widget.onTap, child: Transform.scale(scale: _down ? .97 : 1, child: widget.builder(context, _down, _hover || _focus))),
          ),
        ),
      );
}

/// The one button of the menus: an icon, a word, a cut corner. The main
/// action of a screen is solid off-white, all others are outlined.
class ActionButton extends StatelessWidget {
  const ActionButton(this.text, this.icon, {super.key, required this.onTap, this.main = false, this.autofocus = false, this.expand = false});
  final String text;
  final Glyph? icon;
  final VoidCallback? onTap;
  final bool main, autofocus, expand;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        label: text,
        autofocus: autofocus,
        builder: (context, pressed, focused) {
          final back = pressed ? (main ? Look.held : Look.bone) : (main ? Look.accent : const Color(0xCC0B0E10)), front = pressed || main ? Look.ink : Look.bone;
          return Opacity(
            opacity: onTap == null ? .45 : 1,
            child: Container(
              constraints: const BoxConstraints(minHeight: 50, minWidth: 50),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: ShapeDecoration(
                color: back,
                shape: Look.shape.copyWith(side: BorderSide(color: focused ? (main ? Look.focusOnLight : Look.bone) : (main || pressed ? back : const Color(0xFF6C757A)), width: focused ? 2.5 : 1.5)),
              ),
              child: Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  if (icon case final g?) ...[GlyphIcon(g, size: 20, color: front), const SizedBox(width: 12)],
                  Flexible(child: Text(text, style: Look.label.copyWith(color: front))),
                ],
              ),
            ),
          );
        },
      );
}

/// A square button with only an icon.
class SquareButton extends StatelessWidget {
  const SquareButton(this.icon, {super.key, required this.label, required this.onTap});
  final Glyph icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        child: Pressable(
          onTap: onTap,
          label: label,
          builder: (context, pressed, focused) => Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: ShapeDecoration(color: pressed ? Look.bone : const Color(0xCC0B0E10), shape: Look.shape.copyWith(side: BorderSide(color: focused ? Look.bone : const Color(0xFF6C757A), width: focused ? 2.5 : 1.5))),
            child: GlyphIcon(icon, size: 22, color: pressed ? Look.ink : Look.bone),
          ),
        ),
      );
}

/// Back button and title at the top of a full page.
class PageHeader extends StatelessWidget {
  const PageHeader(this.title, {super.key, required this.back, required this.onBack, this.trailing});
  final String title, back;
  final VoidCallback onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          SquareButton(Glyph.back, label: back, onTap: onBack),
          const SizedBox(width: 16),
          Expanded(child: Semantics(header: true, child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Look.title))),
          ?trailing,
        ],
      );
}

class Stars extends StatelessWidget {
  const Stars(this.count, {super.key, this.size = 18, required this.label});
  final int count;
  final double size;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [for (var i = 0; i < 3; i++) Padding(padding: EdgeInsets.only(right: size * .14), child: GlyphIcon(Glyph.star, size: size, filled: i < count, color: i < count ? Look.accent : const Color(0xFF788086)))],
        ),
      );
}

/// A solid panel on the left with a slanted edge; the 3D view stays free on
/// the right.
class SidePanel extends StatelessWidget {
  const SidePanel({super.key, required this.child, this.footer, this.width = 372, this.share = .72});
  final Widget child;

  /// Stays in place while [child] scrolls on small screens.
  final Widget? footer;
  final double width;

  /// Never wider than this part of the screen.
  final double share;

  static const _slant = 34.0;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context), pad = MediaQuery.paddingOf(context);
    final low = size.height < 380, w = (width + pad.left).clamp(0.0, size.width * share);
    return Align(
      alignment: Alignment.centerLeft,
      child: ClipPath(
        clipper: const _Slant(_slant),
        child: Container(
          width: w + _slant,
          height: size.height,
          color: Look.panel,
          padding: EdgeInsets.fromLTRB(pad.left + 24, pad.top + (low ? 12 : 24), _slant + 14, pad.bottom + (low ? 12 : 22)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    child: ConstrainedBox(constraints: BoxConstraints(minHeight: box.maxHeight, minWidth: box.maxWidth), child: Align(alignment: Alignment.centerLeft, child: child)),
                  ),
                ),
              ),
              if (footer case final f?) ...[const SizedBox(height: 12), f],
            ],
          ),
        ),
      ),
    );
  }
}

class _Slant extends CustomClipper<Path> {
  const _Slant(this.dx);
  final double dx;

  @override
  Path getClip(Size s) => Path()..addPolygon([Offset.zero, Offset(s.width, 0), Offset(s.width - dx, s.height), Offset(0, s.height)], true);

  @override
  bool shouldReclip(_Slant o) => o.dx != dx;
}

String clockText(double seconds) {
  final t = seconds.round();
  return '${t ~/ 60}:${'${t % 60}'.padLeft(2, '0')}';
}
