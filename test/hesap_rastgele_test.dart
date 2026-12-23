import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:vardiya_defteri/models/hesap.dart';

import 'bagimsiz_hesap.dart';
import 'karsilastirma.dart';

Girdi _kopya(Girdi g) => Girdi(
  bozuk: g.bozuk,
  fisler: [...g.fisler],
  nakitler: [...g.nakitler],
  teslimler: [...g.teslimler],
  adetler: [...g.adetler],
  toplam: g.toplam,
  yontem: g.yontem,
  pompa: g.pompa,
);

void main() {
  test('20.000 rastgele vardiya bağımsız hesapla aynı', () {
    final sayac = <String, int>{};
    for (var seed = 1; seed <= 20000; seed++) {
      final g = rastgeleGirdi(Random(seed));
      karsilastir(detayYap(g), g, 'seed=$seed');
      final tur = elleHesapla(g).yazi.split(' ').last;
      sayac[tur] = (sayac[tur] ?? 0) + 1;
    }
    // Üretici her sonucu gerçekten denemiş olmalı.
    for (final tur in ['AÇIK', 'FAZLA', 'TAM', 'girilmedi', 'sayılmadı']) {
      expect(sayac[tur] ?? 0, greaterThan(500), reason: '$tur: $sayac');
    }
  });

  group('her zaman doğru olmalı', () {
    /// Sayılmış ve pompası girilmiş 2.000 rastgele vardiya.
    void herbiri(void Function(Random r, Girdi g, String neden) kontrol) {
      for (var seed = 1; seed <= 2000; seed++) {
        final r = Random(seed);
        final g = rastgeleGirdi(r)
          ..yontem = seed.isEven ? Yontem.adet : Yontem.toplam
          ..adetEski = false
          ..toplamEski = false;
        g.pompa ??= 12345;
        kontrol(r, g, 'seed=$seed $g');
      }
    }

    VardiyaHesabi hesap(Girdi g) => vardiyaHesapla(detayYap(g));

    test('kartların toplamı genel toplamı verir', () {
      herbiri((r, g, neden) {
        final h = hesap(g);
        var kurus = 0, adet = 0;
        for (final k in h.kartlar.values) {
          kurus += k.kurus;
          adet += k.adet;
        }
        expect(kurus, h.kartToplamKurus, reason: neden);
        expect(adet, h.fisAdedi, reason: neden);
      });
    });

    test('fişi başka karta taşımak toplamı ve farkı değiştirmez', () {
      herbiri((r, g, neden) {
        if (g.fisler.isEmpty) return;
        final yeni = _kopya(g);
        final i = r.nextInt(g.fisler.length);
        final (kart, kurus) = g.fisler[i];
        yeni.fisler[i] = (kart + 1, kurus);
        final (a, b) = (hesap(g), hesap(yeni));
        expect(b.kartToplamKurus, a.kartToplamKurus, reason: neden);
        expect(b.farkKurus, a.farkKurus, reason: neden);
        expect(b.kart(kart).adet, a.kart(kart).adet - 1, reason: neden);
        expect(b.kart(kart + 1).kurus, a.kart(kart + 1).kurus + kurus);
      });
    });

    test('teslim edilen kadar eldeki nakit azalınca fark değişmez', () {
      herbiri((r, g, neden) {
        final once = _kopya(g)
          ..yontem = Yontem.toplam
          ..toplam = elleHesapla(g).sayilan;
        final x = rastgeleTutar(r);
        if (once.toplam! < x) once.toplam = once.toplam! + x;
        final sonra = _kopya(once)
          ..toplam = once.toplam! - x
          ..teslimler.add(x);
        final (a, b) = (hesap(once), hesap(sonra));
        expect(b.netNakitKurus, a.netNakitKurus, reason: 'x=$x $neden');
        expect(b.farkKurus, a.farkKurus, reason: 'x=$x $neden');
        expect(
          b.beklenenNakitKurus,
          a.beklenenNakitKurus - x,
          reason: 'x=$x $neden',
        );
      });
    });

    test('kayıtların giriş sırası sonucu değiştirmez', () {
      herbiri((r, g, neden) {
        final karisik = _kopya(g)
          ..fisler.shuffle(r)
          ..nakitler.shuffle(r)
          ..teslimler.shuffle(r);
        karsilastir(detayYap(karisik), g, neden);
      });
    });

    test('adetle sayım ile aynı toplamı yazmak aynı sonucu verir', () {
      herbiri((r, g, neden) {
        final adetle = _kopya(g)..yontem = Yontem.adet;
        final toplamla = _kopya(g)
          ..yontem = Yontem.toplam
          ..toplam = elleHesapla(adetle).sayilan;
        final (a, b) = (hesap(adetle), hesap(toplamla));
        expect(b.sayilanNakitKurus, a.sayilanNakitKurus, reason: neden);
        expect(b.netNakitKurus, a.netNakitKurus, reason: neden);
        expect(b.farkKurus, a.farkKurus, reason: neden);
        expect(b.durum, a.durum, reason: neden);
      });
    });
  });
}
