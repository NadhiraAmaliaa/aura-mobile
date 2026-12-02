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

    test('titles are not recognised: kept deliberately simple', () {
      expect(greetingName('Dr. Reno Kurniawan'), 'Dr');
    });

    test('no usable name gives none', () {
      for (final fullName in ['', '   ', '-', '. , ;']) {
        expect(greetingName(fullName), isNull, reason: '"$fullName"');
      }
    });
  });
}
