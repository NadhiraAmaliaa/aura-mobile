import 'dart:io';

/// The user's input for a new Izin Datang Terlambat notice.
///
/// A plain value object (not a JSON DTO): the repository maps it onto the
/// multipart request. The date is never sent; the backend always uses its own
/// today. [attachment] is optional (PDF or image, at most 5 MB, enforced by the
/// backend form request).
class LateArrivalSubmission {
  const LateArrivalSubmission({required this.reason, this.attachment});

  final String reason;
  final File? attachment;
}
