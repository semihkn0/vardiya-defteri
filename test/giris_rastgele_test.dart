import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vardiya_defteri/main.dart';
import 'package:vardiya_defteri/data/depo.dart';
import 'package:vardiya_defteri/models/fis.dart';
import 'package:vardiya_defteri/models/hazir_kartlar.dart';
import 'package:vardiya_defteri/models/nakit.dart';
import 'package:vardiya_defteri/providers/defter_provider.dart';
import 'package:vardiya_defteri/providers/tema_provider.dart';

import 'bagimsiz_hesap.dart';
import 'karsilastirma.dart';
import 'ortak.dart';

/// Testin kendi defteri: ekranda yapılan her işlem buraya da elle yazılır.
class _Kayit {
  _Kayit(this.hedef, this.kurus, this.saat, this.id);

  /// 1..3 kart, 0 nakit.
  int hedef;
  int kurus;
  final DateTime saat;
  final int id;
}

/// Telefondaki gibi diske yazması zaman alan defter.
class _YavasDefter extends DefterProvider {
  _YavasDefter(super.depo, {super.simdi});

  Completer<void>? disk;

  @override
  Future<Fis> fisEkle(int kartId, int tutarKurus, {String? not}) async {
    await disk?.future;
    return super.fisEkle(kartId, tutarKurus, not: not);
  }
}

