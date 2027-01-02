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
    final hasLegend = title.isNotEmpty || trailing != null;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: c['surface'],
            border: Border.all(color: c['border']),
          ),
          child: Padding(
            padding: EdgeInsets.only(top: hasLegend ? 12 : 0),
            child: Padding(padding: padding, child: child),
          ),
        ),
        if (hasLegend)
          Positioned(
            left: 12,
            top: -9,
            child: Container(
              color: c['canvas'],
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (title.isNotEmpty)
                      Flexible(
                        child: Text(
                          title.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c['accent'],
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    if (title.isNotEmpty && trailing != null)
                      const SizedBox(width: 8),
                    ?trailing,
                  ],
                ),
              ),
            ),
          ),
      ],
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
