// Sumber kebenaran terverifikasi: PRD.md (v1.1.0), ARCHITECTURE.md, docs/api/openapi.json, & Penpot v2 (61 layar)
window.TMJ_GUIDE_DATA = {
  meta: {
    project: "Tunas Mekar Jaya",
    tagline: "Katalog & Pemesanan Tanaman Hias Praktis, Segar, dan Terpercaya",
    version: "v1.0.0",
    totalScreens: 61,
    customerScreens: 45,
    adminScreens: 16,
    stack: "Flutter (BLoC/Cubit, Dio, GoRouter) • CodeIgniter 4 REST API • MySQL • Midtrans Snap Sandbox • RajaOngkir Komerce V2 • FCM"
  },
  tours: [
    {
      id: "tour-uj1",
      code: "UJ-1",
      title: "Belanja Ekspedisi + Voucher + Midtrans",
      summary: "Dari Guest melihat detail biologis → login → checkout ekspedisi RajaOngkir + kemasan protektif + voucher → bayar Snap → ulasan berfoto.",
      steps: [
        { featureId: "guest-mode", screenId: "c-07a", label: "Guest Beranda" },
        { featureId: "product-detail", screenId: "c-B2-02", label: "Detail Biologis" },
        { featureId: "cart", screenId: "c-B3-01a", label: "Keranjang Parsial" },
        { featureId: "checkout", screenId: "c-B3-02a", label: "Checkout Ekspedisi" },
        { featureId: "payment", screenId: "c-B3-04", label: "Midtrans Snap" },
        { featureId: "payment", screenId: "c-B3-05a", label: "Lunas (Webhook)" },
        { featureId: "orders-review", screenId: "c-B4-04", label: "Ulasan Berfoto" }
      ]
    },
    {
      id: "tour-uj2",
      code: "UJ-2",
      title: "Ambil di Toko (In-Store Pick-up Rp0)",
      summary: "Beli tanaman pot besar langsung lewat Beli Sekarang tanpa kurir, bebas ongkir & kemasan protektif (Rp0), tetap bayar digital via Midtrans.",
      steps: [
        { featureId: "product-detail", screenId: "c-B2-02", label: "Beli Sekarang" },
        { featureId: "checkout", screenId: "c-B3-02b", label: "Ambil di Toko Rp0" },
        { featureId: "payment", screenId: "c-B3-03", label: "Stok Dikunci 1 Jam" },
        { featureId: "admin-orders", screenId: "a-A5-05", label: "Admin: Siap Diambil" },
        { featureId: "orders-review", screenId: "c-B4-02", label: "Selesai & Beli Lagi" }
      ]
    },
    {
      id: "tour-uj3",
      code: "UJ-3",
      title: "Efek Domino Batal Bertingkat & Refund",
      summary: "Menunjukkan keterkaitan 3 peran sekaligus: Customer ajukan batal → tombol kirim Staff terkunci → Owner setujui & pulihkan stok → Refund Selesai.",
      steps: [
        { featureId: "orders-review", screenId: "c-B4-01", label: "Customer: Ajukan Batal" },
        { featureId: "admin-orders", screenId: "a-A5-05", label: "Staff: Pengiriman Terkunci" },
        { featureId: "admin-mod-cancel", screenId: "a-A6-02", label: "Owner: Setujui & Refund" },
        { featureId: "orders-review", screenId: "c-B4-03", label: "Customer: Status Refund" }
      ]
    },
    {
      id: "tour-uj45",
      code: "UJ-4 & UJ-5",
      title: "Isolasi Mode Admin: Staff (4) vs Owner (9)",
      summary: "Satu APK tunggal yang otomatis menyesuaikan hak akses dari JWT role: Staff fokus operasional harian, Owner memegang kendali finansial & keamanan.",
      steps: [
        { featureId: "admin-shell", screenId: "a-02a", label: "Login 1 APK Tunggal" },
        { featureId: "admin-shell", screenId: "a-09", label: "Staff (4 Modul)" },
        { featureId: "admin-dashboard-catalog", screenId: "a-A5-04", label: "Form Produk Biologis" },
        { featureId: "admin-shell", screenId: "a-10", label: "Owner (9 Modul)" },
        { featureId: "admin-owner-controls", screenId: "a-A6-06", label: "Laporan Owner" }
      ]
    }
  ],
  features: [
    // ================= A. GERBANG & AKSES PUBLIK =================
    {
      id: "auth-login",
      group: "A. Gerbang & Autentikasi",
      roles: ["Guest", "Customer"],
      title: "Splash & Masuk Akun",
      subtitle: "Bootstrapping sesi JWT otomatis & gerbang login satu pintu untuk semua peran.",
      rules: ["FR-1", "FR-2", "FR-3", "RULE-10"],
      capabilities: [
        "Splash Screen berjalan otomatis (1–2 detik) sambil mengecek keberadaan token di penyimpanan terenkripsi perangkat.",
        "Jika belum ada sesi, pengguna langsung diarahkan ke Beranda sebagai Guest tanpa tombol penghambat.",
        "Satu halaman Login dipakai bersama oleh Customer, Staff, dan Owner; backend menentukan peran tujuan secara otomatis."
      ],
      why: "Menggunakan 1 APK tunggal dan 1 pintu Login menghilangkan kerepotan membangun dua aplikasi terpisah, sambil tetap membiarkan pengunjung baru melihat-lihat tanaman dulu (Guest) sebelum diminta membuat akun.",
      dataFlow: [
        { actor: "Flutter App", action: "Cek access/refresh token di flutter_secure_storage saat Splash; jika login, kirim email & password via Dio." },
        { actor: "CI4 Auth API", action: "POST /api/v1/auth/login memverifikasi hash Argon2id/Bcrypt & menolak akun nonaktif." },
        { actor: "MySQL DB", action: "Simpan hash refresh token ke tabel refresh_tokens (rotasi aman) + ambil kolom users.role." },
        { actor: "GoRouter Guard", action: "Deteksi role dari JWT: customer → /home (Etalase), staff/owner → /admin (Mode Admin)." }
      ],
      endpoints: ["POST /api/v1/auth/login", "POST /api/v1/auth/refresh", "GET /api/v1/auth/me"],
      tables: ["users", "refresh_tokens"],
      crossLinks: [
        { label: "Lihat efek login sebagai Staff/Owner di Mode Admin →", featureId: "admin-shell", screenId: "a-09" },
        { label: "Lihat pengalaman Guest tanpa login →", featureId: "guest-mode", screenId: "c-07a" }
      ],
      screens: [
        { id: "c-01", code: "01", label: "Splash (Loading)", img: "screens/c-01.png", note: "Cek sesi lokal otomatis 1–2 detik; langsung masuk Beranda Guest bila token kosong." },
        { id: "c-02a", code: "02a", label: "Login (Default)", img: "screens/c-02a.png", note: "Form email & sandi standar dengan tautan Lupa Kata Sandi dan Daftar Sekarang." },
        { id: "c-02b", code: "02b", label: "Login (Loading)", img: "screens/c-02b.png", note: "Tombol Masuk terkunci (anti double-submit) selama request POST /auth/login berlangsung." },
        { id: "c-02c", code: "02c", label: "Login (Error 422)", img: "screens/c-02c.png", note: "Menampilkan validasi per-field (border merah) dan highlight focus biru (#19499F) saat input salah." }
      ]
    },
    {
      id: "auth-register",
      group: "A. Gerbang & Autentikasi",
      roles: ["Guest"],
      title: "Registrasi Akun Customer",
      subtitle: "Pendaftaran mandiri pembeli baru dengan validasi format & keunikan email di server.",
      rules: ["FR-2", "RULE-10", "RULE-11"],
      capabilities: [
        "Pengunjung baru mendaftar akun dengan nama lengkap, email unik, nomor WhatsApp, dan kata sandi kuat.",
        "Role selalu dipaksa menjadi customer di sisi server (anti privilege escalation — tidak bisa mendaftar sebagai Staff/Owner).",
        "Pasca registrasi sukses, sesi langsung aktif dan dapat meneruskan rute belanja yang tertunda."
      ],
      why: "Memastikan batas RBAC aman sejak detik pertama pembuatan akun (Zero Client-Trust) serta menjaga kelancaran konversi belanja karena pembeli tidak kehilangan halaman produk yang tadi diklik.",
      dataFlow: [
        { actor: "Flutter Register", action: "Validasi panjang sandi & kesesuaian konfirmasi sebelum kirim payload JSON." },
        { actor: "CI4 AuthController", action: "POST /api/v1/auth/register validasi email unik, hash password, & hardcode role = 'customer'." },
        { actor: "MySQL DB", action: "Insert baris baru ke users dan terbitkan pasangan JWT + refresh_tokens." }
      ],
      endpoints: ["POST /api/v1/auth/register"],
      tables: ["users", "refresh_tokens"],
      crossLinks: [
        { label: "Lihat pembuatan akun Staff oleh Owner →", featureId: "admin-owner-controls", screenId: "a-A6-04" }
      ],
      screens: [
        { id: "c-03a", code: "03a", label: "Register (Default)", img: "screens/c-03a.png", note: "Formulir pendaftaran Customer dengan field nama, email, nomor HP, dan kata sandi." },
        { id: "c-03b", code: "03b", label: "Register (Error 422)", img: "screens/c-03b.png", note: "Respon validasi server 422 ketika email sudah terdaftar atau format sandi tidak memenuhi syarat." }
      ]
    },
    {
      id: "auth-password",
      group: "A. Gerbang & Autentikasi",
      roles: ["Guest", "Customer"],
      title: "Pemulihan OTP & Ubah Kata Sandi",
      subtitle: "Reset sandi berbasis OTP 6 digit dengan cooldown kirim ulang & pencabutan seluruh sesi lama.",
      rules: ["FR-2", "FR-4"],
      capabilities: [
        "Lupa Kata Sandi mengirim kode OTP 6 digit ke email terdaftar dengan pembatasan rate limit dan timer cooldown.",
        "Ubah Kata Sandi (saat sudah login) mewajibkan kata sandi lama sebelum menyimpan sandi baru.",
        "Saat sandi berhasil diubah/direset, seluruh refresh token & token FCM lama dicabut otomatis demi keamanan akun."
      ],
      why: "Melindungi akun pelanggan dari pembajakan sesi lama setelah pergantian kata sandi (session revocation cascade) dan mencegah spam email OTP lewat rate limiting.",
      dataFlow: [
        { actor: "Flutter App", action: "Kirim email (Lupa Sandi) → terima OTP → submit OTP + sandi baru." },
        { actor: "CI4 PasswordResetService", action: "Verifikasi hash OTP & masa berlaku, update users.password_hash dalam transaksi DB." },
        { actor: "Revocation Cascade", action: "Cabut seluruh refresh_tokens & nonaktifkan fcm_tokens milik user tersebut." }
      ],
      endpoints: ["POST /api/v1/auth/forgot-password", "POST /api/v1/auth/reset-password", "POST /api/v1/auth/change-password"],
      tables: ["users", "password_resets", "refresh_tokens", "fcm_tokens"],
      crossLinks: [
        { label: "Kembali ke Menu Akun Customer →", featureId: "account-help-notif", screenId: "c-08d" }
      ],
      screens: [
        { id: "c-04", code: "04", label: "Lupa Sandi", img: "screens/c-04.png", note: "Input email terdaftar untuk meminta kode OTP 6 digit pemulihan akun." },
        { id: "c-05a", code: "05a", label: "Reset (Pasca OTP)", img: "screens/c-05a.png", note: "Banner sukses pengiriman OTP + timer hitung mundur sebelum tombol Kirim Ulang aktif." },
        { id: "c-05b", code: "05b", label: "Reset (Error & Resend)", img: "screens/c-05b.png", note: "State OTP salah/kedaluwarsa beserta tombol Kirim Ulang OTP yang sudah siap ditekan." },
        { id: "c-06a", code: "06a", label: "Ubah Sandi (Default)", img: "screens/c-06a.png", note: "Form ubah sandi untuk pengguna aktif (verifikasi kata sandi saat ini + sandi baru)." },
        { id: "c-06b", code: "06b", label: "Ubah Sandi (Error 422)", img: "screens/c-06b.png", note: "Validasi error jika sandi lama keliru atau konfirmasi sandi baru tidak cocok." }
      ]
    },
    {
      id: "guest-mode",
      group: "A. Gerbang & Autentikasi",
      roles: ["Guest"],
      title: "Mode Pengunjung (Guest & Offline)",
      subtitle: "Eksplorasi katalog bebas tanpa login, penanganan banner offline, & gerbang autentikasi halus.",
      rules: ["FR-1", "FR-8", "RULE-10"],
      capabilities: [
        "Guest bebas melihat Beranda, mencari & menyaring tanaman, membuka spesifikasi biologis, serta membaca ulasan.",
        "Saat koneksi internet terputus, Banner Offline muncul non-intrusif tanpa membuat layar putih/crash.",
        "Tab Favorit, Pesanan, dan Akun menampilkan Guest Prompt informatif yang mengarahkan ke Login/Register."
      ],
      why: "Dalam e-commerce mobile, memaksa login di layar pertama menurunkan minat calon pembeli secara drastis. Membiarkan Guest menjelajah dulu sekaligus tetap mengunci rute transaksional di GoRouter menjaga UX ramah dan keamanan tetap ketat.",
      dataFlow: [
        { actor: "CustomerShellPage", action: "Render 4 tab bawah (Beranda, Favorit, Pesanan, Akun) secara adaptif berdasarkan AuthSessionState." },
        { actor: "Public Storefront API", action: "GET /api/v1/products & /categories berjalan tanpa header Authorization." },
        { actor: "GoRouter Redirect", action: "Akses /cart, /checkout, /orders/:id tanpa token diarahkan ke /login?redirect=..." }
      ],
      endpoints: ["GET /api/v1/categories", "GET /api/v1/products", "GET /api/v1/products/{slug}"],
      tables: ["categories", "products", "product_images"],
      crossLinks: [
        { label: "Bandingkan dengan Beranda setelah Login (Customer) →", featureId: "home-favorites", screenId: "c-08a" },
        { label: "Lihat halaman Login tujuan Guest Prompt →", featureId: "auth-login", screenId: "c-02a" }
      ],
      screens: [
        { id: "c-07a", code: "07a", label: "Beranda (Guest)", img: "screens/c-07a.png", note: "Etalase publik lengkap dengan pencarian, kategori, produk populer, & rekomendasi pelengkap." },
        { id: "c-07b", code: "07b", label: "Banner Offline", img: "screens/c-07b.png", note: "Graceful degradation saat jaringan terputus lengkap dengan tombol Coba Lagi." },
        { id: "c-07c", code: "07c", label: "Favorit (Guest Prompt)", img: "screens/c-07c.png", note: "Ajakan masuk/daftar untuk menyimpan daftar tanaman favorit secara sinkron." },
        { id: "c-07d", code: "07d", label: "Pesanan (Guest Prompt)", img: "screens/c-07d.png", note: "Ajakan autentikasi sebelum melacak riwayat & status pesanan." },
        { id: "c-07e", code: "07e", label: "Akun (Guest Prompt)", img: "screens/c-07e.png", note: "Gerbang masuk/daftar dari tab Akun dengan akses tetap terbuka ke Pusat Bantuan." }
      ]
    },

    // ================= B. ETALASE & EKSPLORASI =================
    {
      id: "home-favorites",
      group: "B. Etalase & Eksplorasi",
      roles: ["Customer"],
      title: "Beranda & Favorit (Wishlist)",
      subtitle: "Etalase utama Customer dengan rekomendasi produk pelengkap & sinkronisasi Wishlist server.",
      rules: ["FR-8", "FR-11", "RULE-1", "RULE-15"],
      capabilities: [
        "Beranda menampilkan pencarian global, ikon Keranjang (badge jumlah unit) & Notifikasi (badge belum dibaca), kategori horizontal, produk populer, dan Rekomendasi Produk Pelengkap (media tanam/pot/pupuk).",
        "Daftar Favorit tersimpan permanen di database sehingga dapat ditinjau lintas perangkat.",
        "Menyediakan Empty State terarah ketika Customer belum memiliki produk favorit."
      ],
      why: "Rekomendasi produk pelengkap (cross-selling organik seperti media tanam & pot saat melihat tanaman hias) meningkatkan nilai keranjang sekaligus membantu pemula merawat tanamannya dengan media yang tepat.",
      dataFlow: [
        { actor: "StorefrontHomeCubit", action: "Memuat kategori, produk populer, & rekomendasi pelengkap paralel bersama badge CartCubit & UnreadNotificationsCubit." },
        { actor: "Favorites API", action: "GET / POST / DELETE /api/v1/favorites dengan deduplikasi per (user_id, product_id)." },
        { actor: "MySQL DB", action: "Query hanya produk aktif (deleted_at IS NULL) sesuai aturan Soft Delete (RULE-12)." }
      ],
      endpoints: ["GET /api/v1/products", "GET /api/v1/favorites", "POST /api/v1/favorites/{productId}", "DELETE /api/v1/favorites/{productId}"],
      tables: ["products", "categories", "favorites"],
      crossLinks: [
        { label: "Lanjut ke Eksplorasi & Filter Katalog →", featureId: "explore-filter", screenId: "c-B2-01a" },
        { label: "Buka Keranjang Belanja dari App Bar →", featureId: "cart", screenId: "c-B3-01a" }
      ],
      screens: [
        { id: "c-08a", code: "08a", label: "Beranda (Customer)", img: "screens/c-08a.png", note: "Etalase aktif dengan badge keranjang, kategori florikultura, & rekomendasi pelengkap." },
        { id: "c-08b", code: "08b", label: "Favorit (Terisi)", img: "screens/c-08b.png", note: "Grid produk favorit tersimpan dengan tombol cepat hapus favorit atau lihat detail." },
        { id: "c-B2-04", code: "B2-04", label: "Favorit (Kosong)", img: "screens/c-B2-04.png", note: "State kosong ramah dengan tombol aksi langsung menuju halaman Eksplorasi Katalog." }
      ]
    },
    {
      id: "explore-filter",
      group: "B. Etalase & Eksplorasi",
      roles: ["Guest", "Customer"],
      title: "Eksplorasi, Sortir & Filter Lanjutan",
      subtitle: "Pencarian terpadu dengan pengurutan harga/terlaris & filter khusus media tanam.",
      rules: ["FR-9", "RULE-15"],
      capabilities: [
        "Satu halaman Eksplorasi menyatukan kolom pencarian, kata kunci populer, bar Urutkan (Terbaru, Terlaris, Harga Terendah/Tertinggi), dan hasil grid produk.",
        "Bottom Sheet Filter Lanjutan menyaring berdasarkan Kategori, Jenis Media Tanam, dan Rentang Harga.",
        "Mendukung pagination load-more untuk menjaga performa memori saat katalog berkembang."
      ],
      why: "Menyatukan Search, Sort, dan Filter dalam 1 layar menghilangkan perpindahan layar berlebih (friction) dan mempermudah pembeli menyaring tanaman sesuai kecocokan media tanam & anggaran.",
      dataFlow: [
        { actor: "ExploreCubit", action: "Menyimpan state filter aktif (q, category, growing_medium, min_price, max_price, sort, page)." },
        { actor: "CI4 ProductController", action: "GET /api/v1/products menerapkan filter SQL terindeks + pagination metadata." },
        { actor: "MySQL DB", action: "Query tabel products (deleted_at IS NULL) + join rating_avg cache tanpa N+1 query." }
      ],
      endpoints: ["GET /api/v1/products?q=&category=&sort=&min_price=&max_price=&page="],
      tables: ["products", "categories", "product_images"],
      crossLinks: [
        { label: "Klik produk untuk melihat Detail Biologis →", featureId: "product-detail", screenId: "c-B2-02" }
      ],
      screens: [
        { id: "c-B2-01a", code: "B2-01a", label: "Eksplorasi Katalog", img: "screens/c-B2-01a.png", note: "Kolom pencarian global, chip urutkan, dan grid hasil produk lengkap rating & harga tabular." },
        { id: "c-B2-01b", code: "B2-01b", label: "Filter (Bottom Sheet)", img: "screens/c-B2-01b.png", note: "Panel bawah untuk filter kategori, media tanam, & rentang harga dengan tombol Reset & Terapkan." }
      ]
    },
    {
      id: "product-detail",
      group: "B. Etalase & Eksplorasi",
      roles: ["Guest", "Customer"],
      title: "Detail Produk Biologis & Ulasan Publik",
      subtitle: "Transparansi kondisi fisik tanaman hidup, panduan perawatan, rating agregat, & ulasan berfoto.",
      rules: ["FR-10", "FR-27", "RULE-4", "RULE-13"],
      capabilities: [
        "Menampilkan galeri foto, harga, stok nyata, penanda Butuh Kemasan Protektif, serta Spesifikasi Biologis (ukuran pot, kondisi daun, media tanam, berat gram, tips perawatan).",
        "Menyediakan 2 jalur konversi: + Keranjang (tahan di keranjang) atau Beli Sekarang (langsung ke Checkout tanpa mengganggu isi keranjang).",
        "Halaman Ulasan Produk mendukung filter Semua / Berfoto / Bintang 1–5 dengan nama pembeli disamarkan (anti kebocoran PII)."
      ],
      why: "Tanaman hias adalah komoditas biologis hidup (perishable living goods). Transparansi ukuran pot, kondisi daun, foto testimoni asli, dan informasi kemasan protektif memangkas keraguan pembeli sebelum membayar.",
      dataFlow: [
        { actor: "ProductDetailCubit", action: "Memuat detail produk + produk pelengkap terkait + ringkasan ulasan." },
        { actor: "CI4 Product & Review API", action: "Mengembalikan rating_avg & review_count dari kolom cache (hanya ulasan dengan is_hidden = 0)." },
        { actor: "Privacy Guard", action: "DTO publik menyamarkan nama pembeli pada ulasan; tidak pernah mengekspos email/nomor HP." }
      ],
      endpoints: ["GET /api/v1/products/{slug}", "GET /api/v1/products/{id}/reviews?rating=&with_photos="],
      tables: ["products", "product_images", "reviews", "review_images"],
      crossLinks: [
        { label: "Lihat bagaimana Admin menginput spesifikasi biologis ini →", featureId: "admin-dashboard-catalog", screenId: "a-A5-04" },
        { label: "Lihat moderasi sembunyikan ulasan oleh Owner →", featureId: "admin-mod-cancel", screenId: "a-A6-01" }
      ],
      screens: [
        { id: "c-B2-02", code: "B2-02", label: "Detail Produk", img: "screens/c-B2-02.png", note: "Spesifikasi biologis lengkap, tips perawatan, produk pelengkap, & tombol + Keranjang / Beli Sekarang." },
        { id: "c-B2-03", code: "B2-03", label: "Ulasan Produk", img: "screens/c-B2-03.png", note: "Ringkasan rating rata-rata, chip filter Foto & Bintang, serta galeri foto testimoni pembeli." }
      ]
    },
    {
      id: "account-help-notif",
      group: "B. Etalase & Eksplorasi",
      roles: ["Customer", "Guest"],
      title: "Akun, Profil, Bantuan & Notifikasi FCM",
      subtitle: "Pusat pengaturan akun Customer, bantuan keluhan via FAQ/WhatsApp, & kotak masuk notifikasi.",
      rules: ["FR-4", "FR-5", "FR-7", "FR-26", "RULE-9"],
      capabilities: [
        "Tab Akun merangkum Edit Profil, Buku Alamat, Ubah Kata Sandi, Pusat Bantuan, dan Logout aman.",
        "Pusat Bantuan memuat daftar FAQ serta tombol aksi langsung ke WhatsApp resmi Tunas Mekar Jaya untuk keluhan pasca-terima.",
        "Kotak Masuk Notifikasi menyimpan riwayat push notification FCM (pembayaran, resi, batal/refund) dengan filter Belum Dibaca & Tandai Semua Dibaca."
      ],
      why: "Keluhan tanaman hidup pasca-terima paling cepat diselesaikan lewat konsultasi langsung (WhatsApp + foto kondisi daun), bukan tiket sengketa rumit (RULE-9). Sementara Inbox Notifikasi memastikan informasi resi/refund tidak hilang meski push notification di-swipe.",
      dataFlow: [
        { actor: "Profile & Help", action: "PUT /api/v1/profile memperbarui nama/telepon; Bantuan membaca nomor WA dari pengaturan toko." },
        { actor: "NotificationService CI4", action: "Dispatch FCM post-commit (non-blocking) + deduplikasi INSERT IGNORE (user_id, event_key) di tabel notifications." },
        { actor: "DeviceTokenSync", action: "Maksimal 10 FCM token aktif per user; otomatis dinonaktifkan saat Logout." }
      ],
      endpoints: ["GET/PUT /api/v1/profile", "GET /api/v1/store-info", "GET /api/v1/notifications", "POST /api/v1/notifications/read-all", "POST /api/v1/device-tokens"],
      tables: ["users", "store_settings", "notifications", "fcm_tokens"],
      crossLinks: [
        { label: "Lihat pengaturan nomor WhatsApp Toko di sisi Owner →", featureId: "admin-owner-controls", screenId: "a-A6-05" }
      ],
      screens: [
        { id: "c-08d", code: "08d", label: "Tab Akun", img: "screens/c-08d.png", note: "Kartu profil ringkas & daftar menu manajemen akun Customer." },
        { id: "c-B1-01", code: "B1-01", label: "Edit Profil", img: "screens/c-B1-01.png", note: "Ubah nama lengkap dan nomor WhatsApp aktif (email read-only sebagai identitas akun)." },
        { id: "c-B1-04", code: "B1-04", label: "Pusat Bantuan", img: "screens/c-B1-04.png", note: "Daftar FAQ pengiriman/perawatan tanaman + tombol deep-link langsung ke WhatsApp Toko." },
        { id: "c-B1-05a", code: "B1-05a", label: "Notifikasi (Terisi)", img: "screens/c-B1-05a.png", note: "Daftar notifikasi status pesanan/resi/refund dengan penanda belum dibaca & deep-link ke detail." },
        { id: "c-B1-05b", code: "B1-05b", label: "Notifikasi (Kosong)", img: "screens/c-B1-05b.png", note: "Empty state bersih pada tab Belum Dibaca saat seluruh notifikasi sudah ditinjau." }
      ]
    },
    {
      id: "addresses-region",
      group: "B. Etalase & Eksplorasi",
      roles: ["Customer"],
      title: "Buku Alamat & Pemilih Wilayah Kecamatan",
      subtitle: "CRUD alamat pengiriman dengan hierarki Provinsi → Kota → Kecamatan & handling notes.",
      rules: ["FR-6", "RULE-4"],
      capabilities: [
        "Customer dapat menambah, mengedit, menghapus, dan menandai alamat utama pada Buku Alamat.",
        "Pemilih Wilayah Bottom Sheet memandu pemilihan berjenjang hingga tingkat Kecamatan sesuai ID RajaOngkir Komerce V2.",
        "Menyertakan kolom Handling Notes default (mis. letak teduh/instruksi untuk kurir tanaman hidup)."
      ],
      why: "RajaOngkir Komerce API V2 Free Tier memiliki kuota terbatas (~100 hit/hari). Dengan men-cache daftar wilayah di MySQL CI4 dan menyimpan subdistrict_id resmi pada alamat, cek ongkir saat checkout menjadi presisi, cepat, dan hemat kuota API.",
      dataFlow: [
        { actor: "RegionPickerSheet", action: "Memanggil GET /api/v1/regions/provinces → /cities → /subdistricts secara berjenjang." },
        { actor: "CI4 RegionCacheService", action: "Cek tabel region_cache di MySQL terlebih dahulu; hanya memanggil API RajaOngkir jika cache belum ada/kedaluwarsa." },
        { actor: "Addresses API", action: "Simpan alamat lengkap + destination_subdistrict_id + handling_notes ke user_addresses." }
      ],
      endpoints: ["GET/POST/PUT/DELETE /api/v1/addresses", "GET /api/v1/regions/provinces", "GET /api/v1/regions/cities", "GET /api/v1/regions/subdistricts"],
      tables: ["user_addresses", "region_cache"],
      crossLinks: [
        { label: "Lihat bagaimana alamat ini dipakai menghitung ongkir di Checkout →", featureId: "checkout", screenId: "c-B3-02a" }
      ],
      screens: [
        { id: "c-B1-02a", code: "B1-02a", label: "Buku Alamat (Terisi)", img: "screens/c-B1-02a.png", note: "Daftar alamat tersimpan lengkap dengan badge Alamat Utama, kecamatan, & tombol Ubah/Hapus." },
        { id: "c-B1-02b", code: "B1-02b", label: "Buku Alamat (Kosong)", img: "screens/c-B1-02b.png", note: "State kosong dengan tombol langsung Tambah Alamat Pertama." },
        { id: "c-B1-03a", code: "B1-03a", label: "Form Tambah Alamat", img: "screens/c-B1-03a.png", note: "Form penerima, kontak, pemilih wilayah kecamatan, detail jalan, & catatan penanganan." },
        { id: "c-B1-03b", code: "B1-03b", label: "Pemilih Wilayah", img: "screens/c-B1-03b.png", note: "Bottom Sheet pencarian wilayah berjenjang (Provinsi → Kota → Kecamatan) berbasis cache MySQL." }
      ]
    },

    // ================= C. TRANSAKSI, PEMBAYARAN & PURNABELI =================
    {
      id: "cart",
      group: "C. Transaksi & Purnabeli",
      roles: ["Customer"],
      title: "Keranjang Belanja (Checkbox Parsial)",
      subtitle: "Pemilihan sebagian item untuk di-checkout, penanda kemasan protektif, & stok belum dikunci.",
      rules: ["FR-12", "RULE-5"],
      capabilities: [
        "Customer dapat mencentang sebagian atau seluruh item (Checkbox Parsial) agar hanya produk terpilih yang masuk ke Checkout.",
        "Menampilkan penanda Butuh Kemasan Protektif pada tanaman hidup serta stepper kuantitas (+/-) & tombol Hapus.",
        "Jika stok produk turun di bawah kuantitas keranjang, tombol + & pilih dikunci tetapi tombol - dan Hapus tetap aktif."
      ],
      why: "Stok sengaja TIDAK dikurangi saat produk masuk keranjang (RULE-5) agar tidak ada aksi 'borong keranjang' yang membuat stok habis palsu. Checkbox parsial menghadirkan UX setara marketplace besar.",
      dataFlow: [
        { actor: "CartCubit", action: "Mengelola selectedIds secara reaktif & menghitung Total Terpilih secara presisi." },
        { actor: "CI4 CartController", action: "GET/POST/PUT/DELETE /api/v1/cart/items mengecek stok terkini produk setiap kali keranjang dimuat." },
        { actor: "MySQL DB", action: "Menyimpan relasi cart_items (tanpa mutasi products.stock)." }
      ],
      endpoints: ["GET /api/v1/cart", "POST /api/v1/cart/items", "PUT /api/v1/cart/items/{id}", "DELETE /api/v1/cart/items/{id}"],
      tables: ["cart_items", "products"],
      crossLinks: [
        { label: "Lanjut ke Checkout 1 Layar dari item terpilih →", featureId: "checkout", screenId: "c-B3-02a" }
      ],
      screens: [
        { id: "c-B3-01a", code: "B3-01a", label: "Keranjang (Parsial)", img: "screens/c-B3-01a.png", note: "2 dari 3 item tercentang, penanda Kemasan Protektif, & sticky bar Total Terpilih + Checkout (2)." },
        { id: "c-B3-01b", code: "B3-01b", label: "Keranjang (Kosong)", img: "screens/c-B3-01b.png", note: "Empty state keranjang dengan tombol langsung Lihat Katalog Tanaman." }
      ]
    },
    {
      id: "checkout",
      group: "C. Transaksi & Purnabeli",
      roles: ["Customer"],
      title: "Checkout 1 Layar, Ongkir & Voucher",
      subtitle: "Pemisahan tegas Pengiriman Ekspedisi vs Ambil di Toko (Rp0), kemasan protektif, & 1 voucher.",
      rules: ["FR-13", "FR-14", "FR-15", "FR-28", "RULE-3", "RULE-4", "RULE-5", "RULE-14"],
      capabilities: [
        "Toggle tegas Pengiriman Ekspedisi (RajaOngkir + Biaya Kemasan Protektif per item tanaman hidup) vs Ambil di Toko (tanpa kurir, ongkir Rp0, kemasan Rp0).",
        "Tidak ada opsi COD (RULE-3) demi mencegah tanaman mati akibat paket ditolak & diretur kurir.",
        "Mendukung penerapan maksimal 1 kode voucher diskon (non-stackable) dengan revalidasi otomatis bila metode pengiriman/ongkir berubah."
      ],
      why: "Seluruh angka akhir (subtotal, ongkir, kemasan protektif, diskon voucher) dihitung ulang 100% di Backend CI4 (Zero Client-Trust) di dalam Database Transaction + Row Locking (SELECT ... FOR UPDATE) saat Buat Pesanan agar mustahil terjadi overselling atau manipulasi harga.",
      dataFlow: [
        { actor: "CheckoutCubit", action: "Jika Ekspedisi: panggil POST /shipping/rates (sequence guard anti-stale); jika Voucher diisi: panggil POST /checkout/validate-voucher." },
        { actor: "CI4 CheckoutService", action: "POST /api/v1/checkout buka transaksi DB → lock baris products FOR UPDATE → validasi stok & voucher → kurangi stok → insert orders & order_items." },
        { actor: "RajaOngkir & Midtrans", action: "Gunakan origin toko Owner untuk cek ongkir, lalu siapkan order untuk diterbitkan Snap Token (expiry 1 jam)." }
      ],
      endpoints: ["POST /api/v1/shipping/rates", "POST /api/v1/checkout/validate-voucher", "POST /api/v1/checkout"],
      tables: ["orders", "order_items", "products", "vouchers", "voucher_usages", "store_settings"],
      crossLinks: [
        { label: "Lanjut ke Pembayaran Midtrans Snap (Stok Dikunci) →", featureId: "payment", screenId: "c-B3-03" },
        { label: "Lihat pengaturan tarif kemasan & origin di sisi Owner →", featureId: "admin-owner-controls", screenId: "a-A6-05" },
        { label: "Lihat pengelolaan kode voucher oleh Owner →", featureId: "admin-owner-controls", screenId: "a-A6-03" }
      ],
      screens: [
        { id: "c-B3-02a", code: "B3-02a", label: "Ekspedisi + Voucher", img: "screens/c-B3-02a.png", note: "Mode Ekspedisi: alamat kecamatan, kurir JNE REG, voucher HIJAU20 (-Rp25.000), & biaya kemasan protektif." },
        { id: "c-B3-02b", code: "B3-02b", label: "Ambil di Toko (Rp0)", img: "screens/c-B3-02b.png", note: "Mode Ambil di Toko: tanpa kurir, info jam operasional kios, ongkir Rp0 & biaya kemasan Rp0." }
      ]
    },
    {
      id: "payment",
      group: "C. Transaksi & Purnabeli",
      roles: ["Customer", "System"],
      title: "Pembayaran Midtrans Snap & Webhook",
      subtitle: "1 pintu Midtrans Snap Sandbox, timer 1 jam seragam, verifikasi SHA-512, & recovery Ubah Metode.",
      rules: ["FR-16", "FR-17", "FR-18", "RULE-2", "RULE-5", "RULE-6"],
      capabilities: [
        "Begitu pesanan dibuat, stok dikunci 1 jam dengan countdown tabular (MM:SS) yang sinkron ke parameter expiry Midtrans Snap.",
        "WebView Snap hanya mengizinkan domain HTTPS *.midtrans.com (whitelist 2 lapis + deep-link aman e-wallet).",
        "Jika pembayaran ditolak/gagal saat waktu masih tersisa, Customer cukup klik Ubah Metode Pembayaran (generate attempt baru -R2) tanpa checkout ulang."
      ],
      why: "Menggunakan Midtrans Snap langsung tanpa layar pilih metode ganda menghemat langkah belanja. Verifikasi Webhook ber-signature SHA-512 + idempotency guard menjamin status lunas hanya sah dari server Midtrans, sedangkan Auto-Cancel 1 jam memastikan stok tanaman tidak tersandera pesanan gantung.",
      dataFlow: [
        { actor: "Flutter PaymentSnap", action: "POST /orders/{id}/payment-token → terima snap_redirect_url → buka WebView Midtrans Snap Sandbox." },
        { actor: "Midtrans Webhook", action: "POST /api/v1/webhooks/midtrans → verifikasi SHA-512(order_id+status_code+gross_amount+server_key) + idempotensi." },
        { actor: "System Auto-Sync", action: "Settlement → status 'processing' + kirim FCM; Expire/Cancel → status 'cancelled' + pulihkan stok otomatis." }
      ],
      endpoints: ["POST /api/v1/orders/{id}/payment-token", "POST /api/v1/orders/{id}/payment-status/sync", "POST /api/v1/webhooks/midtrans"],
      tables: ["orders", "products", "payment_webhook_logs", "notifications"],
      crossLinks: [
        { label: "Lihat pesanan lunas masuk ke antrean Admin/Staff →", featureId: "admin-orders", screenId: "a-A5-05" },
        { label: "Lihat pesanan pada tab Pesanan Saya Customer →", featureId: "orders-review", screenId: "c-08c" }
      ],
      screens: [
        { id: "c-B3-03", code: "B3-03", label: "Menunggu Bayar", img: "screens/c-B3-03.png", note: "Stok terkunci, kode pesanan resmi, timer 1 jam, & tombol Bayar via Midtrans Snap." },
        { id: "c-B3-04", code: "B3-04", label: "Midtrans Snap", img: "screens/c-B3-04.png", note: "WebView HTTPS app.sandbox.midtrans.com (VA, QRIS/e-Wallet, Kartu) tanpa layar ganda." },
        { id: "c-B3-05a", code: "B3-05a", label: "Pembayaran Lunas", img: "screens/c-B3-05a.png", note: "Konfirmasi lunas terverifikasi Webhook & pesanan otomatis diteruskan ke toko." },
        { id: "c-B3-05b", code: "B3-05b", label: "Gagal & Ubah Metode", img: "screens/c-B3-05b.png", note: "Sisa waktu masih berjalan + tombol Ubah Metode Pembayaran tanpa mengulang checkout." }
      ]
    },
    {
      id: "orders-review",
      group: "C. Transaksi & Purnabeli",
      roles: ["Customer"],
      title: "Pesanan Saya, Batal/Refund & Ulasan Berfoto",
      subtitle: "Pelacakan bertab status, pembatalan bertingkat, status refund transparan, Beli Lagi, & ulasan.",
      rules: ["FR-19", "FR-20", "FR-21", "FR-27", "RULE-7", "RULE-8", "RULE-13"],
      capabilities: [
        "1 layar Pesanan Saya bertab status (Semua, Belum Bayar, Diproses, Dikirim/Siap Diambil, Selesai, Dibatalkan) lengkap dengan pencarian.",
        "Pembatalan Bertingkat: batal instan saat Belum Bayar; pengajuan batal ber-alasan (5–255 karakter) saat Diproses yang harus disetujui Owner.",
        "Pelacakan status Refund eksplisit (Menunggu Refund → Refund Selesai), tombol Beli Lagi ke keranjang, serta Tulis Ulasan (bintang + maks. 3 foto ≤ 2 MB) khusus pesanan Selesai."
      ],
      why: "Memberikan kepastian purnabeli yang tinggi: pembeli tahu kapan paket dikirim (beserta resi), tahu uangnya aman terlacak bila batal, dan hanya pembeli terverifikasi (pesanan Selesai) yang bisa memberi ulasan berfoto.",
      dataFlow: [
        { actor: "CustomerOrdersCubit", action: "GET /api/v1/orders?tab=&q= memuat daftar bertab; tombol Beli Lagi memanggil POST /orders/{id}/buy-again dan menyinkronkan CartCubit." },
        { actor: "OrderCancellationService", action: "POST /orders/{id}/cancel: jika unpaid → langsung cancelled + pulihkan stok; jika processing → ubah ke cancel_requested + kirim FCM ke Owner." },
        { actor: "ReviewService", action: "POST /orders/{oid}/items/{iid}/review (multipart ≤3 foto @2MB) → simpan atomik + hitung ulang cache products.rating_avg." }
      ],
      endpoints: ["GET /api/v1/orders", "GET /api/v1/orders/{id}", "POST /api/v1/orders/{id}/cancel", "POST /api/v1/orders/{id}/confirm-received", "POST /api/v1/orders/{id}/buy-again", "POST /api/v1/orders/{oid}/items/{iid}/review"],
      tables: ["orders", "order_items", "reviews", "review_images", "products", "cart_items"],
      crossLinks: [
        { label: "Efek Ajuan Batal di sisi Owner (Persetujuan & Refund) →", featureId: "admin-mod-cancel", screenId: "a-A6-02" },
        { label: "Efek Ulasan masuk ke Moderasi Admin/Owner →", featureId: "admin-mod-cancel", screenId: "a-A6-01" }
      ],
      screens: [
        { id: "c-08c", code: "08c", label: "Pesanan Saya (Tab)", img: "screens/c-08c.png", note: "1 layar bertab status dengan aksi kontekstual (Ajukan Batal, Tulis Ulasan, Beli Lagi, Status Refund)." },
        { id: "c-B4-01", code: "B4-01", label: "Detail: Ajukan Batal", img: "screens/c-B4-01.png", note: "Pesanan lunas yang sedang diproses: rincian lengkap + form pengajuan pembatalan ber-alasan ke Owner." },
        { id: "c-B4-02", code: "B4-02", label: "Detail: Selesai", img: "screens/c-B4-02.png", note: "Pesanan selesai dengan CTA Tulis Ulasan Produk Ini dan tombol Beli Lagi ke Keranjang." },
        { id: "c-B4-03", code: "B4-03", label: "Detail: Status Refund", img: "screens/c-B4-03.png", note: "Pesanan dibatalkan dengan kartu pelacakan Menunggu Refund → Refund Selesai & tautan Bantuan." },
        { id: "c-B4-04", code: "B4-04", label: "Tulis Ulasan Berfoto", img: "screens/c-B4-04.png", note: "Penilaian 1–5 bintang, komentar opsional, & unggah maksimal 3 foto testimoni (≤ 2 MB, dikompres otomatis)." }
      ]
    },

    // ================= D. MODE ADMIN ADAPTIF (STAFF & OWNER) =================
    {
      id: "admin-shell",
      group: "D. Mode Admin (Staff & Owner)",
      roles: ["Staff", "Owner"],
      title: "Gerbang Mode Admin & Isolasi RBAC",
      subtitle: "1 APK tunggal yang otomatis merender 4 modul untuk Staff dan 9 modul untuk Owner.",
      rules: ["FR-3", "FR-4", "RULE-11"],
      capabilities: [
        "Splash dan Login identik 1:1 dengan aplikasi utama (bukan 2 APK berbeda).",
        "Akun ber-role Staff hanya melihat 4 modul Operasional Harian (Dashboard, Katalog & Stok, Pesanan Masuk, Ulasan Pembeli).",
        "Akun ber-role Owner melihat seluruh 4 modul Staff ditambah 5 modul sensitif Manajemen Pemilik (Batal/Refund, Voucher, Karyawan, Pengaturan Toko, Laporan)."
      ],
      why: "Isolasi RBAC tidak hanya menyembunyikan tombol di UI Flutter, melainkan juga ditegakkan keras oleh RoleFilter CI4 (Staff yang mencoba menembak endpoint /api/v1/admin/owner/* akan ditolak 403 Forbidden).",
      dataFlow: [
        { actor: "GoRouter + AdminShellPage", action: "Membaca AuthUserRole dari JWT dan memblokir rute /admin/owner/* untuk Staff." },
        { actor: "CI4 RoleFilter", action: "Middleware server memverifikasi klaim role pada setiap request /api/v1/admin/* & /api/v1/admin/owner/*." },
        { actor: "UnreadNotificationsCubit", action: "Menampilkan badge notifikasi real-time di AppBar Admin (mis. ajuan batal baru untuk Owner)." }
      ],
      endpoints: ["POST /api/v1/auth/login", "POST /api/v1/auth/logout", "GET /api/v1/notifications/unread-count"],
      tables: ["users", "refresh_tokens", "notifications"],
      crossLinks: [
        { label: "Buka Dashboard KPI & Katalog Operasional →", featureId: "admin-dashboard-catalog", screenId: "a-A5-01" },
        { label: "Langsung lihat 5 modul eksklusif Owner →", featureId: "admin-owner-controls", screenId: "a-A6-03" }
      ],
      screens: [
        { id: "a-01", code: "01", label: "Splash (APK Tunggal)", img: "screens/a-01.png", note: "Pintu masuk aplikasi tunggal yang sama sebelum deteksi role sesi." },
        { id: "a-02a", code: "02a", label: "Login (APK Tunggal)", img: "screens/a-02a.png", note: "Halaman login bersama; server mengarahkan otomatis ke Staff atau Owner sesuai akun." },
        { id: "a-09", code: "09", label: "Mode Admin: Staff (4)", img: "screens/a-09.png", note: "Tampilan Staff Operasional: hanya 4 modul harian + Keamanan Akun (menu Owner terisolasi total)." },
        { id: "a-10", code: "10", label: "Mode Admin: Owner (9)", img: "screens/a-10.png", note: "Tampilan Pemilik Toko: 4 modul Operasional + 5 modul eksklusif Manajemen Pemilik." }
      ]
    },
    {
      id: "admin-dashboard-catalog",
      group: "D. Mode Admin (Staff & Owner)",
      roles: ["Staff", "Owner"],
      title: "Dashboard KPI, Katalog, Kategori & Form Produk",
      subtitle: "Pantauan antrean harian, peringatan stok menipis, spesifikasi biologis, & Soft Delete arsip.",
      rules: ["FR-22", "RULE-4", "RULE-12"],
      capabilities: [
        "Dashboard menyajikan 4 KPI cepat (Perlu Diproses, Ajuan Batal, Stok Menipis <= 5, Pesanan Selesai) beserta daftar peringatan stok kritis.",
        "Katalog Admin menyediakan pencarian, filter (Semua, Stok Menipis, Protektif, Diarsipkan), ubah stok cepat, CRUD Kategori, dan Arsipkan (Soft Delete).",
        "Form Produk memuat harga, stok, berat gram, toggle Butuh Kemasan Protektif, serta spesifikasi biologis tanaman (ukuran pot, kondisi daun, media tanam, tips perawatan)."
      ],
      why: "Penghapusan produk wajib memakai Soft Delete (mengisi deleted_at) agar riwayat pesanan lama dan ulasan pembeli tidak pernah rusak/hilang relasinya (RULE-12). Kategori dengan produk aktif juga dilindungi dari hapus paksa.",
      dataFlow: [
        { actor: "AdminCatalogCubit", action: "GET /api/v1/admin/dashboard & /admin/products; mendukung upload foto multipart (kamera/galeri)." },
        { actor: "CI4 AdminProductService", action: "Validasi relasi kategori, simpan flag butuh_kemasan_protektif, & gunakan SoftDeletes saat DELETE /admin/products/{id}." },
        { actor: "MySQL DB", action: "Tabel categories, products (deleted_at), product_images langsung tercermin di etalase publik." }
      ],
      endpoints: ["GET /api/v1/admin/dashboard", "GET/POST/PUT/DELETE /api/v1/admin/products", "PATCH /api/v1/admin/products/{id}/stock", "GET/POST/PUT/DELETE /api/v1/admin/categories"],
      tables: ["products", "product_images", "categories"],
      crossLinks: [
        { label: "Lihat hasil spesifikasi biologis ini di layar Customer →", featureId: "product-detail", screenId: "c-B2-02" }
      ],
      screens: [
        { id: "a-A5-01", code: "A5-01", label: "Dashboard KPI", img: "screens/a-A5-01.png", note: "Ringkasan operasional harian, 4 kartu metrik, & daftar tanaman stok menipis (<= 5)." },
        { id: "a-A5-02", code: "A5-02", label: "Kelola Katalog & Stok", img: "screens/a-A5-02.png", note: "Daftar produk dengan badge stok & kemasan protektif, tombol Ubah Stok, Edit, & Arsipkan (Soft Delete)." },
        { id: "a-A5-03", code: "A5-03", label: "Kelola Kategori", img: "screens/a-A5-03.png", note: "6 kategori florikultura dengan guard integritas (kategori berisi produk aktif tidak dapat dihapus)." },
        { id: "a-A5-04", code: "A5-04", label: "Form Produk Biologis", img: "screens/a-A5-04.png", note: "Input harga/stok/berat, toggle Kemasan Protektif, & spesifikasi biologis lengkap." }
      ]
    },
    {
      id: "admin-orders",
      group: "D. Mode Admin (Staff & Owner)",
      roles: ["Staff", "Owner"],
      title: "Pesanan Masuk Admin & Input Nomor Resi",
      subtitle: "Antrean pemenuhan pesanan 7 tab, baca catatan penanganan khusus, & pengiriman nomor resi + FCM.",
      rules: ["FR-23", "FR-26", "RULE-4", "RULE-7"],
      capabilities: [
        "Antrean Pesanan Masuk bertab status (Semua, Belum Bayar, Diproses, Ajuan Batal, Dikirim/Siap Diambil, Selesai, Dibatalkan) dengan pencarian kode/pelanggan/resi.",
        "Detail Pesanan menampilkan alamat lengkap, daftar item bertanda Protektif, serta catatan penanganan khusus dari pembeli.",
        "Input nomor resi (3–100 karakter) untuk Ekspedisi atau ubah ke Siap Diambil (Ambil di Toko), sekaligus memicu notifikasi FCM ke Customer."
      ],
      why: "State machine transisi pesanan dikunci di backend: jika sebuah pesanan sedang berstatus Ajuan Batal (cancel_requested), Staff otomatis diblokir (409 Conflict) dari mengirim paket sampai Owner mengambil keputusan — mencegah paket terlanjur dikirim saat pembeli mengajukan batal.",
      dataFlow: [
        { actor: "AdminOrderDetailCubit", action: "PATCH /api/v1/admin/orders/{id}/status mengirim status ('shipped'/'ready_for_pickup'/'completed') + tracking_number." },
        { actor: "CI4 AdminOrderService", action: "Validasi transisi state machine + tolak 409 jika status sedang cancel_requested." },
        { actor: "NotificationService", action: "Post-commit kirim Push Notification FCM + simpan ke Inbox Customer berisi nomor resi." }
      ],
      endpoints: ["GET /api/v1/admin/orders", "GET /api/v1/admin/orders/{id}", "PATCH /api/v1/admin/orders/{id}/status"],
      tables: ["orders", "order_items", "notifications", "fcm_tokens"],
      crossLinks: [
        { label: "Lihat efek penguncian Ajuan Batal pada Pusat Persetujuan Owner →", featureId: "admin-mod-cancel", screenId: "a-A6-02" },
        { label: "Lihat tampilan resi & notifikasi di sisi Customer →", featureId: "account-help-notif", screenId: "c-B1-05a" }
      ],
      screens: [
        { id: "a-A5-05", code: "A5-05", label: "Pesanan Masuk (7 Tab)", img: "screens/a-A5-05.png", note: "Antrean pesanan dengan pembeda visual Diproses (JNE), Siap Diambil (Toko), & Ajuan Batal (terkunci)." },
        { id: "a-A5-06", code: "A5-06", label: "Detail & Input Resi", img: "screens/a-A5-06.png", note: "Info pelanggan, catatan penanganan, rincian kemasan protektif, & input nomor resi ekspedisi." }
      ]
    },
    {
      id: "admin-mod-cancel",
      group: "D. Mode Admin (Staff & Owner)",
      roles: ["Staff", "Owner"],
      title: "Moderasi Ulasan & Persetujuan Batal/Refund",
      subtitle: "Pemantauan ulasan (moderasi eksklusif Owner) & pusat keputusan final pembatalan/refund.",
      rules: ["FR-24", "FR-27", "RULE-7", "RULE-8", "RULE-11", "RULE-13"],
      capabilities: [
        "Moderasi Ulasan: Staff dapat memantau semua ulasan masuk secara read-only; khusus Owner memiliki tombol Sembunyikan (wajib alasan) & Tampilkan Kembali.",
        "Persetujuan Batal & Refund (Eksklusif Owner): meninjau alasan pembeli, menekan Setujui & Pulihkan Stok atau Tolak Ajuan Pembatalan.",
        "Saat disetujui, stok produk kembali atomik & status berpindah ke Menunggu Refund; setelah dana dikembalikan via Dashboard Midtrans, Owner menandai Refund Selesai."
      ],
      why: "Memisahkan kewenangan finansial (pembatalan lunas & refund) dan reputasi toko (menyembunyikan ulasan) khusus kepada Owner menutup celah penyalahgunaan internal oleh karyawan, sambil tetap menjaga audit trail lengkap di database.",
      dataFlow: [
        { actor: "Owner Review Moderation", action: "PATCH /api/v1/admin/owner/reviews/{id}/visibility → ubah is_hidden + hitung ulang atomik products.rating_avg." },
        { actor: "Owner Cancellation", action: "POST /admin/owner/cancellations/{id}/approve (DB Transaction: pulihkan stok idempoten + refund_status = 'pending') atau /reject." },
        { actor: "Refund Tracking", action: "PATCH /admin/owner/cancellations/{id}/refund → ubah refund_status = 'completed' + kirim notifikasi FCM ke Customer." }
      ],
      endpoints: ["GET /api/v1/admin/reviews", "PATCH /api/v1/admin/owner/reviews/{id}/visibility", "GET /api/v1/admin/owner/cancellations", "POST /api/v1/admin/owner/cancellations/{id}/approve|reject", "PATCH /api/v1/admin/owner/cancellations/{id}/refund"],
      tables: ["reviews", "products", "orders", "order_items", "notifications"],
      crossLinks: [
        { label: "Lihat status Refund di layar Detail Pesanan Customer →", featureId: "orders-review", screenId: "c-B4-03" },
        { label: "Lihat dampak moderasi ulasan di halaman Ulasan Publik →", featureId: "product-detail", screenId: "c-B2-03" }
      ],
      screens: [
        { id: "a-A6-01", code: "A6-01", label: "Moderasi Ulasan", img: "screens/a-A6-01.png", note: "Filter Tampil/Disembunyikan/Berfoto; Staff hanya baca, Owner bisa sembunyikan/tampilkan kembali." },
        { id: "a-A6-02", code: "A6-02", label: "Batal & Refund (Owner)", img: "screens/a-A6-02.png", note: "Eksklusif Owner: Setujui & Pulihkan Stok, Tolak Ajuan, dan Tandai Refund Selesai." }
      ]
    },
    {
      id: "admin-owner-controls",
      group: "D. Mode Admin (Staff & Owner)",
      roles: ["Owner"],
      title: "Kendali Eksklusif Owner (Voucher, Staff, Toko, Laporan)",
      subtitle: "4 modul strategis khusus Pemilik Toko: promo voucher, akun karyawan, konfigurasi ongkir, & laporan penjualan.",
      rules: ["FR-25", "FR-28", "RULE-4", "RULE-11", "RULE-14"],
      capabilities: [
        "Voucher Diskon: CRUD kode voucher (persen/nominal, minimal belanja, kuota, masa berlaku) & toggle Aktif/Nonaktif; kode terkunci read-only bila sudah pernah dipakai.",
        "Akun Karyawan: tambah/edit Staff & nonaktifkan akun (langsung mencabut seluruh refresh token & token FCM karyawan seketika).",
        "Pengaturan Toko: atur nama toko, nomor WhatsApp bantuan, tarif Biaya Kemasan Protektif, kecamatan asal RajaOngkir, & alamat kios.",
        "Laporan Penjualan (WIB): filter Hari Ini / 7 Hari / 30 Hari / Bulan Ini / Rentang Tanggal (≤ 90 hari), KPI Omzet Bersih vs Kotor, Pembatalan & Refund, Top Produk Terlaris, & Tren Harian."
      ],
      why: "Memberi Owner kendali penuh atas parameter bisnis (promo, ongkir, tarif kemasan, keamanan akses karyawan) dan visibilitas keuangan yang jujur (membedakan omzet kotor, diskon voucher, ajuan batal, dan refund) langsung dari satu aplikasi tanpa rekap Excel manual.",
      dataFlow: [
        { actor: "Owner Vouchers & Staff", action: "Seluruh rute /api/v1/admin/owner/* dilindungi RoleFilter('owner'); nonaktifkan Staff langsung revoke refresh_tokens & fcm_tokens." },
        { actor: "StoreSettingsService", action: "PUT /api/v1/admin/owner/store-settings memperbarui origin kecamatan & tarif kemasan untuk transaksi Checkout berikutnya." },
        { actor: "OwnerSalesReportService", action: "GET /api/v1/admin/owner/reports/sales mengagregasi omzet bersih, refund, top produk, & tren harian dalam zona waktu WIB." }
      ],
      endpoints: ["GET/POST/PUT /api/v1/admin/owner/vouchers", "GET/POST/PUT /api/v1/admin/owner/staff", "GET/PUT /api/v1/admin/owner/store-settings", "GET /api/v1/admin/owner/reports/sales"],
      tables: ["vouchers", "voucher_usages", "users", "refresh_tokens", "store_settings", "orders", "order_items"],
      crossLinks: [
        { label: "Lihat efek Voucher & Tarif Kemasan pada Checkout Customer →", featureId: "checkout", screenId: "c-B3-02a" },
        { label: "Kembali ke Peta Mode Admin Owner →", featureId: "admin-shell", screenId: "a-10" }
      ],
      screens: [
        { id: "a-A6-03", code: "A6-03", label: "Voucher Diskon", img: "screens/a-A6-03.png", note: "Kelola voucher non-stackable (HIJAU20, POTONG15K), kuota pemakaian, periode, & toggle aktif." },
        { id: "a-A6-04", code: "A6-04", label: "Akun Karyawan", img: "screens/a-A6-04.png", note: "Daftar akun Staff Operasional dengan pencabutan sesi refresh token instan saat dinonaktifkan." },
        { id: "a-A6-05", code: "A6-05", label: "Pengaturan Toko", img: "screens/a-A6-05.png", note: "Konfigurasi WA bantuan, biaya kemasan protektif (Rp15.000), kecamatan asal RajaOngkir, & alamat kios." },
        { id: "a-A6-06", code: "A6-06", label: "Laporan Penjualan", img: "screens/a-A6-06.png", note: "Filter periode WIB, 4 kartu KPI omzet bersih/kotor, ringkasan refund, Top Produk, & Tren Harian." }
      ]
    }
  ]
};
