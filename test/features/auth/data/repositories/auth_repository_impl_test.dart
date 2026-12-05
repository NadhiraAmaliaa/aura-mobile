import 'dart:convert';
import 'dart:typed_data';

import 'package:aura_mobile/core/network/api_result.dart';
import 'package:aura_mobile/core/storage/secure_storage.dart';
import 'package:aura_mobile/core/storage/storage_keys.dart';
import 'package:aura_mobile/features/auth/data/datasources/auth_api.dart';
import 'package:aura_mobile/features/auth/data/models/user_model.dart';
import 'package:aura_mobile/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// The profile cached on the device, which the app opens with while offline:
/// one cached before `institution_type` existed still loads, and a new one
/// keeps the type and the identifier exactly as the server sent them.
void main() {
  late _MemoryStorage memory;
  late AuthRepositoryImpl repository;

  setUp(() {
    memory = _MemoryStorage();
    final dio = Dio(BaseOptions(baseUrl: 'https://aura.test/api/v1'))
      ..httpClientAdapter = _MeAdapter();
    repository = AuthRepositoryImpl(AuthApi(dio), SecureStorageService(memory));
  });

  test(
    'a profile cached before institution_type existed still loads',
    () async {
      // As the previous app version wrote it: no institution_type key.
      memory.values[StorageKeys.cachedUser] = jsonEncode(<String, dynamic>{
        'id': 17,
        'name': 'Boba',
        'email': null,
        'avatar_url': null,
        'role': 'intern',
        'is_active': true,
        'intern': <String, dynamic>{
          'id': 10,
          'nim': '20304446',
          'phone': null,
          'status': 'active',
          'university': 'Universitas Sumatera Utara',
          'major': 'Teknik Informatika',
          'program': 'Magang Reguler',
          'division': 'Divisi TI',
          'start_date': '2026-07-05',
          'end_date': '2026-07-31',
          'division_id': 11,
        },
      });

      final intern = (await repository.cachedUser())!.intern!;

      expect(intern.nim, '20304446');
      expect(intern.university, 'Universitas Sumatera Utara');
      expect(intern.institutionType, isNull);
      expect(intern.identifierLabel, 'NIM/NISN');
      expect(intern.studyProgramLabel, 'Program Studi/Jurusan');
    },
  );

  test(
    'a profile cached from /auth/me keeps the type and the NISN as sent',
    () async {
      final result = await repository.me();
      expect(result, isA<Success<UserModel>>());

      final cached = jsonDecode(memory.values[StorageKeys.cachedUser]!) as Map;
      expect((cached['intern'] as Map)['institution_type'], 'sekolah');

      final intern = (await repository.cachedUser())!.intern!;
      expect(intern.institutionType, InstitutionType.school);
      expect(intern.nim, '0012345678');
      expect(intern.identifierLabel, 'NISN');
      expect(intern.studyProgramLabel, 'Jurusan');
    },
  );
}

/// Answers `GET /auth/me` with a school participant.
class _MeAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    expect(options.path, endsWith('/auth/me'));
    return ResponseBody.fromString(
      jsonEncode(<String, dynamic>{
        'data': <String, dynamic>{
          'id': 21,
          'name': 'Siswa',
          'email': null,
          'avatar_url': null,
          'role': 'intern',
          'is_active': true,
          'intern': <String, dynamic>{
            'id': 12,
            'nim': '0012345678',
            'phone': null,
            'status': 'active',
            'university': 'SMK Negeri 1 Medan',
            'institution_type': 'sekolah',
            'major': 'Akuntansi',
            'program': 'PKL',
            'division': 'Divisi Keuangan',
            'start_date': '2026-07-05',
            'end_date': '2026-07-31',
            'division_id': 11,
          },
        },
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// In-memory [FlutterSecureStorage].
class _MemoryStorage implements FlutterSecureStorage {
  final values = <String, String>{};

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final key = invocation.namedArguments[#key] as String?;
    switch (invocation.memberName) {
      case #read:
        return Future<String?>.value(values[key]);
      case #write:
        values[key!] = invocation.namedArguments[#value] as String;
        return Future<void>.value();
      case #delete:
        values.remove(key);
        return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }
}
