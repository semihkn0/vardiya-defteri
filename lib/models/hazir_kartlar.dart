import 'kart.dart';

/// Kendi rengi olmayan kartlara sırayla verilen renkler. Kırmızı, turuncu ve yeşil bilerek yok:
/// sonuç ekranında açık, fazla ve tam anlamına gelirler.
/// Sıra, art arda gelen renkler kolay ayırt edilsin diye seçildi.
const Map<int, String> kartRenkleri = {
  0xFF1565C0: 'Mavi',
  0xFF6A1B9A: 'Mor',
  0xFF00838F: 'Turkuaz',
  0xFFC2185B: 'Pembe',
  0xFF5D4037: 'Kahverengi',
  0xFF546E7A: 'Gri',
  0xFF1A237E: 'Lacivert',
  0xFF212121: 'Siyah',
  0xFF7E57C2: 'Leylak',
  0xFF0277BD: 'Gök mavisi',
};

const int _akbank = 0xFFE30613;
const int _garanti = 0xFF2C873A;
const int _halkbank = 0xFF004F9F;
const int _isBankasi = 0xFF1677C4;
const int _vakifbank = 0xFFA06A00;
const int _yapiKredi = 0xFF0B2A63;
const int _ziraat = 0xFFB5121B;
const int _denizbank = 0xFF006BB1;
const int _fibabanka = 0xFF0A5FD0;
const int _ing = 0xFFCF4A00;
const int _qnb = 0xFF870052;
const int _sekerbank = 0xFF007A3D;
const int _teb = 0xFF077D54;
const int _albaraka = 0xFFB85C00;
const int _kuveytTurk = 0xFF0B6B50;
const int _turkiyeFinans = 0xFF007F76;
const int _vakifKatilim = 0xFF25477B;
const int _ziraatKatilim = 0xFFD32030;

/// Bankaların logo renklerine yakın tonlar. Benzeyenler ayırt edilsin,
/// üstündeki beyaz yazı okunsun diye bazıları açılıp koyulaştırıldı.
const Map<int, String> bankaRenkleri = {
  _akbank: 'Akbank kırmızısı',
  _garanti: 'Garanti yeşili',
  _halkbank: 'Halkbank mavisi',
  _isBankasi: 'İş Bankası mavisi',
  _vakifbank: 'VakıfBank koyu sarısı',
  _yapiKredi: 'Yapı Kredi laciverti',
  _ziraat: 'Ziraat kırmızısı',
  _denizbank: 'DenizBank mavisi',
  _fibabanka: 'Fibabanka mavisi',
  _ing: 'ING turuncusu',
  _qnb: 'QNB moru',
  _sekerbank: 'Şekerbank yeşili',
  _teb: 'TEB yeşili',
  _albaraka: 'Albaraka turuncusu',
  _kuveytTurk: 'Kuveyt Türk yeşili',
  _turkiyeFinans: 'Türkiye Finans turkuazı',
  _vakifKatilim: 'Vakıf Katılım laciverti',
  _ziraatKatilim: 'Ziraat Katılım kırmızısı',
};

const int _turkuaz = 0xFF00838F;
const int _pembe = 0xFFC2185B;
const int _kahverengi = 0xFF5D4037;
const int _gri = 0xFF546E7A;

class HazirKart {
  const HazirKart(this.ad, {this.renk});

  final String ad;

  /// Belirtilmezse seçilen kartlar arasında en az kullanılan renk verilir.
  final int? renk;
}

const HazirKart _paro = HazirKart('Paro', renk: _pembe);
const String _yayginBankalar = 'Yaygın bankalar';

/// İlk açılışta işaretli gelenler: yaygın bankaların hepsi ve Paro.
final List<HazirKart> varsayilanKartlar = [
  ...hazirKartGruplari[_yayginBankalar]!,
  _paro,
];

/// Bankalar her grupta alfabetik sıradadır.
const Map<String, List<HazirKart>> hazirKartGruplari = {
  _yayginBankalar: [
    HazirKart('Akbank', renk: _akbank),
    HazirKart('Garanti BBVA', renk: _garanti),
    HazirKart('Halkbank', renk: _halkbank),
    HazirKart('İş Bankası', renk: _isBankasi),
    HazirKart('VakıfBank', renk: _vakifbank),
    HazirKart('Yapı Kredi', renk: _yapiKredi),
    HazirKart('Ziraat Bankası', renk: _ziraat),
  ],
  'Diğer bankalar': [
    HazirKart('DenizBank', renk: _denizbank),
    HazirKart('Fibabanka', renk: _fibabanka),
    HazirKart('ING', renk: _ing),
    HazirKart('QNB', renk: _qnb),
    HazirKart('Şekerbank', renk: _sekerbank),
    HazirKart('TEB', renk: _teb),
  ],
  'Katılım bankaları': [
    HazirKart('Albaraka Türk', renk: _albaraka),
    HazirKart('Kuveyt Türk', renk: _kuveytTurk),
    HazirKart('Türkiye Finans', renk: _turkiyeFinans),
    HazirKart('Vakıf Katılım', renk: _vakifKatilim),
    HazirKart('Ziraat Katılım', renk: _ziraatKatilim),
  ],
  'Diğer ödemeler': [
    _paro,
    HazirKart('Filo Kartı', renk: _turkuaz),
    HazirKart('Veresiye', renk: _kahverengi),
    HazirKart('Havale/EFT', renk: _gri),
  ],
};

/// Kullanılan renkler içinde en az geçen rengi verir; böylece on karta kadar
/// iki kart aynı renge düşmez.
int siradakiRenk(Iterable<int> kullanilan) {
  final sayac = {for (final renk in kartRenkleri.keys) renk: 0};
  for (final renk in kullanilan) {
    if (sayac.containsKey(renk)) sayac[renk] = sayac[renk]! + 1;
  }
  return sayac.entries.reduce((a, b) => b.value < a.value ? b : a).key;
}

/// Adı [varOlanlar] ile çakışırsa sonuna numara ekler: "Ziraat Bankası 2".
String benzersizAd(String ad, Iterable<String> varOlanlar) {
  final adlar = varOlanlar.toSet();
  if (!adlar.contains(ad)) return ad;
  var no = 2;
  while (adlar.contains('$ad $no')) {
    no++;
  }
  return '$ad $no';
}

/// Seçilen hazır kartları, mevcut kartların devamına eklenecek hale getirir.
List<Kart> kartlariHazirla(
  Iterable<HazirKart> secilenler, {
  List<Kart> mevcut = const [],
}) {
  final renkler = [for (final k in mevcut) k.renk];
  final adlar = [for (final k in mevcut) k.ad];
  // Sabit renkler önce ayrılır ki otomatik renkler onlarla çakışmasın.
  for (final h in secilenler) {
    if (h.renk != null) renkler.add(h.renk!);
  }
  var sira = mevcut.fold(
    -1,
    (enBuyuk, k) => k.sira > enBuyuk ? k.sira : enBuyuk,
  );
  final sonuc = <Kart>[];
  for (final h in secilenler) {
    var renk = h.renk;
    if (renk == null) {
      renk = siradakiRenk(renkler);
      renkler.add(renk);
    }
    final ad = benzersizAd(h.ad, adlar);
    adlar.add(ad);
    sonuc.add(Kart(ad: ad, renk: renk, sira: ++sira));
  }
  return sonuc;
}
