import 'package:flutter/material.dart';

const defaultColors = <String, int>{
  'canvas': 0xff111317,
  'surface': 0xff181b20,
  'highlight': 0xff22262e,
  'text': 0xffeaeae6,
  'muted': 0xff7d8491,
  'border': 0xff2d333f,
  'accent': 0xffa3be8c,
  'today': 0xffebcb8b,
  'overdue': 0xffbf616a,
};

const palettes = <String, Map<String, int>>{
  'Chalk Terminal': defaultColors,
  'Catppuccin Mocha': {
    'canvas': 0xff1e1e2e,
    'surface': 0xff181825,
    'highlight': 0xff313244,
    'text': 0xffcdd6f4,
    'muted': 0xffa6adc8,
    'border': 0xff45475a,
    'accent': 0xffcba6f7,
    'today': 0xfff9e2af,
    'overdue': 0xfff38ba8,
  },
  'Amber Phosphor': {
    'today': 0xffebcb8b,
    'overdue': 0xffbf616a,
    'canvas': 0xff17120c,
    'surface': 0xff21190e,
    'highlight': 0xff352719,
    'text': 0xffffd28a,
    'muted': 0xffa38860,
    'border': 0xff493824,
    'accent': 0xffffb84d,
  },
  'Nord Slate': {
    'today': 0xffebcb8b,
    'overdue': 0xffbf616a,
    'canvas': 0xff242933,
    'surface': 0xff2e3440,
    'highlight': 0xff3b4252,
    'text': 0xffeceff4,
    'muted': 0xff8996a8,
    'border': 0xff434c5e,
    'accent': 0xff88c0d0,
  },
  'Monochrome Chalk': {
    'today': 0xffebcb8b,
    'overdue': 0xffbf616a,
    'canvas': 0xff151515,
    'surface': 0xff202020,
    'highlight': 0xff303030,
    'text': 0xffeeeeee,
    'muted': 0xff999999,
    'border': 0xff444444,
    'accent': 0xffdddddd,
  },
};

class SlateColors extends ThemeExtension<SlateColors> {
  final Map<String, int> values;
  const SlateColors(this.values);
  Color operator [](String key) => Color(values[key] ?? defaultColors[key]!);
  @override
  SlateColors copyWith({Map<String, int>? values}) =>
      SlateColors(values ?? this.values);
  @override
  SlateColors lerp(covariant SlateColors? other, double t) =>
      t < 0.5 || other == null ? this : other;
}

extension SlateTheme on BuildContext {
  SlateColors get slate => Theme.of(this).extension<SlateColors>()!;
}
