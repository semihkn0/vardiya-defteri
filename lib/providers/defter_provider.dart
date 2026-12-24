import 'package:flutter/foundation.dart';

import '../data/depo.dart';
import '../models/fis.dart';
import '../models/hesap.dart';
import '../models/kart.dart';
import '../models/nakit.dart';
import '../models/vardiya.dart';
import '../models/vardiya_detayi.dart';

/// Başlangıç ekranında gösterilen kapalı vardiya sayısı. Eskiler Geçmiş'tedir.
const int sonVardiyaSayisi = 30;

/// Kartları ve açık vardiyayı tutar. Her değişiklik önce veritabanına yazılır,
/// ekran sonra veritabanından tazelenir.
class DefterProvider extends ChangeNotifier {
  DefterProvider(this.depo, {DateTime Function()? simdi})
    : simdi = simdi ?? DateTime.now;

  final Depo depo;
  final DateTime Function() simdi;

  bool _hazir = false;
  List<Kart> _kartlar = const [];
  VardiyaDetayi? _acik;
  VardiyaHesabi? _hesap;
  List<VardiyaDetayi> _sonVardiyalar = const [];

  bool get hazir => _hazir;

  /// Pasifler dahil bütün kartlar, kullanıcının sırasıyla.
  List<Kart> get kartlar => _kartlar;

  /// Açık vardiya yoksa null.
  VardiyaDetayi? get acik => _acik;
  VardiyaHesabi? get hesap => _hesap;

  /// Başlangıç ekranındaki kapalı vardiyalar. Vardiya açıkken okunmaz, boştur;
  /// fiş girişini yavaşlatmasın.
  List<VardiyaDetayi> get sonVardiyalar => _sonVardiyalar;

  /// Ana ekranda görünecek kartlar. Pasif kartın bu vardiyada fişi varsa o da
  /// görünür; yoksa kutuların toplamı genel toplamı tutmazdı.
  List<Kart> get gorunenKartlar => [
    for (final k in _kartlar)
      if (k.aktif || (_hesap?.kart(k.id!).adet ?? 0) > 0) k,
  ];

  Kart? kart(int id) {
    for (final k in _kartlar) {
      if (k.id == id) return k;
    }
    return null;
  }

  Future<void> yenile() async {
    final kartlar = await depo.kartlar();
    final acik = await depo.acikVardiya();
    final son = acik == null
        ? await depo.sonVardiyalar(sonVardiyaSayisi)
        : const <VardiyaDetayi>[];
    _kartlar = kartlar;
    _acik = acik;
    _sonVardiyalar = son;
    _hesap = acik == null ? null : vardiyaHesapla(acik);
    _hazir = true;
    notifyListeners();
  }

  Future<T> _yaz<T>(Future<T> Function() islem) async {
    final T sonuc;
    try {
      sonuc = await islem();
    } catch (_) {
      // Asıl hata, tazeleme hatasının arkasında kaybolmasın.
      try {
        await yenile();
      } catch (_) {}
      rethrow;
    }
    try {
      await yenile();
    } catch (_) {
      // Kayıt diskte; "kaydedilmedi" denirse aynı fiş ikinci kez girilirdi.
      throw const DefterHatasi(
        'Kaydedildi ama ekran tazelenemedi. Aynı kaydı tekrar girme; '
        'uygulamayı kapatıp yeniden aç.',
      );
    }
    return sonuc;
  }

  int get _vardiyaId =>
      _acik?.vardiya.id ?? (throw const DefterHatasi('Açık vardiya yok.'));

  // --- Kartlar ---

  Future<void> kartlariEkle(List<Kart> yeniler) =>
      _yaz(() => depo.kartlariEkle(yeniler));

  Future<void> kartGuncelle(Kart kart) => _yaz(() => depo.kartGuncelle(kart));

  Future<void> kartSil(int id) => _yaz(() => depo.kartSil(id));

  Future<void> kartTasi(int eski, int yeni) {
    final sirali = [..._kartlar];
    sirali.insert(yeni, sirali.removeAt(eski));
    // Sürükleme bitince liste eski haline zıplamasın diye hemen gösterilir.
    _kartlar = sirali;
    notifyListeners();
    return _yaz(() => depo.kartlariSirala([for (final k in sirali) k.id!]));
  }

  // --- Vardiya ---

  Future<void> vardiyaBaslat(int baslangicBozukKurus) => _yaz(
    () => depo.vardiyaBaslat(
      zaman: simdi(),
      baslangicBozukKurus: baslangicBozukKurus,
    ),
  );

  Future<void> baslangicBozukKaydet(int kurus) =>
      _yaz(() => depo.baslangicBozukKaydet(_vardiyaId, kurus));

