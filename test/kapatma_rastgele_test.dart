import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vardiya_defteri/data/depo.dart';
import 'package:vardiya_defteri/main.dart';
import 'package:vardiya_defteri/models/hazir_kartlar.dart';
import 'package:vardiya_defteri/models/hesap.dart';
import 'package:vardiya_defteri/models/nakit.dart';
import 'package:vardiya_defteri/providers/defter_provider.dart';
import 'package:vardiya_defteri/providers/tema_provider.dart';
import 'package:vardiya_defteri/widgets/ozet_satirlari.dart';

import 'bagimsiz_hesap.dart';
import 'ortak.dart';

/// Testin kendi defteri. Uygulamanın hesap kodunu kullanmaz.
class _Vardiya {
  _Vardiya(this.id, this.gun);

  final int id;
  final DateTime gun;
  int bozuk = 0;

  /// Eski sürümde yapılmış, hâlâ geçerli sayım.
  int? sayim;
  final fisler = <int, (int kart, int kurus)>{};
  final nakitler = <int, int>{};
  final teslimler = <int, int>{};

  static int _topla(Iterable<int> t) {
    var s = 0;
    for (final k in t) {
      s += k;
    }
    return s;
  }

  int get kart => _topla([for (final (_, k) in fisler.values) k]);
  int get nakit => _topla(nakitler.values);
  int get teslim => _topla(teslimler.values);

  /// Sayım varsa ona göre. Yoksa girilen satışlar; kasaya satıştan (ve bozuk
  /// paradan) fazlası verildiyse en az o kadar satış olmuştur.
  int get net {
    if (sayim case final s?) return s + teslim - bozuk;
    return nakit >= teslim - bozuk ? nakit : teslim - bozuk;
  }

  int get tahsilat => kart + net;
}

