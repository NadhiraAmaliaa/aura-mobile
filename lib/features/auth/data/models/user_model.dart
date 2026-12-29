import 'package:freezed_annotation/freezed_annotation.dart';

part 'user_model.freezed.dart';
part 'user_model.g.dart';

/// The authenticated user returned by `/auth/login` and `/auth/me`.
///
/// The mobile app only ever handles interns, so [intern] is expected to be
/// present, but it is modelled as nullable to stay defensive against an
/// unexpected shape.
@freezed
abstract class UserModel with _$UserModel {
  const factory UserModel({
    required int id,
    required String name,
    String? email,
    // Host-relative path (e.g. `/storage/avatars/x.jpg`) or null. Resolve to an
    // absolute URL with `AppEnv.resolveAssetUrl` before loading it.
    @JsonKey(name: 'avatar_url') String? avatarUrl,
    required String role,
    @JsonKey(name: 'is_active') @Default(true) bool isActive,
    InternModel? intern,
  }) = _UserModel;

  factory UserModel.fromJson(Map<String, dynamic> json) =>
      _$UserModelFromJson(json);
}

/// The intern profile nested inside [UserModel].
///
/// `status` mirrors the backend's effective status
/// (`upcoming | active | completed`, from the dates); dates are ISO `yyyy-MM-dd`
/// strings as emitted by the API. [university], [major], [program] and
/// [division] are the resolved master-data names surfaced for the profile's
/// "Informasi Magang" screen.
///
/// [nim] holds the participant's identifier as stored: a NIM (free text, such
/// as `21/473857/PA/20504`), a NISN (ten digits, leading zeros kept) or the
/// number another institution type uses (free text, leading zeros kept).
/// [institutionType] is the type's code (see [InstitutionType]); it is null
/// for a participant without an institution record, in an older API response
/// and in a profile cached before the field existed.
///
/// [serverIdentifierLabel], [usesStudyProgram] and [serverStudyProgramLabel]
/// are what the institution's type calls the identifier and whether the
/// participant has a study program. They are null in an older API response
/// and in a profile cached before them; see [InternInstitutionLabels].
@freezed
abstract class InternModel with _$InternModel {
  const factory InternModel({
    required int id,
    required String nim,
    String? phone,
    required String status,
    String? university,
    @JsonKey(name: 'institution_type') String? institutionType,
    String? major,
    String? program,
    String? division,
    @JsonKey(name: 'start_date') String? startDate,
    @JsonKey(name: 'end_date') String? endDate,
    @JsonKey(name: 'division_id') int? divisionId,
    @JsonKey(name: 'identifier_label') String? serverIdentifierLabel,
    @JsonKey(name: 'uses_study_program') bool? usesStudyProgram,
    @JsonKey(name: 'study_program_label') String? serverStudyProgramLabel,
  }) = _InternModel;

  factory InternModel.fromJson(Map<String, dynamic> json) =>
      _$InternModelFromJson(json);
}

/// The built-in `institution_type` codes the backend sends, and the generic
/// names. Administrators can add other types; the app learns their names from
/// the server (`identifier_label`, `study_program_label`).
abstract final class InstitutionType {
  /// Perguruan Tinggi: the participant has a NIM and a Program Studi.
  static const higherEducation = 'perguruan_tinggi';

  /// Sekolah (SMK, MAK, ...): the participant has a NISN and a Jurusan.
  static const school = 'sekolah';

  /// The identifier's name while the institution's type is not known.
  static const genericIdentifierLabel = 'Nomor Identitas';

  /// The study program's name while the institution's type is not known.
  static const genericStudyProgramLabel = 'Program Studi/Jurusan';

  /// The study program's name at a type other than the built-in ones.
  static const customStudyProgramLabel = 'Prodi/Jurusan';
}

/// What the participant's institution calls their identifier and study
/// program. The server's names come first; without them (an older server, or
/// a profile cached before them) the built-in types keep their names and any
/// other case gets the generic ones.
extension InternInstitutionLabels on InternModel {
  /// NIM, NISN or the name the institution's type sets (for example "Nomor
  /// Pekerja"); "Nomor Identitas" while unknown.
  String get identifierLabel {
    final fromServer = serverIdentifierLabel?.trim();
    if (fromServer != null && fromServer.isNotEmpty) return fromServer;
    return switch (institutionType) {
      InstitutionType.higherEducation => 'NIM',
      InstitutionType.school => 'NISN',
      _ => InstitutionType.genericIdentifierLabel,
    };
  }

  /// Whether the participant has a study program; true while unknown, as
  /// before.
  bool get showsStudyProgram => usesStudyProgram ?? true;

  /// "Program Studi", "Jurusan" or "Prodi/Jurusan" for another type;
  /// "Program Studi/Jurusan" while the type is unknown.
  String get studyProgramLabel {
    final fromServer = serverStudyProgramLabel?.trim();
    if (fromServer != null && fromServer.isNotEmpty) return fromServer;
    return switch (institutionType) {
      InstitutionType.higherEducation => 'Program Studi',
      InstitutionType.school => 'Jurusan',
      null => InstitutionType.genericStudyProgramLabel,
      _ => InstitutionType.customStudyProgramLabel,
    };
  }
}

/// Envelope for `GET /auth/me`, which wraps the user in a `data` key (Laravel
/// `JsonResource` default). `/auth/login` does not wrap, so it is parsed
/// directly into [UserModel].
@freezed
abstract class UserEnvelope with _$UserEnvelope {
  const factory UserEnvelope({required UserModel data}) = _UserEnvelope;

  factory UserEnvelope.fromJson(Map<String, dynamic> json) =>
      _$UserEnvelopeFromJson(json);
}