  Future<void> pompaSatisiKaydet(int? kurus) =>
      _yaz(() => depo.pompaSatisiKaydet(_vardiyaId, kurus));

  Future<void> vardiyaNotuKaydet(String? not) =>
      _yaz(() => depo.vardiyaNotuKaydet(_vardiyaId, not));

  Future<void> vardiyaKapat() =>
      _yaz(() => depo.vardiyaKapat(_vardiyaId, simdi()));

  Future<void> vardiyaSil(int id) => _yaz(() => depo.vardiyaSil(id));

  Future<void> vardiyaYenidenAc(int id) => _yaz(() async {
    await depo.vardiyaYenidenAc(id);
    // Süre şimdi başlar; açar açmaz "hâlâ açık" diye sorulmasın.
    await uzunVardiyaSoruldu(id);
  });

  static const String _uzunVardiyaAyari = 'uzun_vardiya_soruldu';

  /// Açık vardiya unutulmuş görünüyorsa true. Olağan sürede veritabanına
  /// gidilmez. Okuma hatası uyarıyı atlatır, uygulamayı durdurmaz.
  Future<bool> uzunVardiyaSorulsunMu() async {
    final vardiya = _acik?.vardiya;
    if (vardiya == null || !uzunVardiyaMi(vardiya, simdi: simdi())) {
      return false;
    }
    try {
      final kayit = (await depo.ayarOku(_uzunVardiyaAyari))?.split(':');
      final saat = kayit?.length == 2 && kayit![0] == '${vardiya.id}'
          ? int.tryParse(kayit[1])
          : null;
      return uzunVardiyaMi(
        vardiya,
        simdi: simdi(),
        sonSorulan: saat == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(saat),
      );
    } catch (hata) {
      debugPrint('Uzun vardiya ayarı okunamadı: $hata');
      return false;
    }
  }

  Future<void> uzunVardiyaSoruldu(int vardiyaId) async {
    try {
      await depo.ayarYaz(
        _uzunVardiyaAyari,
        '$vardiyaId:${simdi().millisecondsSinceEpoch}',
      );
    } catch (hata) {
      debugPrint('Uzun vardiya ayarı yazılamadı: $hata');
    }
  }

  // --- Fişler ---

  bool tekrarMi(int kartId, int tutarKurus) => tekrarFisMi(
    _acik?.fisler ?? const [],
    kartId: kartId,
    tutarKurus: tutarKurus,
    simdi: simdi(),
  );

  Future<Fis> fisEkle(int kartId, int tutarKurus, {String? not}) => _yaz(
    () => depo.fisEkle(
      vardiyaId: _vardiyaId,
      kartId: kartId,
      tutarKurus: tutarKurus,
      saat: simdi(),
      not: not,
    ),
  );

  Future<void> fisGuncelle(
    Fis fis, {
    required int kartId,
    required int tutarKurus,
    String? not,
  }) => _yaz(
    () =>
        depo.fisGuncelle(fis, kartId: kartId, tutarKurus: tutarKurus, not: not),
  );

  Future<void> fisSil(Fis fis) => _yaz(() => depo.fisSil(fis));

  // --- Nakit ---

  bool tekrarNakit(int tutarKurus) => tekrarNakitMi(
    _acik?.nakitGirisleri ?? const [],
    tutarKurus: tutarKurus,
    simdi: simdi(),
  );

  bool tekrarTeslim(int tutarKurus) => tekrarNakitMi(
    _acik?.teslimler ?? const [],
    tutarKurus: tutarKurus,
    simdi: simdi(),
    sure: teslimTekrarSuresi,
  );

  Future<void> nakitEkle(NakitTuru tur, int tutarKurus, {String? not}) => _yaz(
    () => depo.nakitEkle(
      tur,
      vardiyaId: _vardiyaId,
      tutarKurus: tutarKurus,
      saat: simdi(),
      not: not,
    ),
  );

  Future<void> nakitGuncelle(
    NakitKaydi kayit, {
    required int tutarKurus,
    String? not,
  }) => _yaz(() => depo.nakitGuncelle(kayit, tutarKurus: tutarKurus, not: not));

  Future<void> nakitSil(NakitKaydi kayit) => _yaz(() => depo.nakitSil(kayit));

  Future<void> sayimYontemiKaydet(SayimYontemi yontem) =>
      _yaz(() => depo.sayimYontemiKaydet(_vardiyaId, yontem));

  Future<void> sayimAdediKaydet(ParaBirimi birim, int adet) =>
      _yaz(() => depo.sayimAdediKaydet(_vardiyaId, birim, adet));

  Future<void> sayimToplamiKaydet(int kurus) =>
      _yaz(() => depo.sayimToplamiKaydet(_vardiyaId, kurus));

  Future<void> sayimOnayla() => _yaz(() => depo.sayimOnayla(_vardiyaId));
}
