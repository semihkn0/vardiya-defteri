/// Vardiya hesapları. Arayüzden ve veritabanından bağımsız saf fonksiyonlar.
library;

import 'dart:math';

import 'fis.dart';
import 'nakit.dart';
import 'vardiya.dart';
import 'vardiya_detayi.dart';

enum SonucDurumu { acik, fazla, tam, pompaGirilmedi, nakitSayilmadi }

class KartToplami {
  const KartToplami(this.adet, this.kurus);

  static const bos = KartToplami(0, 0);

  final int adet;
  final int kurus;

  KartToplami ekle(int tutar) => KartToplami(adet + 1, kurus + tutar);

  KartToplami birlestir(KartToplami diger) =>
      KartToplami(adet + diger.adet, kurus + diger.kurus);
}

/// net nakit = sayılan nakit + ara teslimler - başlangıç bozuk parası
int netNakit({
  required int sayilanKurus,
  required int teslimKurus,
  required int baslangicBozukKurus,
}) => sayilanKurus + teslimKurus - baslangicBozukKurus;

/// Elde olması gereken nakit = başlangıç bozuk parası + alınan nakit - teslimler
int beklenenNakit({
  required int baslangicBozukKurus,
  required int alinanKurus,
  required int teslimKurus,
}) => baslangicBozukKurus + alinanKurus - teslimKurus;

/// fark = toplam tahsilat - pompa satışı. Pompa satışı girilmediyse hesaplanmaz.
int? farkHesapla({required int tahsilatKurus, required int? pompaSatisKurus}) =>
    pompaSatisKurus == null ? null : tahsilatKurus - pompaSatisKurus;

SonucDurumu farkDurumu(int? farkKurus) {
  if (farkKurus == null) return SonucDurumu.pompaGirilmedi;
  if (farkKurus < 0) return SonucDurumu.acik;
  if (farkKurus > 0) return SonucDurumu.fazla;
  return SonucDurumu.tam;
}

Map<int, KartToplami> kartToplamlari(Iterable<Fis> fisler) {
  final sonuc = <int, KartToplami>{};
  for (final f in fisler) {
    sonuc[f.kartId] = (sonuc[f.kartId] ?? KartToplami.bos).ekle(f.tutarKurus);
  }
  return sonuc;
}

int sayimToplami(Iterable<NakitSayim> sayimlar) =>
    sayimlar.fold(0, (t, s) => t + s.toplamKurus);

class VardiyaHesabi {
  const VardiyaHesabi({
    required this.kartlar,
    required this.fisAdedi,
    required this.kartToplamKurus,
    required this.alinanNakit,
    required this.beklenenNakitKurus,
    required this.teslimKurus,
    required this.baslangicBozukKurus,
    required this.kayitliSayimKurus,
    required this.sayilanNakitKurus,
    required this.netNakitKurus,
    required this.tahsilatKurus,
    required this.pompaSatisKurus,
    required this.farkKurus,
    required this.durum,
  });

  /// Kart kimliğine göre fiş adedi ve toplamı.
  final Map<int, KartToplami> kartlar;
  final int fisAdedi;
  final int kartToplamKurus;

  /// Vardiya boyunca tek tek girilen nakit satışlar.
  final KartToplami alinanNakit;

  /// Girilenlere göre elde olması gereken nakit. Tahsilat hesabına girmez;
  /// yalnızca sayımla karşılaştırmak içindir.
  final int beklenenNakitKurus;
  final int teslimKurus;
  final int baslangicBozukKurus;

  /// Girilmiş sayım; yeniden onay beklese de durur. Yalnızca göstermek içindir.
  final int? kayitliSayimKurus;

  /// Nakit sayılmadıysa ya da sayım yeniden onay bekliyorsa bu üçü null olur;
  /// 0 TL varsayılmaz.
  final int? sayilanNakitKurus;
  final int? netNakitKurus;
  final int? tahsilatKurus;
  final int? pompaSatisKurus;

