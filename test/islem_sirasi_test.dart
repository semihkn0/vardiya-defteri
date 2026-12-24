import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vardiya_defteri/data/depo.dart';
import 'package:vardiya_defteri/data/veritabani.dart';
import 'package:vardiya_defteri/models/kart.dart';
import 'package:vardiya_defteri/models/nakit.dart';
import 'package:vardiya_defteri/models/vardiya.dart';
import 'package:vardiya_defteri/models/vardiya_detayi.dart';

import 'bagimsiz_hesap.dart';
import 'karsilastirma.dart';

/// Gerçek dosyada, rastgele sırayla yapılan işlemler. [g] ne olması gerektiğini
/// uygulamadan bağımsız tutar; her adımda veritabanından okunanla karşılaştırılır.
class _Senaryo {
  _Senaryo(this.defter, this.seed) : r = Random(seed);

  final _Defter defter;
  final int seed;
  final Random r;
  final gunluk = <String>[];
  final an = DateTime(2026, 12, 23, 22);
  late int id;
  late Girdi g;
  bool acik = true;

  Depo get depo => defter.depo;

  /// Nakit değişti: girilmiş sayımların ikisi de eskidi.
  void _nakitDegisti() {
    if (g.yontem != null) g.adetEski = g.toplamEski = true;
  }

  Future<VardiyaDetayi> kontrol() async {
    final d = (await depo.detay(id))!;
    final nerede = 'seed=$seed işlemler:\n  ${gunluk.join('\n  ')}';
    karsilastir(d, g, nerede);
    expect(d.vardiya.acik, acik, reason: nerede);
    expect(
      d.vardiya.sayimBekliyor,
      g.bekliyor,
      reason: 'onay bekliyor $nerede',
    );
    for (var i = 0; i < paraBirimleri.length; i++) {
      expect(d.adet(paraBirimleri[i]), g.adetler[i], reason: 'adet $i $nerede');
    }
    return d;
  }

  Future<void> reddedilir(Future<void> Function() islem) async {
    try {
      await islem();
    } on DefterHatasi {
      defter.red++;
      return;
    }
    fail('Reddedilmeliydi. seed=$seed işlemler:\n  ${gunluk.join('\n  ')}\n$g');
  }

  Future<void> kapatmayiDene() async {
    await depo.vardiyaKapat(id, an);
    acik = false;
    defter.kapanan++;
    // Geçerli sayım yoksa girilen nakitlere göre kalan yazılır.
    if (g.yontem == null || g.bekliyor) {
      if (g.bekliyor) defter.eskiSayim++;
      g
        ..toplam = max(elleHesapla(g).beklenen, 0)
        ..yontem = Yontem.toplam
        ..toplamEski = false;
    }
  }

