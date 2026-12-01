String rupiah(dynamic value) {
  final n = double.tryParse(value.toString()) ?? 0;
  final s = n.round().toString();
  final b = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return 'Rp $b';
}

String priceLabel(Map<String, dynamic> item) {
  if (item['type'] == 'gratis') return 'GRATIS';
  return rupiah(item['price']);
}

String kondisiLabel(String? k) {
  switch (k) {
    case 'seperti_baru':
      return 'Seperti baru';
    case 'baik':
      return 'Baik';
    case 'cukup':
      return 'Cukup';
    case 'perlu_perbaikan':
      return 'Perlu perbaikan';
    default:
      return '-';
  }
}