import 'package:flutter/material.dart';

import '../../models/theme.dart';

class TerminalPane extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsets padding;
  const TerminalPane({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.padding = const EdgeInsets.all(18),
  });
  @override
  Widget build(BuildContext context) {
    final c = context.slate;
    return CustomPaint(
      painter: _BoxCharacters(c['border']),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 39,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Text('┌─ ', style: TextStyle(color: c['muted'])),
                Flexible(
                  child: Text(
                    title.toUpperCase(),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c['accent'],
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    ' ─',
                    style: TextStyle(color: c['muted']),
                    overflow: TextOverflow.clip,
                  ),
                ),
                ?trailing,
                Text(' ┐', style: TextStyle(color: c['muted'])),
              ],
            ),
          ),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

class TerminalOutline extends StatelessWidget {
  final Color color;
  final Widget child;
  const TerminalOutline({super.key, required this.color, required this.child});
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _BoxCharacters(color), child: child);
}

class _BoxCharacters extends CustomPainter {
  final Color color;
  const _BoxCharacters(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final style = TextStyle(
      fontFamily: 'JetBrains Mono',
      fontSize: 14,
      color: color,
      height: 1,
    );
    void glyph(String text, double x, double y) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, Offset(x, y));
      painter.dispose();
    }

    final cell = TextPainter(
      text: TextSpan(text: '─', style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final width = cell.width;
    final height = cell.height;
    cell.dispose();
    if (size.width < width * 2 || size.height < height * 2) return;
    final count = (size.width / width).floor();
    final bottom = size.height - height;
    glyph('┌${'─' * (count - 2)}┐', 0, 0);
    glyph('└${'─' * (count - 2)}┘', 0, bottom);
    for (var y = height; y < bottom; y += height) {
      glyph('│', 0, y);
      glyph('│', (count - 1) * width, y);
    }
  }

  @override
  bool shouldRepaint(_BoxCharacters oldDelegate) => color != oldDelegate.color;
}

class TerminalButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;
  final bool primary;
  const TerminalButton(
    this.text, {
    super.key,
    required this.onPressed,
    this.primary = false,
  });
  @override
  Widget build(BuildContext context) {
    final c = context.slate;
    return InkWell(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: primary ? c['accent'] : c['surface'],
          border: Border.all(color: primary ? c['accent'] : c['border']),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: primary ? c['canvas'] : c['text'],
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
