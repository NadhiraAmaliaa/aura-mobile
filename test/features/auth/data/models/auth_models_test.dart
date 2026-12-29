import 'package:aura_mobile/features/auth/data/models/auth_models.dart';
import 'package:aura_mobile/features/auth/data/models/university_model.dart';
import 'package:aura_mobile/features/auth/data/models/user_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// Contract tests locking the JSON shape the backend actually emits for
/// `POST /auth/login` and `GET /auth/me`.
///
/// Background: login once failed with a generic "unexpected error" because the
/// backend serialized `intern.division_id` as the JSON *string* `"11"` while
/// the model expects an `int`. `(json['division_id'] as num?)` then threw a
/// `TypeError` deep inside `fromJson`. `flutter analyze` cannot catch that — it
/// only surfaces at runtime — so these tests parse a realistic payload and
/// assert the decoded types, guarding against the same contract drift.
void main() {
  group('LoginResponse.fromJson', () {
    // Mirrors the exact `UserResource` output verified against the running API
    // (see the AuthController login response: {token, token_type, user}).
    final loginJson = <String, dynamic>{
      'token': '42|abcdefghijklmnopqrstuvwxyz',
      'token_type': 'Bearer',
      'user': <String, dynamic>{
        'id': 17,
        'name': 'Boba',
        'email': null,
        'role': 'intern',
        'is_active': true,
        'intern': <String, dynamic>{
          'id': 10,
          'nim': '20304446',
          'phone': null,
          'status': 'active',
          'start_date': '2026-07-05',
          'end_date': '2026-07-31',
          'division_id': 11,
        },
      },
    };

    test('parses the canonical success payload without throwing', () {
      final response = LoginResponse.fromJson(loginJson);

      expect(response.token, '42|abcdefghijklmnopqrstuvwxyz');
      expect(response.tokenType, 'Bearer');
      expect(response.user.id, 17);
      expect(response.user.name, 'Boba');
      expect(response.user.email, isNull);
      expect(response.user.role, 'intern');
      expect(response.user.isActive, isTrue);
    });

    test('decodes the nested intern with an integer division_id', () {
      final intern = LoginResponse.fromJson(loginJson).user.intern;

      expect(intern, isNotNull);
      expect(intern!.id, 10);
      expect(intern.nim, '20304446');
      expect(intern.phone, isNull);
      expect(intern.status, 'active');
      expect(intern.startDate, '2026-07-05');
      expect(intern.endDate, '2026-07-31');
      // The regression guard: this must be an int, not a String. If the API
      // ever reverts to emitting `"11"`, decoding throws here instead of
      // silently surfacing as a generic error at login time.
      expect(intern.divisionId, isA<int>());
      expect(intern.divisionId, 11);
    });
  });

  group('UserModel.fromJson', () {
    test('treats a missing intern (not loaded) as null', () {
      final user = UserModel.fromJson(<String, dynamic>{
        'id': 1,
        'name': 'Supervisor',
        'email': 'sv@example.com',
        'role': 'supervisor',
        'is_active': true,
      });

      expect(user.intern, isNull);
      expect(user.email, 'sv@example.com');
    });

    test('defaults is_active to true when the key is absent', () {
      final user = UserModel.fromJson(<String, dynamic>{
        'id': 2,
        'name': 'Legacy',
        'role': 'intern',
      });

      expect(user.isActive, isTrue);
    });
  });

  group('InternModel institution type', () {
    // The intern block of `UserResource`, in its current key order.
    Map<String, dynamic> internJson({
      required String nim,
      Object? institutionType,
      bool withType = true,
    }) => <String, dynamic>{
      'id': 10,
      'nim': nim,
      'phone': null,
      'status': 'active',
      'university': 'Institusi',
      if (withType) 'institution_type': institutionType,
      'major': 'Program',
      'program': 'Magang Reguler',
      'division': 'Divisi',
      'start_date': '2026-07-05',
      'end_date': '2026-07-31',
      'division_id': 11,
    };

    test('a university participant: NIM and Program Studi, NIM kept as '
        'sent', () {
      final intern = InternModel.fromJson(
        internJson(
          nim: '21/473857/PA/20504',
          institutionType: InstitutionType.higherEducation,
        ),
      );

      expect(intern.institutionType, 'perguruan_tinggi');
      expect(intern.nim, '21/473857/PA/20504');
      expect(intern.identifierLabel, 'NIM');
      expect(intern.studyProgramLabel, 'Program Studi');
    });

    test('a school participant: NISN with its leading zeros, and Jurusan', () {
      final intern = InternModel.fromJson(
        internJson(nim: '0012345678', institutionType: InstitutionType.school),
      );

      expect(intern.institutionType, 'sekolah');
      expect(intern.nim, '0012345678');
      expect(intern.identifierLabel, 'NISN');
      expect(intern.studyProgramLabel, 'Jurusan');
    });

    test('no institution record (null): the generic names', () {
      final intern = InternModel.fromJson(internJson(nim: '20304446'));

      expect(intern.institutionType, isNull);
      expect(intern.identifierLabel, 'Nomor Identitas');
      expect(intern.studyProgramLabel, 'Program Studi/Jurusan');
      expect(intern.showsStudyProgram, isTrue);
    });

    test('an older response without the key: null, the generic names', () {
      final intern = InternModel.fromJson(
        internJson(nim: '20304446', withType: false),
      );

      expect(intern.institutionType, isNull);
      expect(intern.identifierLabel, 'Nomor Identitas');
      expect(intern.studyProgramLabel, 'Program Studi/Jurusan');
    });

    test('a type this app does not know, without names from the server', () {
      final intern = InternModel.fromJson(
        internJson(nim: '20304446', institutionType: 'lainnya'),
      );

      expect(intern.identifierLabel, 'Nomor Identitas');
      expect(intern.studyProgramLabel, 'Prodi/Jurusan');
      expect(intern.showsStudyProgram, isTrue);
    });

    test('an older response: no names from the server, study programs '
        'used', () {
      final intern = InternModel.fromJson(
        internJson(
          nim: '21/473857/PA/20504',
          institutionType: InstitutionType.higherEducation,
        ),
      );

      expect(intern.serverIdentifierLabel, isNull);
      expect(intern.usesStudyProgram, isNull);
      expect(intern.serverStudyProgramLabel, isNull);
      expect(intern.showsStudyProgram, isTrue);
    });
  });

  group('InternModel names from the server', () {
    Map<String, dynamic> internJson({
      required String nim,
      required String institutionType,
      Object? identifierLabel,
      Object? usesStudyProgram,
      Object? studyProgramLabel,
    }) => <String, dynamic>{
      'id': 10,
      'nim': nim,
      'status': 'active',
      'university': 'Institusi',
      'institution_type': institutionType,
      'major': null,
      'identifier_label': identifierLabel,
      'uses_study_program': usesStudyProgram,
      'study_program_label': studyProgramLabel,
    };

    test('a type without study programs: its identifier name, no study '
        'program, the identifier kept as sent', () {
      final intern = InternModel.fromJson(
        internJson(
          nim: '00123A',
          institutionType: 'pekerja_casual',
          identifierLabel: 'Nomor Pekerja',
          usesStudyProgram: false,
        ),
      );

      expect(intern.nim, '00123A');
      expect(intern.identifierLabel, 'Nomor Pekerja');
      expect(intern.showsStudyProgram, isFalse);
      expect(intern.serverStudyProgramLabel, isNull);
    });

    test('a type with study programs: Prodi/Jurusan', () {
      final intern = InternModel.fromJson(
        internJson(
          nim: 'REG-0001',
          institutionType: 'lembaga_pelatihan',
          identifierLabel: 'Nomor Registrasi',
          usesStudyProgram: true,
          studyProgramLabel: 'Prodi/Jurusan',
        ),
      );

      expect(intern.identifierLabel, 'Nomor Registrasi');
      expect(intern.showsStudyProgram, isTrue);
      expect(intern.studyProgramLabel, 'Prodi/Jurusan');
    });

    test('the built-in types as the server names them', () {
      final university = InternModel.fromJson(
        internJson(
          nim: '21/473857/PA/20504',
          institutionType: InstitutionType.higherEducation,
          identifierLabel: 'NIM',
          usesStudyProgram: true,
          studyProgramLabel: 'Program Studi',
        ),
      );
      final school = InternModel.fromJson(
        internJson(
          nim: '0012345678',
          institutionType: InstitutionType.school,
          identifierLabel: 'NISN',
          usesStudyProgram: true,
          studyProgramLabel: 'Jurusan',
        ),
      );

      expect(
        [university.identifierLabel, university.studyProgramLabel],
        ['NIM', 'Program Studi'],
      );
      expect(
        [school.identifierLabel, school.studyProgramLabel],
        ['NISN', 'Jurusan'],
      );
    });

    test('blank names from the server fall back as if absent', () {
      final intern = InternModel.fromJson(
        internJson(
          nim: '0012345678',
          institutionType: InstitutionType.school,
          identifierLabel: '  ',
          studyProgramLabel: '',
        ),
      );

      expect(intern.identifierLabel, 'NISN');
      expect(intern.studyProgramLabel, 'Jurusan');
    });

    test('the names survive the cache round trip', () {
      final intern = InternModel.fromJson(
        internJson(
          nim: '00123A',
          institutionType: 'pekerja_casual',
          identifierLabel: 'Nomor Pekerja',
          usesStudyProgram: false,
        ),
      );

      final cached = InternModel.fromJson(intern.toJson());

      expect(cached, intern);
      expect(cached.toJson()['identifier_label'], 'Nomor Pekerja');
      expect(cached.toJson()['uses_study_program'], isFalse);
    });
  });

  group('University.fromJson', () {
    test('carries the identifier name when the server sends it', () {
      final university = University.fromJson(<String, dynamic>{
        'id': 3,
        'name': 'Pekerja Casual Regional I',
        'identifier_label': 'Nomor Pekerja',
      });

      expect(university.identifierLabel, 'Nomor Pekerja');
    });

    test('an older server sends id and name only', () {
      final university = University.fromJson(<String, dynamic>{
        'id': 1,
        'name': 'Universitas Gadjah Mada',
      });

      expect(
        university,
        const University(id: 1, name: 'Universitas Gadjah Mada'),
      );
      expect(university.identifierLabel, isNull);
    });
  });

  group('UserEnvelope.fromJson', () {
    test('unwraps the /auth/me data wrapper', () {
      final envelope = UserEnvelope.fromJson(<String, dynamic>{
        'data': <String, dynamic>{
          'id': 17,
          'name': 'Boba',
          'email': null,
          'role': 'intern',
          'is_active': true,
          'intern': <String, dynamic>{
            'id': 10,
            'nim': '20304446',
            'phone': null,
            'status': 'active',
            'start_date': '2026-07-05',
            'end_date': '2026-07-31',
            'division_id': 11,
          },
        },
      });

      expect(envelope.data.id, 17);
      expect(envelope.data.intern?.divisionId, 11);
    });
  });
}
