import 'dart:convert';
import 'package:crypto/crypto.dart';

/// Implements Bilibili's WBI request signing algorithm (`wts` + `w_rid`).
class WbiSigner {
  const WbiSigner._();

  static const List<int> mixinKeyEncTab = [
    46, 47, 18, 2, 53, 8, 23, 32, 15, 50, 10, 31, 58, 3, 45, 35,
    27, 43, 5, 49, 33, 9, 42, 19, 29, 28, 14, 39, 12, 38, 41, 13,
    37, 48, 7, 16, 24, 55, 40, 61, 26, 17, 0, 1, 60, 51, 30, 4,
    22, 25, 54, 21, 56, 59, 6, 63, 57, 62, 11, 36, 20, 34, 44, 52,
  ];

  /// Extracts the key stem from a WBI image URL (e.g. `.../7cd084941338484aae1ad9425b84077c.png`).
  static String extractKey(String url) {
    if (url.isEmpty) return '';
    final lastSlash = url.lastIndexOf('/');
    final fileName = lastSlash >= 0 ? url.substring(lastSlash + 1) : url;
    final dot = fileName.indexOf('.');
    return dot >= 0 ? fileName.substring(0, dot) : fileName;
  }

  /// Derives the 32-character mixin key from `imgKey` + `subKey`.
  static String getMixinKey(String imgKey, String subKey) {
    final orig = '$imgKey$subKey';
    if (orig.isEmpty) return '';
    final buffer = StringBuffer();
    for (final index in mixinKeyEncTab) {
      if (index < orig.length) {
        buffer.write(orig[index]);
      }
      if (buffer.length == 32) break;
    }
    return buffer.toString();
  }

  /// Signs query parameters and returns a URL-encoded query string ending with `w_rid`.
  static String signQueryString(
    Map<String, dynamic> params,
    String mixinKey, {
    int? timestampSec,
  }) {
    final signed = signParams(params, mixinKey, timestampSec: timestampSec);
    return signed.entries
        .map((e) => '${_encodeWbi(e.key)}=${_encodeWbi(e.value)}')
        .join('&');
  }

  /// Signs query parameters and returns a map containing sorted values, `wts`, and `w_rid`.
  static Map<String, String> signParams(
    Map<String, dynamic> params,
    String mixinKey, {
    int? timestampSec,
  }) {
    final wts = timestampSec ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);
    final sanitized = <String, String>{};
    for (final entry in params.entries) {
      sanitized[entry.key] = _stripSpecialChars(entry.value.toString());
    }
    sanitized['wts'] = '$wts';

    final sortedKeys = sanitized.keys.toList()..sort();
    final ordered = <String, String>{
      for (final k in sortedKeys) k: sanitized[k]!,
    };

    final query = ordered.entries
        .map((e) => '${_encodeWbi(e.key)}=${_encodeWbi(e.value)}')
        .join('&');
    final wRid = md5.convert(utf8.encode('$query$mixinKey')).toString();

    return {
      ...ordered,
      'w_rid': wRid,
    };
  }

  static String _stripSpecialChars(String value) {
    return value.replaceAll(RegExp(r"[!'()*]"), '');
  }

  /// Uses `Uri.encodeComponent` (uppercase hex, `%20` for spaces, matching Bilibili WBI spec).
  static String _encodeWbi(String input) {
    return Uri.encodeComponent(input);
  }
}