void main() {
  late Depo depo;

  Future<void> degistir(Random r, _Vardiya v, DateTime saat) async {
    final kurus = rastgeleTutar(r);
    final d = (await depo.detay(v.id))!;
    switch (r.nextInt(9)) {
      case < 3:
        final kart = 1 + r.nextInt(3);
        final f = await depo.fisEkle(
          vardiyaId: v.id,
          kartId: kart,
          tutarKurus: kurus,
          saat: saat,
        );
        v.fisler[f.id] = (kart, kurus);
      case 3 when d.fisler.isNotEmpty:
        final f = d.fisler[r.nextInt(d.fisler.length)];
        final kart = 1 + r.nextInt(3);
        await depo.fisGuncelle(f, kartId: kart, tutarKurus: kurus);
        v.fisler[f.id] = (kart, kurus);
      case 4 when d.fisler.isNotEmpty:
        final f = d.fisler[r.nextInt(d.fisler.length)];
        await depo.fisSil(f);
        v.fisler.remove(f.id);
      case final secim:
        final giris = r.nextInt(3) > 0;
        final kayitlar = giris ? d.nakitGirisleri : d.teslimler;
        final defter = giris ? v.nakitler : v.teslimler;
        // Nakit değişince eski sayımın hükmü kalmaz.
        v.sayim = null;
        if (secim < 7 || kayitlar.isEmpty) {
          await depo.nakitEkle(
            giris ? NakitTuru.giris : NakitTuru.teslim,
            vardiyaId: v.id,
            tutarKurus: kurus,
            saat: saat,
          );
          final yeni = (await depo.detay(v.id))!;
          final k = (giris ? yeni.nakitGirisleri : yeni.teslimler).last;
          defter[k.id] = kurus;
          break;
        }
        final k = kayitlar[r.nextInt(kayitlar.length)];
        if (secim == 7) {
          await depo.nakitGuncelle(k, tutarKurus: kurus);
          defter[k.id] = kurus;
        } else {
          await depo.nakitSil(k);
          defter.remove(k.id);
        }
    }
  }

  Future<void> karsilastir(_Vardiya v, String neden) async {
    final h = vardiyaHesapla((await depo.detay(v.id))!);
    expect(h.kartToplamKurus, v.kart, reason: neden);
    expect(h.fisAdedi, v.fisler.length, reason: neden);
    expect(h.alinanNakit.kurus, v.nakit, reason: neden);
    expect(h.teslimKurus, v.teslim, reason: neden);
    expect(h.netNakitKurus, v.net, reason: neden);
    expect(h.tahsilatKurus, v.tahsilat, reason: neden);
    // Yeni sürümdeki olağan vardiya: net nakit, girilen satışların kendisidir.
    if (v.bozuk == 0 && v.sayim == null && v.teslim <= v.nakit) {
      expect(h.netNakitKurus, v.nakit, reason: neden);
    }
  }

  for (var grup = 1; grup <= 4; grup++) {
    test(
      'rastgele 300 vardiya: kapat, yeniden aç, düzelt, sil ($grup)',
      () async {
        depo = await bellekDeposu();
        addTearDown(() => depo.db.close());
        await depo.kartlariEkle(
          kartlariHazirla([for (final a in 'ABC'.split('')) HazirKart(a)]),
        );
        final r = Random(grup);
        final hepsi = <_Vardiya>[];
        var fazlaTeslim = 0, eskiSayimli = 0, silinen = 0, yenidenAcilan = 0;
        for (var i = 0; i < 300; i++) {
          final gun = DateTime(2026, 1 + r.nextInt(12), 1 + r.nextInt(28), 22);
          final neden = 'grup $grup, vardiya $i';
          // Beşte biri eski sürümde bozuk parayla açılmış vardiyadır.
          final bozuk = r.nextInt(5) == 0 ? rastgeleTutar(r) : 0;
          final id = await depo.vardiyaBaslat(
            zaman: gun,
            baslangicBozukKurus: bozuk,
          );
          final v = _Vardiya(id, gun)..bozuk = bozuk;
          for (var n = r.nextInt(16); n > 0; n--) {
            await degistir(r, v, gun);
          }
          if (r.nextInt(8) == 0) {
            v.sayim = rastgeleTutar(r);
            await depo.sayimToplamiKaydet(id, v.sayim!);
            if (r.nextBool()) await degistir(r, v, gun);
          }
          await depo.vardiyaKapat(id, gun);
          await karsilastir(v, neden);
          for (var tur = r.nextInt(3); tur > 0; tur--) {
            // Kapanışta yazılan kalan, nakit değişmedikçe aynı neti verir.
            await depo.vardiyaYenidenAc(id);
            for (var n = r.nextInt(4); n > 0; n--) {
              await degistir(r, v, gun);
            }
            await depo.vardiyaKapat(id, gun);
            await karsilastir(v, '$neden, yeniden açılınca');
            yenidenAcilan++;
          }
          if (v.teslim - v.bozuk > v.nakit) fazlaTeslim++;
          if (v.sayim != null) eskiSayimli++;
          hepsi.add(v);
          if (r.nextInt(10) == 0) {
            final giden = hepsi.removeAt(r.nextInt(hepsi.length));
            await depo.vardiyaSil(giden.id);
            expect(await depo.detay(giden.id), isNull);
            silinen++;
          }
        }
        // Silmeler ve sonraki vardiyalar kalanları bozmamış olmalı.
        for (final v in hepsi) {
          await karsilastir(v, 'grup $grup, sonda');
        }
        for (var ay = 1; ay <= 12; ay++) {
          final o = aylikOzetHesapla(
            await depo.ayinVardiyalari(DateTime(2026, ay)),
          );
          final beklenen = [
            for (final v in hepsi)
              if (v.gun.month == ay) v,
          ];
          final neden = 'grup $grup, ay $ay';
          expect(o.vardiyaSayisi, beklenen.length, reason: neden);
          var kart = 0, net = 0;
          final kartlar = <int, (int, int)>{};
          for (final v in beklenen) {
            kart += v.kart;
            net += v.net;
            for (final (k, kurus) in v.fisler.values) {
              final (adet, toplam) = kartlar[k] ?? (0, 0);
              kartlar[k] = (adet + 1, toplam + kurus);
            }
          }
          expect(o.kartToplamKurus, kart, reason: neden);
          expect(o.nakitKurus, net, reason: neden);
          expect(o.tahsilatKurus, kart + net, reason: neden);
          expect(
            {
              for (final e in o.kartlar.entries)
                e.key: (e.value.adet, e.value.kurus),
            },
            kartlar,
            reason: neden,
          );
        }
        // Zor durumlar gerçekten denenmiş olmalı.
        expect(fazlaTeslim, greaterThan(10));
        expect(eskiSayimli, greaterThan(5));
        expect(silinen, greaterThan(10));
        expect(yenidenAcilan, greaterThan(100));
      },
    );
  }

  testWidgets('rastgele 25 vardiya: bütün ekranlar bağımsız hesapla aynı', (
    tester,
  ) async {
    // Uzun ekran: listelerin tamamı kaydırmadan görünür.
    tester.view.physicalSize = const Size(800, 8000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    late DefterProvider defter;
    late TemaProvider tema;
    var saat = DateTime(2026, 12, 1, 8);
    await tester.runAsync(() async {
      depo = await bellekDeposu();
      await depo.kartlariEkle(
        kartlariHazirla(const [HazirKart('Akbank'), HazirKart('Paro')]),
      );
      defter = DefterProvider(depo, simdi: () => saat);
      await defter.yenile();
      tema = TemaProvider(depo);
      await tema.yukle();
    });
    addTearDown(() => depo.db.close());
    await tester.pumpWidget(
      VardiyaDefteriUygulamasi(defter: defter, tema: tema),
    );
    await tester.pumpAndSettle();
    Future<void> dokun(Finder hedef) async {
      await tester.tap(hedef);
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pumpAndSettle();
      }
    }

    String satir(String ad) => tester
        .widget<Text>(
          find
              .descendant(
                of: find.byWidgetPredicate(
                  (w) => w is TutarSatiri && w.ad == ad,
                ),
                matching: find.byType(Text),
              )
              .last,
        )
        .data!;

    String? paylasilan;
    const kanal = MethodChannel('dev.fluttercommunity.plus/share');
    final haberci = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(kanal, (cagri) async {
        paylasilan = (cagri.arguments as Map)['text'] as String;
        return '';
      });
    addTearDown(() => haberci.setMockMethodCallHandler(kanal, null));

    final r = Random(7);
    var ayKart = 0, ayNet = 0;
    for (var gun = 1; gun <= 25; gun++) {
      saat = DateTime(2026, 12, gun, 8);
      var kart = 0, nakit = 0, teslim = 0;
      await dokun(find.text('Vardiya Başlat'));
      await tester.runAsync(() async {
        for (var n = r.nextInt(8); n > 0; n--) {
          final k = rastgeleTutar(r);
          kart += k;
          await defter.fisEkle(1 + r.nextInt(2), k);
        }
        for (var n = r.nextInt(6); n > 0; n--) {
          final k = rastgeleTutar(r);
          nakit += k;
          await defter.nakitEkle(NakitTuru.giris, k);
        }
        if (r.nextInt(3) > 0) {
          teslim = gun % 8 == 0
              ? nakit + 1 + r.nextInt(100000)
              : nakit == 0
              ? 0
              : 1 + r.nextInt(min(nakit, 1 << 31));
          if (teslim > 0) await defter.nakitEkle(NakitTuru.teslim, teslim);
        }
      });
      await tester.pumpAndSettle();
      final net = max(nakit, teslim);
      ayKart += kart;
      ayNet += net;
      final neden = 'gün $gun kart=$kart nakit=$nakit teslim=$teslim';
      await dokun(find.text('Özet'));
      expect(
        tester.widget<Text>(find.byKey(const Key('genelToplam'))).data,
        tlYaz(kart),
        reason: neden,
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('nakitToplami'))).data,
        tlYaz(nakit),
        reason: neden,
      );
      if (nakit > 0 && teslim <= nakit) {
        expect(
          find.text('Elinde olmalı: ${tlYaz(nakit - teslim)}'),
          findsOneWidget,
          reason: neden,
        );
      }
      saat = DateTime(2026, 12, gun, 16);
      await dokun(find.text('Vardiyayı Kapat'));
      await dokun(find.widgetWithText(FilledButton, 'Vardiyayı Kapat').last);

      expect(satir('Kart fişleri'), tlYaz(kart), reason: neden);
      expect(satir('Net nakit'), tlYaz(net), reason: neden);
      expect(satir('Toplam tahsilat'), tlYaz(kart + net), reason: neden);
      expect(
        find.text(eksikNakitYazisi),
        teslim > nakit ? findsOneWidget : findsNothing,
        reason: neden,
      );
      await dokun(find.text('Özeti Paylaş'));
      final metin = paylasilan!.split('\n');
      expect(metin, contains('Ara teslim: ${tlYaz(teslim)}'));
      expect(metin, contains('Net nakit: ${tlYaz(net)}'));
      expect(metin, contains('Toplam tahsilat: ${tlYaz(kart + net)}'));

      await dokun(find.byType(BackButton));
      expect(
        find.text('Tahsilat: ${tlYaz(kart + net)}'),
        findsWidgets,
        reason: neden,
      );
    }
    await dokun(find.byTooltip('Geçmiş'));
    await dokun(find.text('Aylık Özet'));
    expect(find.text('25 kapalı vardiya'), findsOneWidget);
    expect(satir('Kart toplamı'), tlYaz(ayKart));
    expect(satir('Net nakit'), tlYaz(ayNet));
    expect(satir('Toplam tahsilat'), tlYaz(ayKart + ayNet));
  });
}
