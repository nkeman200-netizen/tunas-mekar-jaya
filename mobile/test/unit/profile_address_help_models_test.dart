import 'package:flutter_test/flutter_test.dart';
import 'package:tunas_mekar_jaya/core/router/redirect_sanitizer.dart';
import 'package:tunas_mekar_jaya/features/addresses/data/region_item_model.dart';
import 'package:tunas_mekar_jaya/features/addresses/data/user_address_model.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_upsert_input.dart';
import 'package:tunas_mekar_jaya/features/help/data/store_help_model.dart';

import '../fixtures/profile_address_help_fixtures.dart';

void main() {
  group('DTO Models & Redirect Sanitizer (E1-S3b)', () {
    test('RegionItemModel mem-parsing id dan name dengan ketat', () {
      final model = RegionItemModel.fromJson(const {'id': 101, 'name': 'KAB. CILACAP'});
      expect(model.id, 101);
      expect(model.name, 'KAB. CILACAP');

      expect(
        () => RegionItemModel.fromJson(const {'id': 'abc', 'name': 'X'}),
        throwsFormatException,
      );
    });

    test('UserAddressModel mem-parsing semua field termasuk nullable fields', () {
      final raw = ProfileAddressHelpFixtures.addressJson(
        label: null,
        postalCode: null,
        handlingNotes: null,
        isDefault: false,
      );
      final model = UserAddressModel.fromJson(raw);

      expect(model.id, 1);
      expect(model.label, isNull);
      expect(model.recipientName, 'Dewi Anggrek');
      expect(model.provinceId, 10);
      expect(model.cityId, 101);
      expect(model.subdistrictId, 1001);
      expect(model.postalCode, isNull);
      expect(model.handlingNotes, isNull);
      expect(model.isDefault, isFalse);
    });

    test('AddressUpsertInput.toJson mengirim null eksplisit dan menyertakan is_default bila diset', () {
      const input = AddressUpsertInput(
        label: ' ',
        recipientName: 'Sari',
        recipientPhone: '08123456789',
        provinceId: 10,
        cityId: 101,
        subdistrictId: 1001,
        postalCode: '',
        fullAddress: 'Jl. Mawar No 1',
        handlingNotes: null,
        isDefault: true,
      );

      final json = input.toJson();
      expect(json['label'], isNull);
      expect(json['postal_code'], isNull);
      expect(json['handling_notes'], isNull);
      expect(json['is_default'], isTrue);
    });

    test('StoreHelpModel mem-parsing StoreHelpInfo sesuai OpenAPI', () {
      final data = ProfileAddressHelpFixtures.storeHelpResponse()['data'] as Map<String, dynamic>;
      final model = StoreHelpModel.fromJson(data);
      expect(model.storeName, 'Tunas Mekar Jaya');
      expect(model.whatsappNumber, '6281200000000');
      expect(model.whatsappUrl, 'https://wa.me/6281200000000');
      expect(model.storeAddress, 'Cilacap, Jawa Tengah');
    });

    test('sanitizeCustomerRedirect menerima /help, sub-rute /account/*, & /account/addresses/:id/edit yang valid', () {
      expect(sanitizeCustomerRedirect('/help'), '/help');
      expect(sanitizeCustomerRedirect('/account/edit-profile'), '/account/edit-profile');
      expect(sanitizeCustomerRedirect('/account/addresses'), '/account/addresses');
      expect(sanitizeCustomerRedirect('/account/addresses/new'), '/account/addresses/new');
      expect(sanitizeCustomerRedirect('/account/addresses/42/edit'), '/account/addresses/42/edit');

      // Tolak ID tidak valid, path traversal, dan admin
      expect(sanitizeCustomerRedirect('/account/addresses/0/edit'), '/home');
      expect(sanitizeCustomerRedirect('/account/addresses/abc/edit'), '/home');
      expect(sanitizeCustomerRedirect('/account/addresses/-1/edit'), '/home');
      expect(sanitizeCustomerRedirect('https://evil.test/help'), '/home');
      expect(sanitizeCustomerRedirect('/admin/orders'), '/home');
    });
  });
}
