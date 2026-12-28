/// Which way a text runs.
library;

import 'dart:ui' show TextDirection;

final RegExp _letter = RegExp(r'\p{L}', unicode: true);

/// The direction of [text], from its first letter.
///
/// A formula or a number runs from left to right also in an app that runs from
/// right to left, where `-1.5` would otherwise become `1.5-`. A title in
/// Arabic or Hebrew runs from right to left also in an app that doesn't.
TextDirection textDirectionOf(String text) {
  final letter = _letter.firstMatch(text)?.group(0)!.runes.first;
  return letter != null && _isRightToLeft(letter)
      ? TextDirection.rtl
      : TextDirection.ltr;
}

/// [text] with invisible marks around it, so that it keeps its own direction
/// inside a longer text.
String isolateDirection(String text) => '\u2068$text\u2069';

final RegExp _arabicDigit = RegExp('[\u0660-\u0669]');

/// [number] so that it can stand beside another one.
///
/// Two numbers in Arabic digits otherwise change places, also in a text that
/// runs from left to right.
String isolateNumber(String number) =>
    number.contains(_arabicDigit) ? isolateDirection(number) : number;

// Hebrew, Arabic and the scripts between and after them, their presentation
// forms, and the two ranges that Unicode keeps for more of them.
bool _isRightToLeft(int letter) =>
    (letter >= 0x0590 && letter <= 0x08FF) ||
    (letter >= 0xFB1D && letter <= 0xFDFF) ||
    (letter >= 0xFE70 && letter <= 0xFEFF) ||
    (letter >= 0x10800 && letter <= 0x10FFF) ||
    (letter >= 0x1E800 && letter <= 0x1EFFF);
