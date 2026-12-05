import 'package:flutter_test/flutter_test.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_form_validator.dart';

void main() {
  group('AuthFormValidator (Parity with AuthValidationRules.php)', () {
    group('validateName', () {
      test('accepts valid trimmed names between 2 and 120 chars', () {
        expect(AuthFormValidator.validateName('  Dewi Anggrek  '), isNull);
        expect(AuthFormValidator.validateName('AB'), isNull);
        expect(AuthFormValidator.validateName('A' * 120), isNull);
      });

      test('rejects empty, too short, too long, and control characters', () {
        expect(AuthFormValidator.validateName(null), isNotNull);
        expect(AuthFormValidator.validateName('   '), isNotNull);
        expect(AuthFormValidator.validateName(' A '), isNotNull);
        expect(AuthFormValidator.validateName('A' * 121), isNotNull);
        expect(AuthFormValidator.validateName('Dewi\nAnggrek'), isNotNull);
        expect(AuthFormValidator.validateName('Dewi\rAnggrek'), isNotNull);
        expect(AuthFormValidator.validateName('Dewi\x00Anggrek'), isNotNull);
        expect(AuthFormValidator.validateName('Dewi\x7FAnggrek'), isNotNull);
      });
    });

    group('validateEmail', () {
      test('accepts valid trimmed emails up to 191 chars', () {
        expect(AuthFormValidator.validateEmail('  rina.kusuma@mail.id  '), isNull);
        expect(AuthFormValidator.validateEmail('user+tag@sub.domain.co.id'), isNull);
      });

      test('rejects empty, malformed, and >191 char emails', () {
        expect(AuthFormValidator.validateEmail(null), isNotNull);
        expect(AuthFormValidator.validateEmail(''), isNotNull);
        expect(AuthFormValidator.validateEmail('rina.kusuma@mail'), isNotNull);
        expect(AuthFormValidator.validateEmail('bukan-email'), isNotNull);
        final tooLong = '${'a' * 185}@mail.id';
        expect(tooLong.length, greaterThan(191));
        expect(AuthFormValidator.validateEmail(tooLong), isNotNull);
      });
    });

    group('validateLoginPassword', () {
      test('accepts 1..72 chars without trimming spaces', () {
        expect(AuthFormValidator.validateLoginPassword(' '), isNull);
        expect(AuthFormValidator.validateLoginPassword('a' * 72), isNull);
      });

      test('rejects null, empty, and >72 chars', () {
        expect(AuthFormValidator.validateLoginPassword(null), isNotNull);
        expect(AuthFormValidator.validateLoginPassword(''), isNotNull);
        expect(AuthFormValidator.validateLoginPassword('a' * 73), isNotNull);
      });
    });

    group('validateNewPassword', () {
      test('accepts 8..72 chars without trimming leading/trailing spaces', () {
        expect(AuthFormValidator.validateNewPassword('  123456'), isNull);
        expect(AuthFormValidator.validateNewPassword('MekarIndah#2026'), isNull);
        expect(AuthFormValidator.validateNewPassword('a' * 72), isNull);
      });

      test('rejects null, <8 chars, and >72 chars', () {
        expect(AuthFormValidator.validateNewPassword(null), isNotNull);
        expect(AuthFormValidator.validateNewPassword('1234567'), isNotNull);
        expect(AuthFormValidator.validateNewPassword('a' * 73), isNotNull);
      });
    });

    group('validateOtp', () {
      test('accepts exactly 6 numeric digits', () {
        expect(AuthFormValidator.validateOtp('482910'), isNull);
        expect(AuthFormValidator.validateOtp('000001'), isNull);
      });

      test('rejects non-6-digit or non-numeric strings', () {
        expect(AuthFormValidator.validateOtp(null), isNotNull);
        expect(AuthFormValidator.validateOtp(''), isNotNull);
        expect(AuthFormValidator.validateOtp('12345'), isNotNull);
        expect(AuthFormValidator.validateOtp('1234567'), isNotNull);
        expect(AuthFormValidator.validateOtp('48291a'), isNotNull);
        expect(AuthFormValidator.validateOtp(' 482910 '), isNotNull);
      });
    });
  });
}
