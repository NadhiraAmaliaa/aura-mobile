/// The short name to greet someone by, from their [fullName], or `null` when
/// it holds no usable name. The full name itself is left as it is.
///
/// - Whitespace is normalised and punctuation around a word dropped
///   ("Reno," → Reno), while hyphens and apostrophes inside one stay
///   ("Al-Fatih", "Ma'ruf"). A dot also ends a word ("Dr.Reni").
/// - Leading titles (Dr., Prof., Ir., Hj., …), forms of Muhammad (Muhammad,
///   Mohammad, Moh., Mhd., …) and single-letter initials (M., A., H.) are
///   passed over, in any order: "Dr. Muhammad A. Satria" → Satria. When only
///   Muhammad is left, it is kept ("Dr. Muhammad" → Muhammad); titles and
///   initials alone are no name.
/// - A separate particle Al or El keeps the word after it: "Muhammad Al
///   Fatih" → Al Fatih.
/// - A name stored in all capitals or all lower case is title-cased; any
///   other capitalisation is kept as stored ("McKenzie").
///
/// Deliberately simple: it does not guess nicknames, and only a few short
/// titles are recognised, none of them an ordinary name.
String? greetingName(String fullName) {
  final words = [
    for (final word in fullName.split(_separators))
      if (word.replaceAll(_edgePunctuation, '') case final clean
          when clean.isNotEmpty)
        clean,
  ];

  final start = words.indexWhere((word) => !_passedOver(word));
  if (start == -1) {
    final muhammad = words.where(
      (word) => _muhammad.contains(word.toLowerCase()),
    );
    return muhammad.isEmpty ? null : _titleCase(muhammad.first);
  }

  final name = words[start];
  final particle = _particles.contains(name.toLowerCase());
  return _titleCase(
    particle && start + 1 < words.length ? '$name ${words[start + 1]}' : name,
  );
}

/// Whether [word], leading a name, is passed over: a title, a form of
/// Muhammad or an initial.
bool _passedOver(String word) {
  final lower = word.toLowerCase();
  return word.length == 1 ||
      _titles.contains(lower) ||
      _muhammad.contains(lower);
}

final _separators = RegExp(r'[\s.]+');

/// Anything but a letter or a digit, at either end of a word.
final _edgePunctuation = RegExp(
  r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$',
  unicode: true,
);

/// Common Indonesian titles written before a name ("H." is passed over as an
/// initial).
const _titles = {'dr', 'drg', 'drs', 'dra', 'ir', 'prof', 'hj', 'kh'};

/// Muhammad as Indonesian names commonly spell or shorten it ("M." is passed
/// over as an initial).
const _muhammad = {
  'muhammad',
  'muhamad',
  'mohammad',
  'mohamad',
  'mohammed',
  'muhammed',
  'mochammad',
  'mochamad',
  'muchammad',
  'muchamad',
  'moch',
  'moh',
  'muh',
  'mhd',
};

const _particles = {'al', 'el'};

/// The start of each part of a name: after a space or a hyphen, not after an
/// apostrophe (Ma'ruf).
final _partStart = RegExp(r'(^|[\s-])(\p{L})', unicode: true);

String _titleCase(String name) {
  if (name != name.toUpperCase() && name != name.toLowerCase()) return name;
  return name.toLowerCase().replaceAllMapped(
    _partStart,
    (match) => '${match[1]}${match[2]!.toUpperCase()}',
  );
}