  Future<void> adim(VardiyaDetayi d) async {
    if (!acik) {
      switch (r.nextInt(4)) {
        case 0:
          gunluk.add('kapalıya fiş/teslim/bozuk yazmayı dene');
          await reddedilir(
            () => depo.fisEkle(
              vardiyaId: id,
              kartId: 1,
              tutarKurus: 1,
              saat: an, //
            ),
          );
          await reddedilir(
            () => depo.nakitEkle(
              NakitTuru.teslim,
              vardiyaId: id,
              tutarKurus: 1,
              saat: an, //
            ),
          );
          await reddedilir(() => depo.baslangicBozukKaydet(id, g.bozuk + 1));
        case 1:
          gunluk.add('veritabanını kapat aç');
          await defter.kapatAc();
        default:
          gunluk.add('yeniden aç');
          await depo.vardiyaYenidenAc(id);
          acik = true;
      }
      return;
    }
    final kurus = rastgeleTutar(r);
    final tur = r.nextBool() ? NakitTuru.giris : NakitTuru.teslim;
    final (nakitler, kayitlar) = tur == NakitTuru.giris
        ? (g.nakitler, d.nakitGirisleri)
        : (g.teslimler, d.teslimler);
    switch (r.nextInt(28)) {
      case < 5:
        final kart = 1 + r.nextInt(3);
        gunluk.add('fiş ekle kart=$kart $kurus');
        await depo.fisEkle(
          vardiyaId: id,
          kartId: kart,
          tutarKurus: kurus,
          saat: an, //
        );
        g.fisler.add((kart, kurus));
      case < 7 when g.fisler.isNotEmpty:
        final i = r.nextInt(g.fisler.length);
        final kart = 1 + r.nextInt(3);
        gunluk.add('fiş düzenle #$i kart=$kart $kurus');
        await depo.fisGuncelle(d.fisler[i], kartId: kart, tutarKurus: kurus);
        g.fisler[i] = (kart, kurus);
      case < 9 when g.fisler.isNotEmpty:
        final i = r.nextInt(g.fisler.length);
        gunluk.add('fiş sil #$i');
        await depo.fisSil(d.fisler[i]);
        g.fisler.removeAt(i);
      case < 12:
        gunluk.add('${tur.name} ekle $kurus');
        await depo.nakitEkle(tur, vardiyaId: id, tutarKurus: kurus, saat: an);
        nakitler.add(kurus);
        _nakitDegisti();
      case 12 when nakitler.isNotEmpty:
        final i = r.nextInt(nakitler.length);
        gunluk.add('${tur.name} düzenle #$i $kurus');
        await depo.nakitGuncelle(kayitlar[i], tutarKurus: kurus);
        nakitler[i] = kurus;
        _nakitDegisti();
      case 13 when nakitler.isNotEmpty:
        final i = r.nextInt(nakitler.length);
        gunluk.add('${tur.name} sil #$i');
        await depo.nakitSil(kayitlar[i]);
        nakitler.removeAt(i);
        _nakitDegisti();
      case 14:
        final yeni = r.nextInt(3) == 0 ? g.bozuk : sifirOlabilen(r);
        gunluk.add('bozuk para $yeni');
        await depo.baslangicBozukKaydet(id, yeni);
        if (yeni != g.bozuk) _nakitDegisti();
        g.bozuk = yeni;
      case 15:
        g.pompa = r.nextInt(4) == 0 ? null : sifirOlabilen(r);
        gunluk.add('pompa ${g.pompa}');
        await depo.pompaSatisiKaydet(id, g.pompa);
      case < 19:
        final i = r.nextInt(paraDegerleri.length);
        final adet = rastgeleAdet(r);
        gunluk.add('adet #$i = $adet');
        await depo.sayimAdediKaydet(id, paraBirimleri[i], adet);
        g.adetler[i] = adet;
        g.yontem = Yontem.adet;
      case < 21:
        g.toplam = sifirOlabilen(r);
        gunluk.add('toplam yaz ${g.toplam}');
        await depo.sayimToplamiKaydet(id, g.toplam!);
        g.yontem = Yontem.toplam;
        g.toplamEski = false;
      case 21:
        gunluk.add('"Adetle say"a geç');
        await depo.sayimYontemiKaydet(id, SayimYontemi.adet);
        g.yontem = Yontem.adet;
      case 22 when g.yontem != null:
        gunluk.add('sayımı onayla');
        await depo.sayimOnayla(id);
        if (g.yontem == Yontem.adet) g.adetEski = false;
        if (g.yontem == Yontem.toplam) g.toplamEski = false;
      case 23:
        gunluk.add('veritabanını kapat aç');
        await defter.kapatAc();
      default:
        gunluk.add('kapatmayı dene');
        await kapatmayiDene();
    }
  }

  Future<void> calistir() async {
    g = Girdi(bozuk: sifirOlabilen(r));
    gunluk.add('başlat bozuk=${g.bozuk}');
    id = await depo.vardiyaBaslat(zaman: an, baslangicBozukKurus: g.bozuk);
    var d = await kontrol();
    for (var i = 20 + r.nextInt(25); i > 0; i--) {
      await adim(d);
      d = await kontrol();
    }
    if (acik) {
      gunluk.add('son sayım ve kapat');
      g
        ..toplam = sifirOlabilen(r)
        ..yontem = Yontem.toplam
        ..toplamEski = false;
      await depo.sayimToplamiKaydet(id, g.toplam!);
      await kapatmayiDene();
    }
    await kontrol();
  }
}

class _Defter {
  _Defter(this.yol);

  final String yol;
  late Depo depo;
  int red = 0, eskiSayim = 0, kapanan = 0;

  Future<void> ac() async {
    depo = Depo(
      await veritabaniAc(fabrika: databaseFactoryFfiNoIsolate, yol: yol),
    );
    // Yalnızca testi hızlandırır; diske tam yazmayı depo_test sınar.
    await depo.db.execute('PRAGMA synchronous = OFF');
  }

  Future<void> kapatAc() async {
    await depo.db.close();
    await ac();
  }
}

