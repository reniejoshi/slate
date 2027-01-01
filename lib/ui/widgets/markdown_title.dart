import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:url_launcher/url_launcher.dart';

import '../../models/theme.dart';

class _UnderlineSyntax extends md.InlineSyntax {
  _UnderlineSyntax() : super(r'<u>(.*?)</u>');
  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Element.text('u', match.group(1)!));
    return true;
  }
}

class MarkdownTitle extends StatefulWidget {
  final String title;
  final TextStyle style;
  final int? maxLines;
  final bool softenEmoji;
  const MarkdownTitle(
    this.title, {
    super.key,
    required this.style,
    this.maxLines,
    this.softenEmoji = false,
  });

  @override
  State<MarkdownTitle> createState() => _MarkdownTitleState();
}

class _MarkdownTitleState extends State<MarkdownTitle> {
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

  InlineSpan span(md.Node node, [GestureRecognizer? inherited]) {
    if (node is md.Text) {
      if (widget.softenEmoji) {
        final emoji = RegExp(
          r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}](?:\uFE0F|[\u{1F3FB}-\u{1F3FF}]|\u200D[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}])*',
          unicode: true,
        );
        final spans = <InlineSpan>[];
        var offset = 0;
        for (final match in emoji.allMatches(node.text)) {
          spans.add(
            TextSpan(
              text: node.text.substring(offset, match.start),
              recognizer: inherited,
            ),
          );
          spans.add(
            TextSpan(
              text: match.group(0),
              recognizer: inherited,
              style: TextStyle(
                fontSize: (widget.style.fontSize ?? 15) * .85,
                color: context.slate['muted'],
              ),
            ),
          );
          offset = match.end;
        }
        spans.add(
          TextSpan(text: node.text.substring(offset), recognizer: inherited),
        );
        return TextSpan(children: spans);
      }
      return TextSpan(text: node.text, recognizer: inherited);
    }
    if (node is! md.Element) return const TextSpan();
    TextStyle? style;
    GestureRecognizer? recognizer;
    switch (node.tag) {
      case 'strong':
        style = const TextStyle(fontWeight: FontWeight.bold);
      case 'em':
        style = const TextStyle(fontStyle: FontStyle.italic);
      case 'u':
        style = const TextStyle(decoration: TextDecoration.underline);
      case 'del':
        style = const TextStyle(decoration: TextDecoration.lineThrough);
      case 'code':
        style = const TextStyle(
          fontFamily: 'JetBrains Mono',
          backgroundColor: Color(0xff30343b),
        );
      case 'a':
        final uri = Uri.tryParse(node.attributes['href'] ?? '');
        if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
          final tap = TapGestureRecognizer()..onTap = () => launchUrl(uri);
          recognizers.add(tap);
          recognizer = tap;
          style = TextStyle(
            color: context.slate['accent'],
            decoration: TextDecoration.underline,
          );
        }
    }
    return TextSpan(
      style: style,
      recognizer: recognizer,
      children: node.children
          ?.map((child) => span(child, recognizer ?? inherited))
          .toList(),
      text: node.children == null ? node.textContent : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    clearRecognizers();
    final document = md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
      inlineSyntaxes: [_UnderlineSyntax()],
      encodeHtml: false,
    );
    return Text.rich(
      TextSpan(
        style: widget.style,
        children: document
            .parseInline(widget.title)
            .map((node) => span(node))
            .toList(),
      ),
      maxLines: widget.maxLines,
      overflow: widget.maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}
