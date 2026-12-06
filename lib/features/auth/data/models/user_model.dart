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
/// as `21/473857/PA/20504`) or a NISN (ten digits, leading zeros kept).
/// [institutionType] says which one (see [InstitutionType]); it is null for a
/// participant without an institution record, in an older API response and
/// in a profile cached before the field existed.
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
  }) = _InternModel;

  factory InternModel.fromJson(Map<String, dynamic> json) =>
      _$InternModelFromJson(json);
}

/// The `institution_type` values the backend sends.
abstract final class InstitutionType {
  /// Perguruan Tinggi: the participant has a NIM and a Program Studi.
  static const higherEducation = 'perguruan_tinggi';

  /// Sekolah (SMK, MAK, ...): the participant has a NISN and a Jurusan.
  static const school = 'sekolah';
}

/// What the participant's institution calls their identifier and study
/// program, as the backend names them. While the type is unknown (null, or a
/// value this app does not know) both names are given.
extension InternInstitutionLabels on InternModel {
  /// "NIM", "NISN", or "NIM/NISN" while the type is unknown.
  String get identifierLabel => switch (institutionType) {
    InstitutionType.higherEducation => 'NIM',
    InstitutionType.school => 'NISN',
    _ => 'NIM/NISN',
  };

  /// "Program Studi", "Jurusan", or "Program Studi/Jurusan" while the type is
  /// unknown.
  String get studyProgramLabel => switch (institutionType) {
    InstitutionType.higherEducation => 'Program Studi',
    InstitutionType.school => 'Jurusan',
    _ => 'Program Studi/Jurusan',
  };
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
