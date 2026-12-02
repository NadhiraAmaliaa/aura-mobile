/// The short name to greet someone by, from their [fullName], or `null` when
/// it holds no usable name. The full name itself is left as it is.
///
/// - Whitespace is normalised and punctuation around a word dropped
///   ("Reno," → Reno), while hyphens and apostrophes inside one stay
///   ("Al-Fatih", "Ma'ruf").
/// - Leading forms of Muhammad (Muhammad, Mohammad, Moh., Mhd., …) and
///   single-letter initials (M., A.) are passed over: "Muhammad A. Satria" →
///   Satria. When nothing else is left, the first word is kept: "Muhammad".
/// - A separate particle Al or El keeps the word after it: "Muhammad Al
///   Fatih" → Al Fatih.
/// - A name stored in all capitals or all lower case is title-cased; any
///   other capitalisation is kept as stored ("McKenzie").
///
/// Deliberately simple: it does not guess nicknames, and titles are not
/// recognised ("Dr. Reno" → Dr).
String? greetingName(String fullName) {
  final words = [
    for (final word in fullName.split(_whitespace))
      if (word.replaceAll(_edgePunctuation, '') case final clean
          when clean.isNotEmpty)
        clean,
  ];
  if (words.isEmpty) return null;

  final start = words.indexWhere(
    (word) => word.length > 1 && !_muhammad.contains(word.toLowerCase()),
  );
  if (start == -1) return _titleCase(words.first);

  final name = words[start];
  final particle = _particles.contains(name.toLowerCase());
  return _titleCase(
    particle && start + 1 < words.length ? '$name ${words[start + 1]}' : name,
  );
}

final _whitespace = RegExp(r'\s+');

/// Anything but a letter or a digit, at either end of a word.
final _edgePunctuation = RegExp(
  r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$',
  unicode: true,
);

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
