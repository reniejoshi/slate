import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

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
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.windows) {
      return IconButton(
        tooltip: label,
        onPressed: onPressed,
        visualDensity: visualDensity,
        icon: icon,
      );
    }
    return Semantics(
      label: label,
      child: IconButton(
        onPressed: onPressed,
        visualDensity: visualDensity,
        icon: ExcludeSemantics(child: icon),
      ),
    );
  }
}
