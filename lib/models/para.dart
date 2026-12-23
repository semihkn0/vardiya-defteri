/// Para biçimi ve ayrıştırma. Tutarlar her yerde kuruş cinsinden tam sayıdır;
/// hiçbir adımda double kullanılmaz.
library;

/// Girilebilecek en büyük tutar: 99.999.999,99 TL.
const int enBuyukTutarKurus = 9999999999;

const int _enFazlaLiraHanesi = 8;

/// 125050 -> "1.250,50 TL"
String paraBicimle(int kurus, {bool birim = true}) {
  final mutlak = kurus.abs();
  final lira = _binlikAyir((mutlak ~/ 100).toString());
  final kalan = (mutlak % 100).toString().padLeft(2, '0');
  final isaret = kurus < 0 ? '-' : '';
  return '$isaret$lira,$kalan${birim ? ' TL' : ''}';
}

String _binlikAyir(String rakamlar) {
  final sonuc = StringBuffer();
  for (var i = 0; i < rakamlar.length; i++) {
    if (i > 0 && (rakamlar.length - i) % 3 == 0) sonuc.write('.');
    sonuc.write(rakamlar[i]);
  }
  return sonuc.toString();
}

final _binlikli = RegExp(r'^\d{1,3}(\.\d{3})+(,\d{0,2})?$');
final _duz = RegExp(r'^\d+(,\d{0,2})?$');

/// "1.250,50 TL", "1250,5" veya "1250" gibi metni kuruşa çevirir.
/// Anlaşılmayan ya da belirsiz metinde (ör. "12.50") tahmin yürütmez, null döner.
int? paraAyristir(String metin) {
  var temiz = metin.trim().toUpperCase();
  if (temiz.endsWith('TL')) temiz = temiz.substring(0, temiz.length - 2);
  if (temiz.startsWith('₺')) temiz = temiz.substring(1);
  if (temiz.endsWith('₺')) temiz = temiz.substring(0, temiz.length - 1);
  temiz = temiz.trim();
  if (!_binlikli.hasMatch(temiz) && !_duz.hasMatch(temiz)) return null;

  final parcalar = temiz.replaceAll('.', '').split(',');
  final lira = int.tryParse(parcalar[0]);
  if (lira == null || lira > enBuyukTutarKurus ~/ 100) return null;
  final kurusMetni = parcalar.length > 1 ? parcalar[1].padRight(2, '0') : '00';
  return lira * 100 + int.parse(kurusMetni);
}

/// Tuş takımındaki silme tuşu.
const String silTusu = '<';

/// Tuş takımında bir tuşa basılınca yeni giriş metnini verir.
/// Giriş binlik ayırıcısız tutulur: "1250,5". Geçersiz tuş metni değiştirmez.
String tutarTusBas(String giris, String tus) {
  if (tus == silTusu) {
    return giris.isEmpty ? giris : giris.substring(0, giris.length - 1);
  }
  if (tus == ',') {
    if (giris.contains(',')) return giris;
    return giris.isEmpty ? '0,' : '$giris,';
  }
  final virgul = giris.indexOf(',');
  if (virgul >= 0) {
    return giris.length - virgul - 1 >= 2 ? giris : '$giris$tus';
  }
  if (giris == '0') return tus;
  return giris.length >= _enFazlaLiraHanesi ? giris : '$giris$tus';
}

/// Tuş takımıyla yazılan metni ekranda binlik ayırıcılı gösterir: "1250,5" -> "1.250,5"
String girisiGoster(String giris) {
  if (giris.isEmpty) return '0';
  final parcalar = giris.split(',');
  final lira = _binlikAyir(parcalar[0]);
  return parcalar.length > 1 ? '$lira,${parcalar[1]}' : lira;
}

/// Kayıtlı tutarı düzenlemek için tuş takımı girişine çevirir: 125050 -> "1250,50"
String kurustanGiris(int kurus) {
  final kalan = kurus % 100;
  final lira = '${kurus ~/ 100}';
  return kalan == 0 ? lira : '$lira,${kalan.toString().padLeft(2, '0')}';
}