  /// Pompa satışı girilmediyse ya da nakit sayılmadıysa null.
  final int? farkKurus;
  final SonucDurumu durum;

  KartToplami kart(int kartId) => kartlar[kartId] ?? KartToplami.bos;

  /// Bozuk para, pompa satışı ya da farklı çıkan sayım yalnızca eski sürümde
  /// kapatılmış vardiyalarda bulunur; onların dökümü ayrıntılı gösterilir.
  bool get sade =>
      baslangicBozukKurus == 0 &&
      pompaSatisKurus == null &&
      (kayitliSayimKurus == null ||
          kayitliSayimKurus == max(beklenenNakitKurus, 0));
}

VardiyaHesabi vardiyaHesapla(VardiyaDetayi detay) {
  final v = detay.vardiya;
  final kartlar = kartToplamlari(detay.fisler);
  final kartToplam = kartlar.values.fold(0, (t, k) => t + k.kurus);
  final teslim = detay.teslimler.fold(0, (t, n) => t + n.tutarKurus);
  final alinan = detay.nakitGirisleri.fold(
    KartToplami.bos,
    (t, n) => t.ekle(n.tutarKurus),
  );
  final kayitliSayim = switch (v.sayimYontemi) {
    null => null,
    SayimYontemi.adet => sayimToplami(detay.sayimlar),
    SayimYontemi.toplam => v.sayilanToplamKurus ?? 0,
  };
  final sayilan = v.sayimBekliyor ? null : kayitliSayim;
  final net = sayilan == null
      ? null
      : netNakit(
          sayilanKurus: sayilan,
          teslimKurus: teslim,
          baslangicBozukKurus: v.baslangicBozukKurus,
        );
  final tahsilat = net == null ? null : net + kartToplam;
  final fark = tahsilat == null
      ? null
      : farkHesapla(
          tahsilatKurus: tahsilat,
          pompaSatisKurus: v.pompaSatisKurus,
        );
  return VardiyaHesabi(
    kartlar: kartlar,
    fisAdedi: detay.fisler.length,
    kartToplamKurus: kartToplam,
    alinanNakit: alinan,
    beklenenNakitKurus: beklenenNakit(
      baslangicBozukKurus: v.baslangicBozukKurus,
      alinanKurus: alinan.kurus,
      teslimKurus: teslim,
    ),
    teslimKurus: teslim,
    baslangicBozukKurus: v.baslangicBozukKurus,
    kayitliSayimKurus: kayitliSayim,
    sayilanNakitKurus: sayilan,
    netNakitKurus: net,
    tahsilatKurus: tahsilat,
    pompaSatisKurus: v.pompaSatisKurus,
    farkKurus: fark,
    durum: tahsilat == null ? SonucDurumu.nakitSayilmadi : farkDurumu(fark),
  );
}

/// Bundan uzun açık kalan vardiya unutulmuş sayılıp sorulur.
const Duration uzunVardiyaSuresi = Duration(hours: 14);

/// "Devam ediyorum" dendikten sonra yeniden sorulana kadar geçen süre.
const Duration uzunVardiyaAraligi = Duration(hours: 12);

/// Geçmişten düzeltmek için yeniden açılan vardiyada aynı süre. Düzeltme kısa
/// sürer; açık unutulursa yeni günün fişleri eski vardiyaya karışır.
const Duration yenidenAcilanAraligi = Duration(hours: 2);

/// Vardiya açık unutulmuş olabilir mi? [sonSorulan], bu vardiya için en son ne
/// zaman sorulduğu ya da vardiyanın yeniden açıldığı andır.
bool uzunVardiyaMi(
  Vardiya vardiya, {
  required DateTime simdi,
  DateTime? sonSorulan,
}) =>
    simdi.difference(vardiya.baslangic) >= uzunVardiyaSuresi &&
    (sonSorulan == null ||
        simdi.difference(sonSorulan).abs() >=
            (vardiya.bitis == null
                ? uzunVardiyaAraligi
                : yenidenAcilanAraligi));

