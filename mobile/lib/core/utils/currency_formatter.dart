/// Memformat nominal bilangan bulat menjadi string Rupiah bertitik (`Rp185.000`).
String formatRupiah(int amount) {
  final isNegative = amount < 0;
  final str = amount.abs().toString();
  final buf = StringBuffer(isNegative ? '-Rp' : 'Rp');
  for (var i = 0; i < str.length; i++) {
    if (i > 0 && (str.length - i) % 3 == 0) {
      buf.write('.');
    }
    buf.write(str[i]);
  }
  return buf.toString();
}