void main() {
  late Directory klasor;
  late _Defter defter;
  final an = DateTime(2026, 12, 23, 22);

  setUp(() async {
    sqfliteFfiInit();
    klasor = Directory.systemTemp.createTempSync('islem_sirasi');
    defter = _Defter(p.join(klasor.path, 'v.db'));
    await defter.ac();
    await defter.depo.kartlariEkle(const [
      Kart(ad: 'A', renk: 1, sira: 0),
      Kart(ad: 'B', renk: 2, sira: 1),
      Kart(ad: 'C', renk: 3, sira: 2),
    ]);
  });
  tearDown(() async {
    await defter.depo.db.close();
    klasor.deleteSync(recursive: true);
  });

  for (var grup = 0; grup < 6; grup++) {
    test(
      'rastgele işlem sırası, seed ${grup * 100 + 1}-${grup * 100 + 100}',
      () async {
        final hepsi = <_Senaryo>[];
        for (var i = 1; i <= 100; i++) {
          final s = _Senaryo(defter, grup * 100 + i);
          await s.calistir();
          hepsi.add(s);
        }
        // Sonraki vardiyalar öncekileri bozmamış ve hepsi diskte olmalı.
        await defter.kapatAc();
        for (final s in hepsi) {
          await s.kontrol();
        }
        expect(defter.kapanan, greaterThan(100));
        expect(defter.eskiSayim, greaterThan(50));
      },
    );
  }

  test(
    'toplamdan "Adetle say"a dönünce eski adetler onaysız sayılmaz',
    () async {
      final depo = defter.depo;
      final id = await depo.vardiyaBaslat(zaman: an, baslangicBozukKurus: 0);
      // 20 x 200 = 4.000 sayıldı, sonra 3.000 teslim edildi, elde 1.000 kaldı.
      await depo.sayimAdediKaydet(id, paraBirimleri[0], 20);
      await depo.nakitEkle(
        NakitTuru.teslim,
        vardiyaId: id,
        tutarKurus: 3000_00,
        saat: an, //
      );
      await depo.sayimToplamiKaydet(id, 1000_00);
      // Teslimden önceki adetlere dönüldü.
      await depo.sayimYontemiKaydet(id, SayimYontemi.adet);
      await depo.nakitEkle(
        NakitTuru.giris,
        vardiyaId: id,
        tutarKurus: 4000_00,
        saat: an, //
      );
      await depo.vardiyaKapat(id, an);
      expect(
        (await depo.detay(id))!.vardiya.sayilanToplamKurus,
        1000_00,
        reason: 'teslimden önceki 4.000 TL sayımla vardiya kapandı',
      );
    },
  );

  test(
    'fiş ekleyip silmek ve karta taşımak: veritabanından okunan sonuç',
    () async {
      final depo = defter.depo;
      for (var seed = 1; seed <= 60; seed++) {
        final r = Random(seed);
        final g = Girdi(
          bozuk: sifirOlabilen(r),
          fisler: [
            for (var i = 0; i < 5; i++) (1 + r.nextInt(2), rastgeleTutar(r)),
          ],
          yontem: Yontem.toplam,
          toplam: sifirOlabilen(r),
          pompa: sifirOlabilen(r),
        );
        final id = await depo.vardiyaBaslat(
          zaman: an,
          baslangicBozukKurus: g.bozuk,
        );
        for (final (kart, kurus) in g.fisler) {
          await depo.fisEkle(
            vardiyaId: id,
            kartId: kart,
            tutarKurus: kurus,
            saat: an, //
          );
        }
        await depo.sayimToplamiKaydet(id, g.toplam!);
        await depo.pompaSatisiKaydet(id, g.pompa);
        Future<void> bak(String ne) async =>
            karsilastir((await depo.detay(id))!, g, 'seed=$seed $ne');
        await bak('başta');

        final ek = await depo.fisEkle(
          vardiyaId: id,
          kartId: 3,
          tutarKurus: rastgeleTutar(r),
          saat: an, //
        );
        await depo.fisSil(ek);
        await bak('ekleyip silince');

        final (_, kurus) = g.fisler[2];
        final onceki = elleHesapla(g).fark;
        await depo.fisGuncelle(
          (await depo.detay(id))!.fisler[2],
          kartId: 3,
          tutarKurus: kurus,
        );
        g.fisler[2] = (3, kurus);
        expect(elleHesapla(g).fark, onceki);
        await bak('karta taşıyınca');
        await depo.vardiyaKapat(id, an);
      }
    },
  );
}
