import 'package:flutter_test/flutter_test.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_tokens_model.dart';
import 'package:tunas_mekar_jaya/features/auth/data/auth_user_model.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_tokens.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';

import '../fixtures/auth_responses.dart';

void main() {
  group('AuthUserModel', () {
    test('parses customer, staff, and owner JSON payloads faithfully', () {
      final customer = AuthUserModel.fromJson(AuthResponseFixtures.customerUserJson);
      expect(customer.id, 15);
      expect(customer.name, 'Dewi Anggrek');
      expect(customer.email, 'dewi.anggrek@example.com');
      expect(customer.phone, isNull);
      expect(customer.role, AuthUserRole.customer);
      expect(customer.isActive, isTrue);

      final staff = AuthUserModel.fromJson(AuthResponseFixtures.staffUserJson);
      expect(staff.role, AuthUserRole.staff);
      expect(staff.phone, '6281200001111');

      final owner = AuthUserModel.fromJson(AuthResponseFixtures.ownerUserJson);
      expect(owner.role, AuthUserRole.owner);
    });

    test('throws FormatException when role is outside customer/staff/owner', () {
      expect(
        () => AuthUserModel.fromJson(AuthResponseFixtures.invalidRoleUserJson),
        throwsA(isA<FormatException>()),
      );
    });

    test('throws FormatException when is_active is not a bool', () {
      expect(
        () => AuthUserModel.fromJson(AuthResponseFixtures.invalidIsActiveUserJson),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('AuthTokens & AuthTokensModel', () {
    test('parses token pair JSON and redacts secrets in toString()', () {
      final tokens = AuthTokensModel.fromJson(AuthResponseFixtures.tokenPairJson);

      expect(tokens.accessToken, AuthResponseFixtures.accessToken);
      expect(tokens.refreshToken, AuthResponseFixtures.refreshToken);
      expect(tokens.tokenType, 'Bearer');
      expect(tokens.expiresIn, 900);

      final rendered = tokens.toString();
      expect(rendered, 'AuthTokens(redacted)');
      expect(rendered.contains(AuthResponseFixtures.accessToken), isFalse);
      expect(rendered.contains(AuthResponseFixtures.refreshToken), isFalse);
    });

    test('supports value equality via Equatable', () {
      const a = AuthTokens(
        accessToken: 'acc',
        refreshToken: 'ref',
        tokenType: 'Bearer',
        expiresIn: 900,
      );
      const b = AuthTokens(
        accessToken: 'acc',
        refreshToken: 'ref',
        tokenType: 'Bearer',
        expiresIn: 900,
      );

      expect(a, equals(b));
    });
  });
}
