import 'package:aura_mobile/shared/utils/person_name.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('greetingName', () {
    group('the agreed examples', () {
      for (final (fullName, greeting) in const [
        ('Reno Kurniawan', 'Reno'),
        ('Muhammad Ridwan Saputra', 'Ridwan'),
        ('Muhammad Satrio', 'Satrio'),
        ('Mohammad Fauzan', 'Fauzan'),
        ('Muhammad Al Fatih', 'Al Fatih'),
        ('Muhammad El Ghifari', 'El Ghifari'),
        ('Muhammad Al-Fatih', 'Al-Fatih'),
        ('Muhammad A. Satria', 'Satria'),
        ('M. Rizki Pratama', 'Rizki'),
        ('Dwi Ratna Sari', 'Dwi'),
        ('Nur Aisyah Putri', 'Nur'),
        ('Siti Nurhaliza', 'Siti'),
        ('Muhammad', 'Muhammad'),
        ('Ijatsurijatinikuntonijat', 'Ijatsurijatinikuntonijat'),
      ]) {
        test('$fullName → $greeting', () {
          expect(greetingName(fullName), greeting);
        });
      }
    });

    test('normalises whitespace', () {
      expect(greetingName('  Reno \t  Kurniawan\n'), 'Reno');
      expect(greetingName('Muhammad Satrio'), 'Satrio');
    });

    test('title-cases all capitals or all lower case, keeps the rest', () {
      expect(greetingName('RENO KURNIAWAN'), 'Reno');
      expect(greetingName('reno kurniawan'), 'Reno');
      expect(greetingName('MUHAMMAD AL-FATIH'), 'Al-Fatih');
      expect(greetingName('muhammad el ghifari'), 'El Ghifari');
      expect(greetingName("MA'RUF AMIN"), "Ma'ruf");
      expect(greetingName('McKenzie Putra'), 'McKenzie');
    });

    test('drops punctuation around a word, keeps it inside one', () {
      expect(greetingName('Reno, S.Kom.'), 'Reno');
      expect(greetingName("Ma'ruf Amin"), "Ma'ruf");
      expect(greetingName('"Reno" Kurniawan'), 'Reno');
    });

    test('passes over other forms of Muhammad and initials', () {
      expect(greetingName('Moh. Hasan'), 'Hasan');
      expect(greetingName('Muh. Akbar'), 'Akbar');
      expect(greetingName('Mhd Rizal'), 'Rizal');
      expect(greetingName('Mochammad Iqbal'), 'Iqbal');
      expect(greetingName('A. Rahman'), 'Rahman');
      // Ahmad is a name of its own.
      expect(greetingName('Ahmad Fauzan'), 'Ahmad');
    });

    test('keeps the first word when nothing else is usable', () {
      expect(greetingName('Muhammad A.'), 'Muhammad');
      expect(greetingName('Muhammad Al'), 'Al');
    });

    test('Al or El leading the name keeps the word after it', () {
      expect(greetingName('Al Ghifari Putra'), 'Al Ghifari');
    });

    group('leading titles', () {
      for (final (fullName, greeting) in const [
        ('Dr. Reni', 'Reni'),
        ('Ir. Budi Santoso', 'Budi'),
        ('Hj. Siti Aminah', 'Siti'),
        ('H. Ahmad Fauzan', 'Ahmad'),
        ('Prof. Andi Wijaya', 'Andi'),
        ('Dr. Muhammad Ridwan', 'Ridwan'),
        ('Dr. Muhammad Al Fatih', 'Al Fatih'),
        ('Reno Kurniawan', 'Reno'),
      ]) {
        test('$fullName → $greeting', () {
          expect(greetingName(fullName), greeting);
        });
      }

      test('several titles, initials and Muhammad, in any order', () {
        expect(greetingName('Prof. Dr. Ir. H. Andi Wijaya'), 'Andi');
        expect(greetingName('Hj. Dra. Siti Aminah'), 'Siti');
        expect(greetingName('KH. Ahmad Dahlan'), 'Ahmad');
        expect(greetingName('drg. Ayu Lestari'), 'Ayu');
        expect(greetingName('Drs. M. Rizki Pratama'), 'Rizki');
        expect(greetingName('H. Muhammad Al-Fatih'), 'Al-Fatih');
        expect(greetingName('Dr. Muhammad El Ghifari'), 'El Ghifari');
      });

      test('in any case, with or without a space after the dot', () {
        expect(greetingName('dr. Reni'), 'Reni');
        expect(greetingName('DR. RENI ASTUTI'), 'Reni');
        expect(greetingName('Dr Reni'), 'Reni');
        expect(greetingName('Dr.Reni'), 'Reni');
        expect(greetingName('M.Rizki Pratama'), 'Rizki');
      });

      test('only leading ones: a title after the name is left alone', () {
        expect(greetingName('Reni Astuti, Dr.'), 'Reni');
        expect(greetingName('Budi Santoso Ir'), 'Budi');
      });

      test('ordinary names that start like a title are names', () {
        expect(greetingName('Irma Sari'), 'Irma');
        expect(greetingName('Irawan Saputra'), 'Irawan');
        expect(greetingName('Drajat Santoso'), 'Drajat');
        expect(greetingName('Hjalmar Putra'), 'Hjalmar');
        expect(greetingName('Profita Ayu'), 'Profita');
      });

      test('Muhammad after a title is still a name', () {
        expect(greetingName('Dr. Muhammad'), 'Muhammad');
        expect(greetingName('Dr. Muhammad A.'), 'Muhammad');
      });
    });

    test('no usable name gives none', () {
      for (final fullName in [
        '',
        '   ',
        '-',
        '. , ;',
        // Titles and initials alone.
        'Dr.',
        'Prof. Dr.',
        'Hj.',
        'Prof. Dr. Ir. H.',
        'M.',
        'Dr. A.',
      ]) {
        expect(greetingName(fullName), isNull, reason: '"$fullName"');
      }
    });
  });
}