void main() {
  const adlar = ['Nakit', 'Akbank', 'Halkbank', 'Paro'];
  late _YavasDefter defter;
  late DateTime saat;

  Future<void> ac(WidgetTester tester, int bozuk) async {
    tester.view.physicalSize = const Size(822, 1846);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    saat = DateTime(2026, 12, 23, 22);
    late TemaProvider tema;
    await tester.runAsync(() async {
      final depo = await bellekDeposu();
      addTearDown(depo.db.close);
      await depo.kartlariEkle(
        kartlariHazirla([for (final ad in adlar.skip(1)) HazirKart(ad)]),
      );
      defter = _YavasDefter(depo, simdi: () => saat);
      await defter.yenile();
      await defter.vardiyaBaslat(bozuk);
      tema = TemaProvider(depo);
      await tema.yukle();
    });
    await tester.pumpWidget(
      VardiyaDefteriUygulamasi(defter: defter, tema: tema),
    );
    await tester.pumpAndSettle();
  }

  Future<void> bekle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 3)),
      );
      await tester.pumpAndSettle();
    }
  }

  Future<void> dokun(WidgetTester tester, Finder hedef) async {
    await tester.tap(hedef);
    await bekle(tester);
  }

  Future<void> yaz(WidgetTester tester, String tuslar) async {
    for (final tus in tuslar.split('')) {
      await tester.tap(find.widgetWithText(InkWell, tus));
      await tester.pump();
    }
  }

  String metin(WidgetTester tester, String anahtar) =>
      tester.widget<Text>(find.byKey(Key(anahtar))).data!;

  testWidgets('kayıt sürerken yazılan yeni tutarın rakamı kaybolmaz', (
    tester,
  ) async {
    await ac(tester, 0);
    final disk = defter.disk = Completer<void>();
    await yaz(tester, '500');
    await tester.tap(find.text('Akbank'));
    await tester.pump();
    // Kayıt daha bitmeden yeni tutara başlanır.
    await yaz(tester, '15');
    disk.complete();
    await bekle(tester);
    await yaz(tester, '00');
    expect(defter.acik!.fisler.single.tutarKurus, 500_00);
    expect(metin(tester, 'giris'), '1.500 TL');
    await dokun(tester, find.text('Paro'));
    expect(defter.hesap!.kartToplamKurus, 2000_00);
  });

  testWidgets('kayıt başarısız olursa tutar kutuya geri gelir', (tester) async {
    await ac(tester, 0);
    final disk = defter.disk = Completer<void>();
    await yaz(tester, '500');
    await tester.tap(find.text('Akbank'));
    await tester.pump();
    disk.completeError(const DefterHatasi('Disk dolu.'));
    await bekle(tester);
    expect(find.text('Disk dolu.'), findsOneWidget);
    await dokun(tester, find.text('Tamam'));
    expect(metin(tester, 'giris'), '500 TL');
    expect(defter.acik!.fisler, isEmpty);
  });

  for (var tohum = 1; tohum <= 6; tohum++) {
    testWidgets('rastgele 60 işlem bağımsız hesapla tutar ($tohum)', (
      tester,
    ) async {
      final r = Random(tohum);
      final bozuk = r.nextInt(100000);
      await ac(tester, bozuk);
      final kayitlar = <_Kayit>[];
      final teslimler = <int>[];
      DateTime? sonTeslim;
      final yapilanlar = <String>[];
      _Kayit? son;
      var kutu = 0;

      Future<void> tutarYaz() async {
        while (metin(tester, 'giris') != '0 TL') {
          if (metin(tester, 'giris') == 'Önce tutarı yaz') break;
          await tester.tap(find.byIcon(Icons.backspace_outlined));
          await tester.pump();
        }
        if (r.nextInt(3) == 0) {
          final (yazi, kurus) = const [
            ('500', 500_00),
            ('1.000', 1000_00),
            ('1.500', 1500_00),
            ('2.000', 2000_00),
          ][r.nextInt(4)];
          await tester.tap(find.text(yazi));
          await tester.pump();
          kutu = kurus;
          return;
        }
        final lira = 1 + r.nextInt(r.nextInt(5) == 0 ? 30000 : 3000);
        final kurus = r.nextInt(3) == 0 ? r.nextInt(100) : 0;
        await yaz(
          tester,
          kurus == 0 ? '$lira' : '$lira,${kurus.toString().padLeft(2, '0')}',
        );
        kutu = lira * 100 + kurus;
      }

      Future<void> kaydet(int hedef) async {
        final kurus = kutu;
        final tuhaf = kurus < 50_00 || kurus >= 10000_00;
        // Ara sıra aynı düğmeye peş peşe iki kez basılır.
        await tester.tap(find.text(adlar[hedef]));
        if (r.nextInt(3) == 0) await tester.tap(find.text(adlar[hedef]));
        await bekle(tester);
        expect(
          find.text('Evet, ekle').evaluate().isNotEmpty,
          kurus > 0 && tuhaf,
          reason: '$yapilanlar',
        );
        if (kurus == 0) return;
        if (tuhaf) {
          final evet = r.nextInt(3) > 0;
          await dokun(tester, find.text(evet ? 'Evet, ekle' : 'Hayır'));
          if (!evet) return;
        }
        final idler = hedef == 0
            ? defter.acik!.nakitGirisleri.map((n) => n.id)
            : defter.acik!.fisler.map((f) => f.id);
        son = _Kayit(hedef, kurus, saat, idler.reduce(max));
        // Uyarı kaydı durdurmaz; sayısı geriye doğru elle sayılır.
        var kacinci = 1;
        var sonraki = saat;
        for (final k in kayitlar.reversed) {
          if (k.hedef != hedef || k.kurus != kurus) continue;
          if (sonraki.difference(k.saat).inSeconds > 30) break;
          kacinci++;
          sonraki = k.saat;
        }
        kayitlar.add(son!);
        final uyari = find.byKey(const Key('tekrar'));
        expect(uyari, kacinci > 1 ? findsOneWidget : findsNothing);
        if (kacinci > 1) {
          expect(
            tester.widget<Text>(uyari).data,
            'Aynısından $kacinci. ${hedef == 0 ? 'satış' : 'fiş'}',
          );
        }
        kutu = 0;
      }

      for (var adim = 0; adim < 60; adim++) {
        saat = saat.add(Duration(seconds: r.nextInt(90)));
        final secim = r.nextInt(12);
        yapilanlar.add('$secim');
        switch (secim) {
          case < 7:
            await tutarYaz();
            await kaydet(r.nextInt(4));
          case 7:
            // Kutu ne durumdaysa öyle basılır.
            await kaydet(r.nextInt(4));
          case 8 || 9:
            final varMi = son != null && kayitlar.contains(son);
            expect(find.text('Geri Al').evaluate().isNotEmpty, varMi);
            if (!varMi) break;
            await dokun(tester, find.text('Geri Al'));
            kayitlar.remove(son);
            if (kutu == 0) kutu = son!.kurus;
            son = null;
          case 10:
            await dokun(tester, find.text('Özet'));
            await dokun(tester, find.text('Kasaya Teslim'));
            await yaz(tester, '750');
            await dokun(tester, find.text('Teslimi Kaydet'));
            final tekrar =
                sonTeslim != null &&
                saat.difference(sonTeslim) <= const Duration(minutes: 2);
            expect(find.text('Evet, ekle').evaluate().isNotEmpty, tekrar);
            if (tekrar) await dokun(tester, find.text('Evet, ekle'));
            final nakitler = kayitlar.where((k) => k.hedef == 0);
            final elde =
                bozuk +
                nakitler.fold(0, (t, k) => t + k.kurus) -
                teslimler.fold(0, (t, k) => t + k);
            final fazla = elde < 750_00;
            expect(
              find.text('Evet, kaydet').evaluate().isNotEmpty,
              fazla,
              reason: '$yapilanlar',
            );
            if (fazla) await dokun(tester, find.text('Evet, kaydet'));
            teslimler.add(750_00);
            sonTeslim = saat;
            expect(
              metin(tester, 'genelToplam'),
              tlYaz(defter.hesap!.kartToplamKurus),
            );
            await dokun(tester, find.byType(BackButton));
          case 11:
            // Listeden düzeltme ya da silme.
            final fisler = kayitlar.where((k) => k.hedef > 0).toList();
            if (fisler.isEmpty) break;
            final k = fisler[r.nextInt(fisler.length)];
            final fis = defter.acik!.fisler.firstWhere((f) => f.id == k.id);
            if (r.nextBool()) {
              await tester.runAsync(() => defter.fisSil(fis));
              kayitlar.remove(k);
            } else {
              k
                ..hedef = 1 + r.nextInt(3)
                ..kurus = 100_00 + r.nextInt(100000);
              await tester.runAsync(
                () => defter.fisGuncelle(
                  fis,
                  kartId: k.hedef,
                  tutarKurus: k.kurus,
                ),
              );
            }
            await tester.pumpAndSettle();
        }

        final girdi = Girdi(
          bozuk: bozuk,
          fisler: [
            for (final k in kayitlar)
              if (k.hedef > 0) (k.hedef, k.kurus),
          ],
          nakitler: [
            for (final k in kayitlar)
              if (k.hedef == 0) k.kurus,
          ],
          teslimler: teslimler,
        );
        final neden = 'tohum $tohum, işlemler $yapilanlar';
        karsilastir(defter.acik!, girdi, neden);
        final beklenen = elleHesapla(girdi);
        expect(
          metin(tester, 'kartToplami'),
          '${girdi.fisler.length} fiş · ${tlYaz(beklenen.kartToplam)}',
          reason: neden,
        );
        expect(
          metin(tester, 'nakitSatisi'),
          '${girdi.nakitler.length} satış · ${tlYaz(beklenen.nakitSatis)}',
          reason: neden,
        );
        if (son != null && kayitlar.contains(son)) {
          expect(
            metin(tester, 'sonKayit'),
            '✓ ${adlar[son!.hedef]} · ${tlYaz(son!.kurus)}',
            reason: neden,
          );
        }
      }
      expect(kayitlar.length, greaterThan(10));
      expect(
        defter.acik!.fisler.length + defter.acik!.nakitGirisleri.length,
        kayitlar.length,
      );
      expect(
        defter.acik!.teslimler.every((t) => t.tur == NakitTuru.teslim),
        isTrue,
      );
    });
  }
}
