import 'labeled_icon_button.dart';

import 'package:flutter/material.dart';

import 'anchored_menu.dart';

String colorHex(Color color) =>
    color.toARGB32().toRadixString(16).substring(2).toUpperCase();

int? parseHex(String text) {
  final value = text.trim().replaceFirst('#', '');
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(value)) return null;
  return 0xff000000 | int.parse(value, radix: 16);
}

Future<int?> pickHexColor(BuildContext context, int initial) =>
    showAnchoredMenu<int>(context, [_ColorMenuEntry(initial: initial)]);

class _ColorMenuEntry extends PopupMenuEntry<int> {
  final int initial;
  const _ColorMenuEntry({required this.initial});

  @override
  double get height => 250;

  @override
  bool represents(int? value) => false;

  @override
  State<_ColorMenuEntry> createState() => _ColorMenuEntryState();
}

class _ColorMenuEntryState extends State<_ColorMenuEntry> {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(12),
    child: _ColorPicker(initial: widget.initial),
  );
}

class _ColorPicker extends StatefulWidget {
  final int initial;
  const _ColorPicker({required this.initial});

  @override
  State<_ColorPicker> createState() => _ColorPickerState();
}

class _ColorPickerState extends State<_ColorPicker> {
  late int? color = widget.initial;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 260,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Spectrum(onPick: (value) => Navigator.pop(context, value)),
        const SizedBox(height: 8),
        TextFormField(
          initialValue: colorHex(Color(widget.initial)),
          decoration: const InputDecoration(labelText: 'Hex'),
          onChanged: (value) => setState(() => color = parseHex(value)),
          onFieldSubmitted: (_) {
            if (color != null) Navigator.pop(context, color);
          },
        ),
        TextButton(
          onPressed: color == null ? null : () => Navigator.pop(context, color),
          child: const Text('Apply hex'),
        ),
      ],
    ),
  );
}

class _Spectrum extends StatelessWidget {
  final ValueChanged<int> onPick;
  const _Spectrum({required this.onPick});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 260,
    height: 160,
    child: LayoutBuilder(
      builder: (context, size) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) {
          final x = (details.localPosition.dx / size.maxWidth).clamp(0.0, 1.0);
          final y = (details.localPosition.dy / size.maxHeight).clamp(0.0, 1.0);
          final color = HSVColor.fromAHSV(
            1,
            (x * 359.999).toDouble(),
            y < 0.5 ? y * 2 : 1,
            y < 0.5 ? 1 : (1 - y) * 2,
          ).toColor();
          onPick(color.toARGB32());
        },
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Color(0xffff0000),
                Color(0xffffff00),
                Color(0xff00ff00),
                Color(0xff00ffff),
                Color(0xff0000ff),
                Color(0xffff00ff),
                Color(0xffff0000),
              ],
            ),
          ),
          child: const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Color(0x00ffffff), Colors.black],
                stops: [0, 0.5, 1],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class HexColorField extends StatefulWidget {
  final int initial;
  final ValueChanged<int> onChanged;
  const HexColorField({
    super.key,
    required this.initial,
    required this.onChanged,
  });
  @override
  State<HexColorField> createState() => _HexColorFieldState();
}

class _HexColorFieldState extends State<HexColorField> {
  late final controller = TextEditingController(
    text: colorHex(Color(widget.initial)),
  );
  int get current => parseHex(controller.text) ?? widget.initial;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    decoration: InputDecoration(
      labelText: 'Color hex',
      suffixIcon: Builder(
        builder: (buttonContext) => LabeledIconButton(
          label: 'Pick color',
          icon: Icon(Icons.square, color: Color(current)),
          onPressed: () async {
            final color = await pickHexColor(buttonContext, current);
            if (color == null || !mounted) return;
            setState(() => controller.text = colorHex(Color(color)));
            widget.onChanged(color);
          },
        ),
      ),
    ),
    validator: (value) =>
        parseHex(value ?? '') == null ? 'Enter six hex digits' : null,
    onChanged: (value) {
      final color = parseHex(value);
      if (color != null) widget.onChanged(color);
      setState(() {});
    },
  );
}
