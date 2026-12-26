/// Detects and masks contact details in chat messages and notes
/// (DESIGN.md 10.2). The same rules run on the server (see
/// supabase/migrations); this client copy only gives instant feedback.
enum ContactKind { phone, link, handle, email }

class FilterResult {
  const FilterResult(this.text, this.kinds);
  final String text;
  final Set<ContactKind> kinds;
  bool get flagged => kinds.isNotEmpty;
}

const mask = '•••';

const _digitMap = {
  '٠': '0', '١': '1', '٢': '2', '٣': '3', '٤': '4', //
  '٥': '5', '٦': '6', '٧': '7', '٨': '8', '٩': '9',
  '۰': '0', '۱': '1', '۲': '2', '۳': '3', '۴': '4',
  '۵': '5', '۶': '6', '۷': '7', '۸': '8', '۹': '9',
};

String normalizeDigits(String s) {
  final b = StringBuffer();
  for (final ch in s.split('')) {
    b.write(_digitMap[ch] ?? ch);
  }
  return b.toString();
}

/// Spoken digits, Arabic (with common spellings) and English.
const _numberWords = {
  'صفر': '0',
  'زيرو': '0',
  'zero': '0',
  'واحد': '1',
  'one': '1',
  'اثنين': '2',
  'اثنان': '2',
  'اتنين': '2',
  'two': '2',
  'ثلاث': '3',
  'ثلاثة': '3',
  'ثلاثه': '3',
  'تلاتة': '3',
  'three': '3',
  'اربع': '4',
  'أربع': '4',
  'اربعة': '4',
  'أربعة': '4',
  'اربعه': '4',
  'four': '4',
  'خمس': '5',
  'خمسة': '5',
  'خمسه': '5',
  'five': '5',
  'ست': '6',
  'ستة': '6',
  'سته': '6',
  'six': '6',
  'سبع': '7',
  'سبعة': '7',
  'سبعه': '7',
  'seven': '7',
  'ثمان': '8',
  'ثمانية': '8',
  'ثمانيه': '8',
  'تمانية': '8',
  'eight': '8',
  'تسع': '9',
  'تسعة': '9',
  'تسعه': '9',
  'nine': '9',
};

/// Saudi mobile (05xxxxxxxx, 5xxxxxxxx, 9665xxxxxxxx) or landline (01xxxxxxxx).
final _phonePattern = RegExp(r'(?:966|0)?5\d{8}|01\d{8}');

final _email = RegExp(r'[\w.+-]+@[\w-]+\.[\w.]+');
final _link = RegExp(
  r'(?:https?://|www\.)\S+|\b(?:wa\.me|t\.me|snapchat\.com|instagram\.com)/\S*|\b[\w-]+\.(?:com|net|org|sa|me|io|ly)\b\S*',
  caseSensitive: false,
);
final _handleAfterApp = RegExp(
  r'(واتس\S*|whats\S*|تيليجرام|تلجرام|تلقرام|telegram|سناب\S*|snap\S*|انستا\S*|insta\S*)(\s*[:：]?\s*)(\S+)',
  caseSensitive: false,
);
final _atHandle = RegExp(r'@[A-Za-z0-9_.]{3,}');

FilterResult filterContacts(String input) {
  final kinds = <ContactKind>{};
  var text = normalizeDigits(input);

  String replace(RegExp re, ContactKind kind, [String Function(Match)? f]) =>
      text.replaceAllMapped(re, (m) {
        kinds.add(kind);
        return f == null ? mask : f(m);
      });

  text = replace(_email, ContactKind.email);
  text = replace(_link, ContactKind.link);
  text = replace(
    _handleAfterApp,
    ContactKind.handle,
    (m) => '${m[1]}${m[2]}$mask',
  );
  text = replace(_atHandle, ContactKind.handle);

  // Phone numbers: join consecutive tokens that carry digits or spoken
  // digits, so "05 51 23 45 67" and "صفر خمسة ..." are caught too.
  final tokens = RegExp(r'\S+').allMatches(text).toList();
  final maskRanges = <(int, int)>[];
  var i = 0;
  while (i < tokens.length) {
    if (_tokenDigits(tokens[i][0]!) == null) {
      i++;
      continue;
    }
    var j = i;
    final joined = StringBuffer();
    while (j < tokens.length) {
      final d = _tokenDigits(tokens[j][0]!);
      if (d == null) break;
      joined.write(d);
      j++;
    }
    if (_phonePattern.hasMatch(joined.toString())) {
      kinds.add(ContactKind.phone);
      maskRanges.add((tokens[i].start, tokens[j - 1].end));
    }
    i = j;
  }
  for (final (start, end) in maskRanges.reversed) {
    text = text.replaceRange(start, end, mask);
  }

  return FilterResult(text, kinds);
}

String? _tokenDigits(String token) {
  final digits = token.replaceAll(RegExp(r'\D'), '');
  if (digits.isNotEmpty) return digits;
  var word = token
      .replaceAll(RegExp(r'[^\p{L}]', unicode: true), '')
      .toLowerCase();
  if (word.startsWith('و') && _numberWords.containsKey(word.substring(1))) {
    word = word.substring(1); // "وخمسة"
  }
  return _numberWords[word];
}
