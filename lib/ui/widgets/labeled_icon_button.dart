import 'package:flutter/material.dart';

class LabeledIconButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Widget icon;
  final VisualDensity? visualDensity;

  const LabeledIconButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.icon,
    this.visualDensity,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: IconButton(
      onPressed: onPressed,
      visualDensity: visualDensity,
      icon: ExcludeSemantics(child: icon),
    ),
  );
}
