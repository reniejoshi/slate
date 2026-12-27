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
    return DecoratedBox(
      decoration: BoxDecoration(border: Border.all(color: c['border'])),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 39,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c['border'])),
            ),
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
