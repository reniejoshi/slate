import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/theme.dart';

class MarkdownTitle extends StatefulWidget {
  final String title;
  final TextStyle style;
  const MarkdownTitle(this.title, {super.key, required this.style});

  @override
  State<MarkdownTitle> createState() => _MarkdownTitleState();
}

class _MarkdownTitleState extends State<MarkdownTitle> {
  static final links = RegExp(r'\[([^\]]+)\]\((https?://[^\s)]+)\)');
  final recognizers = <TapGestureRecognizer>[];

  void clearRecognizers() {
    for (final recognizer in recognizers) {
      recognizer.dispose();
    }
    recognizers.clear();
  }

  @override
  void dispose() {
    clearRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    clearRecognizers();
    final spans = <InlineSpan>[];
    var offset = 0;
    for (final match in links.allMatches(widget.title)) {
      spans.add(TextSpan(text: widget.title.substring(offset, match.start)));
      final uri = Uri.parse(match.group(2)!);
      final recognizer = TapGestureRecognizer()..onTap = () => launchUrl(uri);
      recognizers.add(recognizer);
      spans.add(
        TextSpan(
          text: match.group(1),
          style: TextStyle(
            color: context.slate['accent'],
            decoration: TextDecoration.underline,
          ),
          recognizer: recognizer,
        ),
      );
      offset = match.end;
    }
    spans.add(TextSpan(text: widget.title.substring(offset)));
    return Text.rich(TextSpan(style: widget.style, children: spans));
  }
}
