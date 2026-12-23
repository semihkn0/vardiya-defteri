import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:vardiya_defteri/data/depo.dart';
import 'package:vardiya_defteri/models/hesap.dart';
import 'package:vardiya_defteri/models/kart.dart';
import 'package:vardiya_defteri/models/nakit.dart';

import 'bagimsiz_hesap.dart';
import 'ortak.dart';

void main() {
  late Depo depo;

  setUp(() async {
    depo = await bellekDeposu();
    await depo.kartlariEkle(const [
      Kart(ad: 'A', renk: 1, sira: 0),
      Kart(ad: 'B', renk: 2, sira: 1),
      Kart(ad: 'C', renk: 3, sira: 2),
      Kart(ad: 'D', renk: 4, sira: 3),
    ]);
  });
  tearDown(() => depo.db.close());

  /// Kayıtlar vardiya başladıktan [sure] sonra, yani gerekirse ertesi gün girilir.
  Future<int> yaz(DateTime baslangic, Duration sure, Girdi g, bool acik) async {
    final saat = baslangic.add(sure);
    final id = await depo.vardiyaBaslat(
      zaman: baslangic,
      baslangicBozukKurus: g.bozuk,
    );
    for (final (kart, kurus) in g.fisler) {
      await depo.fisEkle(
        vardiyaId: id,
        kartId: kart,
        tutarKurus: kurus,
        saat: saat, //
      );
    }
    for (final (tur, liste) in [
      (NakitTuru.giris, g.nakitler),
      (NakitTuru.teslim, g.teslimler),
    ]) {
      for (final kurus in liste) {
        await depo.nakitEkle(tur, vardiyaId: id, tutarKurus: kurus, saat: saat);
      }
    }
    await depo.sayimToplamiKaydet(id, g.toplam!);
    await depo.pompaSatisiKaydet(id, g.pompa);
    if (!acik) await depo.vardiyaKapat(id, saat);
    return id;
  }

  Future<AylikOzet> ozet(int yil, int ay) async =>
      aylikOzetHesapla(await depo.ayinVardiyalari(DateTime(yil, ay)));

  test('ay sonu, yıl sonu, gece yarısı ve açık vardiya: elle hesap', () async {
    Girdi g(
      int bozuk,
      List<(int, int)> fis,
      List<int> teslim,
      int say,
      int? pompa,
    ) => Girdi(
      bozuk: bozuk,
      fisler: fis,
      teslimler: teslim,
      yontem: Yontem.toplam,
      toplam: say,
      pompa: pompa,
    );
    const sekizSaat = Duration(hours: 8);
    // Kasım'ın son dakikası, Aralık'ta biter: 50+100=150; 150-200=-50
    await yaz(
      DateTime(2026, 11, 30, 23, 59),
      sekizSaat,
      g(0, [(1, 100_00)], [], 50_00, 200_00),
      false, //
    );
    // Aralık'ın ilk anı: 0+10,50=10,50; 10,50-10=0,50
    await yaz(
      DateTime(2026, 12),
      sekizSaat,
      g(0, [(1, 10_50)], [], 0, 10_00),
      false, //
    );
    // Pompa boş: net 30, kart 20
    await yaz(
      DateTime(2026, 12, 23, 22),
      sekizSaat,
      g(0, [(1, 20_00)], [], 30_00, null),
      false, //
    );
    // Yılbaşı gecesi, fişler Ocak'ta: net 100+100-50=150; +300=450; -500=-50
    await yaz(
      DateTime(2026, 12, 31, 22),
      sekizSaat,
      g(50_00, [(2, 300_00)], [100_00], 100_00, 500_00),
      false, //
    );
    // Yılın ilk anı, hâlâ açık: hiçbir toplama girmez
    await yaz(
      DateTime(2027),
      sekizSaat,
      g(0, [(3, 777_00)], [], 999_00, 1),
      true, //
    );

    final kasim = await ozet(2026, 11);
    expect(kasim.vardiyaSayisi, 1);
    expect(kasim.kartToplamKurus, 100_00);
    expect(kasim.nakitKurus, 50_00);
    expect(kasim.acikKurus, 50_00);
    expect(kasim.fazlaKurus, 0);

    final aralik = await ozet(2026, 12);
    expect(aralik.vardiyaSayisi, 3);
    // 10,50 + 20 + 300
    expect(aralik.kartToplamKurus, 330_50);
    expect((aralik.kartlar[1]!.adet, aralik.kartlar[1]!.kurus), (2, 30_50));
    expect((aralik.kartlar[2]!.adet, aralik.kartlar[2]!.kurus), (1, 300_00));
    // 0 + 30 + 150
    expect(aralik.nakitKurus, 180_00);
    expect(aralik.tahsilatKurus, 510_50);
    expect(aralik.acikKurus, 50_00);
    expect(aralik.fazlaKurus, 50);
    expect(aralik.netFarkKurus, -49_50);
    expect(aralik.farksizVardiya, 1);

    expect(await depo.ayinVardiyalari(DateTime(2027)), hasLength(1));
    final ocak = await ozet(2027, 1);
    expect(ocak.vardiyaSayisi, 0);
    expect(ocak.kartlar, isEmpty);
    expect((ocak.kartToplamKurus, ocak.nakitKurus), (0, 0));
    expect((ocak.acikKurus, ocak.fazlaKurus, ocak.farksizVardiya), (0, 0, 0));
  });

  test('1.000 rastgele vardiyanın aylık özeti bağımsız hesapla aynı', () async {
    final sinirlar = [
      DateTime(2026, 11, 30, 23, 59, 59, 999),
      DateTime(2026, 12),
      DateTime(2026, 12, 31, 23, 59, 59, 999),
      DateTime(2027),
      DateTime(2027, 1, 31, 22),
      DateTime(2027, 2, 28, 23, 30),
      DateTime(2027, 3),
    ];
    final hepsi = <({DateTime baslangic, bool acik, Girdi girdi})>[];
    for (var seed = 1; seed <= 1000; seed++) {
      final r = Random(seed);
      int birDenBuyuk(int k) => k == 0 ? 1 : k;
      final g = rastgeleGirdi(r)
        ..yontem = Yontem.toplam
        ..toplamEski = false;
      g
        ..fisler = [for (final (k, t) in g.fisler) (k, birDenBuyuk(t))]
        ..nakitler = [for (final t in g.nakitler) birDenBuyuk(t)]
        ..teslimler = [for (final t in g.teslimler) birDenBuyuk(t)];
      final baslangic = r.nextInt(3) == 0
          ? sinirlar[r.nextInt(sinirlar.length)]
          : DateTime(2026, 11, 1, 0, r.nextInt(150 * 24 * 60));
      final acik = seed == 1000;
      await yaz(baslangic, Duration(minutes: r.nextInt(900)), g, acik);
      hepsi.add((baslangic: baslangic, acik: acik, girdi: g));
    }
    var toplamVardiya = 0;
    for (final (yil, ay) in [
      (2026, 10), (2026, 11), (2026, 12), (2027, 1), (2027, 2), (2027, 3),
      (2027, 4), //
    ]) {
      final u = await ozet(yil, ay);
      final b = ayHesapla(hepsi, yil, ay);
      final neden = '$ay.$yil';
      expect(u.vardiyaSayisi, b.vardiya, reason: neden);
      expect(u.kartToplamKurus, b.kart, reason: neden);
      expect(u.nakitKurus, b.nakit, reason: neden);
      expect(u.tahsilatKurus, b.kart + b.nakit, reason: neden);
      expect(u.acikKurus, b.acik, reason: neden);
      expect(u.fazlaKurus, b.fazla, reason: neden);
      expect(u.netFarkKurus, b.fazla - b.acik, reason: neden);
      expect(u.farksizVardiya, b.farksiz, reason: neden);
      expect(
        {
          for (final e in u.kartlar.entries)
            e.key: (e.value.adet, e.value.kurus),
        },
        b.kartlar,
        reason: neden,
      );
      toplamVardiya += b.vardiya;
    }
    expect(toplamVardiya, 999);
  });
}
