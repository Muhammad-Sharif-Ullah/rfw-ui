/// The rule table behind `ui.check`: how a field's text is punctuated as it is
/// typed, and whether it is a usable answer.
///
/// rfw `switch` matches literals, so a remote form can ask whether a field is
/// empty and nothing more. Anything with a shape -- a zip, a date, an email --
/// is judged here. A rule this table does not know passes, so a newer file is
/// never blocked by an older app.
library;

/// The rules whose answer cannot change once it is yes -- five digits of a zip
/// are five digits -- so `ui.check` publishes their verdict as they are typed.
const Set<String> uiCheckFixedLength = <String>{'zip', 'state', 'date', 'phone', 'ssn', 'dob', 'requiredPhone', 'expiry'};

/// [value] with its separators put in for [rule]: `01011990` is `01/01/1990`
/// as a date, `8004444444` is `(800) 444-4444` as a phone, and an initial is
/// one capital letter.
String uiCheckMask(String rule, String value) {
  if (rule == 'initial') {
    final String letters = value.replaceAll(RegExp('[^A-Za-z]'), '');
    return letters.isEmpty ? '' : letters[0].toUpperCase();
  }
  final String kind = switch (rule) {
    'requiredPhone' => 'phone',
    'dob' => 'date',
    _ => rule,
  };
  final (int max, Map<int, String> marks) = switch (kind) {
    'expiry' => (4, const <int, String>{2: '/'}),
    'ssn' => (9, const <int, String>{3: '-', 5: '-'}),
    'date' => (8, const <int, String>{2: '/', 4: '/'}),
    'phone' => (10, const <int, String>{0: '(', 3: ') ', 6: '-'}),
    _ => (0, const <int, String>{}),
  };
  if (max == 0) {
    return value;
  }
  final String digits = _digits(value);
  final StringBuffer out = StringBuffer();
  for (int at = 0; at < digits.length && at < max; at++) {
    out
      ..write(marks[at] ?? '')
      ..write(digits[at]);
  }
  return out.toString();
}

/// Whether [value] is a usable answer of kind [rule]. Deliberately plain; an
/// unknown rule passes.
bool uiCheckPasses(String rule, String value) {
  final String text = value.trim();
  switch (rule) {
    case 'name':
    case 'city':
      return text.length >= 2 && RegExp(r"^[A-Za-z][A-Za-z '\-.]*$").hasMatch(text);
    // Nobody has to have a middle initial.
    case 'initial':
      return text.isEmpty || RegExp(r'^[A-Za-z]$').hasMatch(text);
    case 'state':
      return RegExp(r'^[A-Za-z]{2}$').hasMatch(text);
    case 'zip':
      return RegExp(r'^\d{5}$').hasMatch(text);
    case 'address':
      return text.length >= 4 && RegExp(r'\d').hasMatch(text);
    // Optional: nothing is an answer, half a number is not.
    case 'phone':
      return text.isEmpty || _digits(text).length == 10;
    case 'email':
      return text.isEmpty || _isEmail(text);
    case 'date':
      return _isAdultDate(text, minYear: 0);
    case 'requiredPhone':
      return !text.startsWith('+1') && _digits(text).length == 10;
    case 'ssn':
      return _digits(text).length == 9;
    case 'dob':
      return _isAdultDate(text, minYear: 1900);
    case 'requiredEmail':
      return _isEmail(text);
    case 'driverLicense':
      return text.length >= 6 && text.length <= 14;
    // At least three characters, and not a number on its own.
    case 'employer':
      return text.length >= 3 && RegExp(r'[A-Za-z]').hasMatch(text);
    case 'number':
      return text.isNotEmpty && num.tryParse(text) != null;
    case 'years':
      return RegExp(r'^\d{1,2}$').hasMatch(text);
    // Twelve months is a year; nothing is fine, the years carry the time.
    case 'months':
      final int? months = int.tryParse(text);
      return text.isEmpty || (months != null && months >= 0 && months <= 11);
    case 'routing':
      return _isRouting(text);
    case 'account':
      return RegExp(r'^\d{4,17}$').hasMatch(text);
    case 'card':
      return RegExp(r'^\d{13,16}$').hasMatch(text);
    case 'expiry':
      return RegExp(r'^(0[1-9]|1[0-2])/\d{2}$').hasMatch(text);
    case 'cvv':
      return RegExp(r'^\d{3,4}$').hasMatch(text);
    case 'text':
      return text.isNotEmpty;
    default:
      return true;
  }
}

String _digits(String text) => text.replaceAll(RegExp(r'[^0-9]'), '');

/// MM/DD/YYYY, a day that exists, not in a future year, and someone 18 or
/// over. `date` also caps the age at 120; `dob` wants a year from 1900 on.
bool _isAdultDate(String text, {required int minYear}) {
  final RegExpMatch? parts = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(text);
  if (parts == null) {
    return false;
  }
  final int month = int.parse(parts.group(1)!);
  final int day = int.parse(parts.group(2)!);
  final int year = int.parse(parts.group(3)!);
  final DateTime now = DateTime.now();
  if (month < 1 || month > 12 || day < 1 || year < minYear || year > now.year) {
    return false;
  }
  final DateTime born = DateTime(year, month, day);
  if (born.year != year || born.month != month || born.day != day) {
    return false;
  }
  final bool birthdayPassed = now.month > month || (now.month == month && now.day >= day);
  final int age = now.year - year - (birthdayPassed ? 0 : 1);
  return age >= 18 && (minYear > 0 || age <= 120);
}

/// An unquoted address: a local part of letters, digits and the usual
/// symbols with no leading, trailing or doubled dot, and a domain of two or
/// more labels ending in two or more letters.
bool _isEmail(String text) {
  final int at = text.indexOf('@');
  if (at <= 0 || at == text.length - 1) {
    return false;
  }
  final String local = text.substring(0, at);
  final String domain = text.substring(at + 1);
  if (!RegExp(r"^[A-Za-z0-9!#$%&'*+/=?^_`{|}~-]+(\.[A-Za-z0-9!#$%&'*+/=?^_`{|}~-]+)*$").hasMatch(local)) {
    return false;
  }
  final List<String> labels = domain.split('.');
  if (labels.length < 2) {
    return false;
  }
  final RegExp label = RegExp(r'^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$');
  return labels.every(label.hasMatch) && RegExp(r'^[A-Za-z]{2,}$').hasMatch(labels.last);
}

/// A US ABA routing number: nine digits whose 3-7-1 weighted sum is a
/// multiple of ten.
bool _isRouting(String text) {
  if (!RegExp(r'^\d{9}$').hasMatch(text)) {
    return false;
  }
  const List<int> weights = <int>[3, 7, 1, 3, 7, 1, 3, 7, 1];
  int sum = 0;
  for (int i = 0; i < 9; i++) {
    sum += weights[i] * int.parse(text[i]);
  }
  return sum % 10 == 0;
}