/// Peş peşe iki müşteri aynı tutarı verebilir; süre bu yüzden kısadır.
const Duration tekrarSuresi = Duration(seconds: 30);

/// Teslim seyrek yapılır, aynısı kısa arayla beklenmez.
const Duration teslimTekrarSuresi = Duration(minutes: 2);

bool _azOnceMi(DateTime saat, DateTime simdi, Duration sure) =>
    simdi.difference(saat).abs() <= sure;

/// Aynı yere aynı tutarla girilmiş kayıtların saatlerinden, [son] ile biten
/// ve araları [tekrarSuresi]ni geçmeyenlerin sayısı; [son] da sayılır.
int pesPeseSayisi(Iterable<DateTime> saatler, DateTime son) {
  final sirali = [
    for (final s in saatler)
      if (!s.isAfter(son)) s,
  ]..sort((a, b) => b.compareTo(a));
  var sayi = 0;
  var onceki = son;
  for (final s in sirali) {
    if (!_azOnceMi(s, onceki, tekrarSuresi)) break;
    sayi++;
    onceki = s;
  }
  return sayi;
}

/// Son [sure] içinde aynı nakit tutarı girilmiş mi?
bool tekrarNakitMi(
  Iterable<NakitKaydi> kayitlar, {
  required int tutarKurus,
  required DateTime simdi,
  required Duration sure,
}) => kayitlar.any(
  (n) => n.tutarKurus == tutarKurus && _azOnceMi(n.saat, simdi, sure),
);

/// Bir sıfır eksik ya da fazla yazılmış olabilecek tutar: 50 TL'nin altı ya da
/// 10.000 TL ve üstü. Yalnızca sorulur, engellenmez.
bool alisilmadikTutarMi(int kurus) => kurus < 5000 || kurus >= 1000000;

class AylikOzet {
  const AylikOzet({
    required this.vardiyaSayisi,
    required this.kartlar,
    required this.kartToplamKurus,
    required this.nakitKurus,
    required this.acikKurus,
    required this.fazlaKurus,
    required this.farksizVardiya,
  });

  final int vardiyaSayisi;
  final Map<int, KartToplami> kartlar;
  final int kartToplamKurus;

  /// Net nakitlerin toplamı.
  final int nakitKurus;

  /// Açık veren vardiyaların toplam açığı (pozitif sayı).
  final int acikKurus;
  final int fazlaKurus;

  /// Pompa satışı girilmediği için açık/fazla hesabına katılmayan vardiya sayısı.
  final int farksizVardiya;

  int get netFarkKurus => fazlaKurus - acikKurus;
  int get tahsilatKurus => kartToplamKurus + nakitKurus;
}

/// Yalnızca kapalı vardiyaları toplar; açık vardiyanın nakdi henüz belli değildir.
AylikOzet aylikOzetHesapla(Iterable<VardiyaDetayi> detaylar) {
  final kartlar = <int, KartToplami>{};
  var sayi = 0, kartToplam = 0, nakit = 0, acik = 0, fazla = 0, farksiz = 0;
  for (final detay in detaylar) {
    if (detay.vardiya.acik) continue;
    final h = vardiyaHesapla(detay);
    sayi++;
    kartToplam += h.kartToplamKurus;
    nakit += h.netNakitKurus ?? 0;
    h.kartlar.forEach((id, toplam) {
      kartlar[id] = (kartlar[id] ?? KartToplami.bos).birlestir(toplam);
    });
    final fark = h.farkKurus;
    if (fark == null) {
      farksiz++;
    } else if (fark < 0) {
      acik -= fark;
    } else {
      fazla += fark;
    }
  }
  return AylikOzet(
    vardiyaSayisi: sayi,
    kartlar: kartlar,
    kartToplamKurus: kartToplam,
    nakitKurus: nakit,
    acikKurus: acik,
    fazlaKurus: fazla,
    farksizVardiya: farksiz,
  );
}
