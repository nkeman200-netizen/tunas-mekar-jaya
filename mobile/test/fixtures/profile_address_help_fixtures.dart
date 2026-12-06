/// Fixture JSON deterministik 100% sinkron dengan `docs/api/openapi.json` (Issue #8).
class ProfileAddressHelpFixtures {
  const ProfileAddressHelpFixtures._();

  static Map<String, dynamic> profileResponse({
    String name = 'Dewi Anggrek',
    String? phone = '6281299990001',
  }) {
    return {
      'status': 'success',
      'message': 'Profil pengguna berhasil diperbarui.',
      'data': {
        'id': 15,
        'name': name,
        'email': 'dewi.anggrek@example.com',
        'phone': phone,
        'role': 'customer',
        'is_active': true,
        'created_at': '2026-12-04T10:00:00+07:00',
      },
      'links': {'self': '/api/v1/profile'},
    };
  }

  static Map<String, dynamic> provincesResponse() {
    return {
      'status': 'success',
      'message': 'Daftar provinsi berhasil dimuat.',
      'data': [
        {'id': 10, 'name': 'JAWA TENGAH'},
        {'id': 11, 'name': 'JAWA TIMUR'},
      ],
      'links': {'self': '/api/v1/regions/provinces'},
    };
  }

  static Map<String, dynamic> citiesResponse({int provinceId = 10}) {
    return {
      'status': 'success',
      'message': 'Daftar kota/kabupaten berhasil dimuat.',
      'data': provinceId == 10
          ? [
              {'id': 101, 'name': 'KAB. CILACAP'},
              {'id': 102, 'name': 'KAB. BANYUMAS'},
            ]
          : [
              {'id': 201, 'name': 'KOTA SURABAYA'},
            ],
      'links': {'self': '/api/v1/regions/cities?province_id=$provinceId'},
    };
  }

  static Map<String, dynamic> subdistrictsResponse({int cityId = 101}) {
    return {
      'status': 'success',
      'message': 'Daftar kecamatan berhasil dimuat.',
      'data': [
        {'id': 1001, 'name': 'CILACAP SELATAN'},
        {'id': 1002, 'name': 'MAOS'},
      ],
      'links': {'self': '/api/v1/regions/subdistricts?city_id=$cityId'},
    };
  }

  static Map<String, dynamic> addressJson({
    int id = 1,
    String? label = 'Rumah',
    String recipientName = 'Dewi Anggrek',
    String recipientPhone = '081299990001',
    int provinceId = 10,
    String provinceName = 'JAWA TENGAH',
    int cityId = 101,
    String cityName = 'KAB. CILACAP',
    int subdistrictId = 1001,
    String subdistrictName = 'CILACAP SELATAN',
    String? postalCode = '53211',
    String fullAddress = 'Jl. Anggrek No. 12, RT 02 RW 04',
    String? handlingNotes = 'Taruh di teras teduh',
    bool isDefault = true,
  }) {
    return {
      'id': id,
      'label': label,
      'recipient_name': recipientName,
      'recipient_phone': recipientPhone,
      'province_id': provinceId,
      'province_name': provinceName,
      'city_id': cityId,
      'city_name': cityName,
      'subdistrict_id': subdistrictId,
      'subdistrict_name': subdistrictName,
      'postal_code': postalCode,
      'full_address': fullAddress,
      'handling_notes': handlingNotes,
      'is_default': isDefault,
      'created_at': '2026-12-06T10:00:00+07:00',
      'updated_at': '2026-12-06T10:00:00+07:00',
    };
  }

  static Map<String, dynamic> addressesListResponse({int count = 2}) {
    final items = List.generate(
      count,
      (i) => addressJson(
        id: i + 1,
        label: i == 0 ? 'Rumah' : 'Kantor ${i + 1}',
        isDefault: i == 0,
        handlingNotes: i == 0 ? 'Taruh di teras teduh' : null,
      ),
    );
    return {
      'status': 'success',
      'message': 'Daftar alamat berhasil dimuat.',
      'data': items,
      'links': {'self': '/api/v1/addresses'},
    };
  }

  static Map<String, dynamic> singleAddressResponse({bool isDefault = true}) {
    return {
      'status': 'success',
      'message': 'Detail alamat berhasil dimuat.',
      'data': addressJson(isDefault: isDefault),
      'links': {'self': '/api/v1/addresses/1'},
    };
  }

  static Map<String, dynamic> storeHelpResponse() {
    return {
      'status': 'success',
      'message': 'Informasi bantuan toko berhasil dimuat.',
      'data': {
        'store_name': 'Tunas Mekar Jaya',
        'whatsapp_number': '6281200000000',
        'whatsapp_url': 'https://wa.me/6281200000000',
        'store_address': 'Cilacap, Jawa Tengah',
      },
      'links': {'self': '/api/v1/store/help'},
    };
  }
}
