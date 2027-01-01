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
    return TerminalOutline(
      color: c['border'],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title.isNotEmpty || trailing != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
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
                  ?trailing,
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
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(border: Border.all(color: color)),
    child: child,
  );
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
