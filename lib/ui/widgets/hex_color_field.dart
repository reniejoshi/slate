import 'package:flutter/material.dart';

String colorHex(Color color) =>
    color.toARGB32().toRadixString(16).substring(2).toUpperCase();

int? parseHex(String text) {
  final value = text.trim().replaceFirst('#', '');
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(value)) return null;
  return 0xff000000 | int.parse(value, radix: 16);
}

Future<int?> pickHexColor(BuildContext context, int initial) => showDialog<int>(
  context: context,
  builder: (_) => _ColorDialog(initial: initial),
);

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
      suffixIcon: IconButton(
        tooltip: 'Pick color',
        icon: Icon(Icons.square, color: Color(current)),
        onPressed: () async {
          final color = await pickHexColor(context, current);
          if (color == null || !mounted) return;
          setState(() => controller.text = colorHex(Color(color)));
          widget.onChanged(color);
        },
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

class _ColorDialog extends StatefulWidget {
  final int initial;
  const _ColorDialog({required this.initial});
  @override
  State<_ColorDialog> createState() => _ColorDialogState();
}

class _ColorDialogState extends State<_ColorDialog> {
  late HSVColor hsv = HSVColor.fromColor(Color(widget.initial));
  late final controller = TextEditingController(text: colorHex(hsv.toColor()));
  bool get valid => parseHex(controller.text) != null;
  void update(HSVColor value) {
    setState(() {
      hsv = value;
      final text = colorHex(value.toColor());
      if (controller.text != text) controller.text = text;
    });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Pick color'),
    scrollable: true,
    content: SizedBox(
      width: 300,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Container(
              height: 64,
              width: double.infinity,
              color: hsv.toColor(),
            ),
          ),
          _ColorSlider(
            label: 'Hue',
            value: hsv.hue / 360,
            onChanged: (v) => setState(() => hsv = hsv.withHue(v * 360)),
            onChangeEnd: () => update(hsv),
          ),
          _ColorSlider(
            label: 'Saturation',
            value: hsv.saturation,
            onChanged: (v) => setState(() => hsv = hsv.withSaturation(v)),
            onChangeEnd: () => update(hsv),
          ),
          _ColorSlider(
            label: 'Brightness',
            value: hsv.value,
            onChanged: (v) => setState(() => hsv = hsv.withValue(v)),
            onChangeEnd: () => update(hsv),
          ),
          TextField(
            controller: controller,
            decoration: const InputDecoration(labelText: 'Hex'),
            onChanged: (value) {
              final color = parseHex(value);
              setState(() {
                if (color != null) hsv = HSVColor.fromColor(Color(color));
              });
            },
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: valid
            ? () => Navigator.pop(context, parseHex(controller.text))
            : null,
        child: const Text('Apply'),
      ),
    ],
  );
}

class _ColorSlider extends StatelessWidget {
  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final VoidCallback onChangeEnd;

  const _ColorSlider({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.onChangeEnd,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label),
      Overlay.wrap(
        alwaysSizeToContent: true,
        clipBehavior: Clip.none,
        child: Slider(
          value: value.clamp(0.0, 1.0),
          semanticFormatterCallback: (v) =>
              '$label ${(v * 100).round()} percent',
          onChanged: onChanged,
          onChangeEnd: (_) => onChangeEnd(),
        ),
      ),
    ],
  );
}
