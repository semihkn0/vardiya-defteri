import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vardiya_defteri/main.dart';
import 'package:vardiya_defteri/models/hazir_kartlar.dart';
import 'package:vardiya_defteri/models/nakit.dart';
import 'package:vardiya_defteri/providers/defter_provider.dart';
import 'package:vardiya_defteri/providers/tema_provider.dart';
import 'package:vardiya_defteri/widgets/ozet_satirlari.dart';

import 'ortak.dart';

/// Aynı vardiyanın bütün ekranlarda ve paylaşım metninde aynı görünmesi.
/// Beklenen yazılar elle hesaplanıp sabit yazılmıştır.
void main() {
  late DefterProvider defter;

  Future<void> ac(WidgetTester tester) async {
    // Uzun ekran: listelerin tamamı kaydırmadan görünür.
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    late TemaProvider tema;
    await tester.runAsync(() async {
      final depo = await bellekDeposu();
      addTearDown(depo.db.close);
      await depo.kartlariEkle(
        kartlariHazirla(const [HazirKart('Akbank'), HazirKart('Paro')]),
      );
      defter = DefterProvider(depo, simdi: () => DateTime(2026, 12, 23, 22));
      await defter.yenile();
      tema = TemaProvider(depo);
      await tema.yukle();
    });
    await tester.pumpWidget(
      VardiyaDefteriUygulamasi(defter: defter, tema: tema),
    );
    await tester.pumpAndSettle();
  }

  Future<void> bekle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pumpAndSettle();
    }
  }

  Future<void> dokun(WidgetTester tester, Finder hedef) async {
    await tester.ensureVisible(hedef);
    await tester.pumpAndSettle();
    await tester.tap(hedef);
    await bekle(tester);
  }

  /// [ad] satırının sağında yazan tutar.
  String satir(WidgetTester tester, String ad) => tester
      .widget<Text>(
        find
            .descendant(
              of: find.byWidgetPredicate((w) => w is TutarSatiri && w.ad == ad),
              matching: find.byType(Text),
            )
            .last,
      )
      .data!;

  void dokum(WidgetTester tester, String pompa, String sonuc) {
    expect(satir(tester, 'Sayılan nakit'), '1.600,00 TL');
    expect(satir(tester, '+ Ara teslimler'), '2.000,00 TL');
    expect(satir(tester, '− Başlangıç bozuk para'), '500,00 TL');
    expect(satir(tester, 'Net nakit'), '3.100,00 TL');
    expect(satir(tester, '+ Kart fişleri'), '1.750,25 TL');
    expect(satir(tester, 'Toplam tahsilat'), '4.850,25 TL');
    expect(satir(tester, 'Pompa satışı'), pompa);
    expect(find.text(sonuc), findsOneWidget);
  }

  // kart 1000,50+499,50+250,25=1750,25; nakit satış 3000+100=3100
  // elde olması gereken 500+3100-2000=1600; net 1600+2000-500=3100
  // tahsilat 3100+1750,25=4850,25
  for (final (pompa, pompaYazisi, sonuc, acik, fazla, net) in [
    // 4850,25-5000=-149,75
    (5000_00, '5.000,00 TL', '149,75 TL AÇIK', '149,75', '0,00', '149,75'),
    // 4850,25-4800,20=50,05
    (4800_20, '4.800,20 TL', '50,05 TL FAZLA', '0,00', '50,05', '50,05'),
    (4850_25, '4.850,25 TL', 'TAM', '0,00', '0,00', '0,00'),
    (null, '–', 'Pompa satışı girilmedi', '0,00', '0,00', '0,00'),
  ]) {
    testWidgets('bütün ekranlar aynı tutarı gösterir: $sonuc', (tester) async {
      await ac(tester);
      await tester.runAsync(() async {
        await defter.vardiyaBaslat(500_00);
        await defter.fisEkle(1, 1000_50);
        await defter.fisEkle(1, 499_50);
        await defter.fisEkle(2, 250_25);
        await defter.nakitEkle(NakitTuru.giris, 3000_00);
        await defter.nakitEkle(NakitTuru.giris, 100_00);
        await defter.nakitEkle(NakitTuru.teslim, 2000_00);
        await defter.pompaSatisiKaydet(pompa);
      });
      await tester.pumpAndSettle();
      String metin(String k) => tester.widget<Text>(find.byKey(Key(k))).data!;

      // Ana sayfa ve Özet
      expect(metin('kartToplami'), '3 fiş · 1.750,25 TL');
      await dokun(tester, find.text('Özet'));
      expect(find.text('Kart toplamı · 3 fiş'), findsOneWidget);
      expect(metin('genelToplam'), '1.750,25 TL');
      expect(find.text('1.500,00 TL'), findsOneWidget);
      expect(find.text('250,25 TL'), findsOneWidget);
      expect(metin('nakitToplami'), '3.100,00 TL');
      expect(find.text('Kasaya teslim: 2.000,00 TL'), findsOneWidget);

      // Kapatma adımları ve sonuç ekranı
      await dokun(tester, find.text('Vardiyayı Kapat'));
      expect(satir(tester, 'Kart toplamı (3 fiş)'), '1.750,25 TL');
      await dokun(tester, find.text('İleri'));
      await dokun(tester, find.text('Devam et'));
      expect(metin('nakitSorusu'), '1.600,00 TL');
      await dokun(tester, find.text('Evet, tutuyor'));
      await dokun(tester, find.byType(FilledButton).last);
      expect(find.textContaining('4/4'), findsOneWidget);
      dokum(tester, pompaYazisi, sonuc);

      // Vardiya detayı
      await dokun(tester, find.text('Vardiyayı Kapat'));
      await dokun(
        tester,
        find.widgetWithText(FilledButton, 'Vardiyayı Kapat').last,
      );
      expect(find.text('Vardiya Detayı'), findsOneWidget);
      dokum(tester, pompaYazisi, sonuc);
      expect(find.text('2 fiş · 1.500,00 TL'), findsOneWidget);
      expect(find.text('1 fiş · 250,25 TL'), findsOneWidget);

      // Paylaşılan metin, Android'e gönderildiği haliyle
      String? paylasilan;
      const kanal = MethodChannel('dev.fluttercommunity.plus/share');
      final haberci = tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(kanal, (cagri) async {
          paylasilan = (cagri.arguments as Map)['text'] as String;
          return '';
        });
      addTearDown(() => haberci.setMockMethodCallHandler(kanal, null));
      await dokun(tester, find.text('Özeti Paylaş'));
      expect(paylasilan!.split('\n').skip(2).join('\n'), '''

KARTLAR
Akbank: 2 fiş, 1.500,00 TL
Paro: 1 fiş, 250,25 TL
Kart toplamı: 3 fiş, 1.750,25 TL

NAKİT
Alınan nakit: 2 satış, 3.100,00 TL
Sayılan nakit: 1.600,00 TL
Ara teslim: 2.000,00 TL
Başlangıç bozuk para: 500,00 TL
Net nakit: 3.100,00 TL

Toplam tahsilat: 4.850,25 TL
${pompa == null ? '' : 'Pompa satışı: $pompaYazisi\n'}SONUÇ: $sonuc''');

      // Geçmiş ve aylık özet
      await dokun(tester, find.byType(BackButton));
      await dokun(tester, find.byTooltip('Geçmiş'));
      expect(find.text('Tahsilat: 4.850,25 TL'), findsOneWidget);
      expect(find.text(sonuc), findsOneWidget);
      await dokun(tester, find.text('Aylık Özet'));
      expect(find.text('1 kapalı vardiya'), findsOneWidget);
      expect(satir(tester, 'Akbank (2 fiş)'), '1.500,00 TL');
      expect(satir(tester, 'Paro (1 fiş)'), '250,25 TL');
      expect(satir(tester, 'Kart toplamı'), '1.750,25 TL');
      expect(satir(tester, 'Net nakit'), '3.100,00 TL');
      expect(satir(tester, 'Toplam tahsilat'), '4.850,25 TL');
      expect(satir(tester, 'Toplam açık'), '$acik TL');
      expect(satir(tester, 'Toplam fazla'), '$fazla TL');
      final netAdi = sonuc.endsWith('AÇIK')
          ? 'Net açık'
          : sonuc.endsWith('FAZLA')
          ? 'Net fazla'
          : 'Net fark';
      expect(satir(tester, netAdi), '$net TL');
      expect(
        find.textContaining('Pompa satışı girilmeyen 1 vardiya'),
        pompa == null ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('her banknot ve madeni para düğmesi kendi değerini ekler', (
    tester,
  ) async {
    await ac(tester);
    await tester.runAsync(() => defter.vardiyaBaslat(0));
    await tester.pumpAndSettle();
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.text('Vardiyayı Kapat'));
    await dokun(tester, find.text('İleri'));
    for (final (dugme, toplam) in [
      ('200 TL banknot', '200,00 TL'),
      ('100 TL banknot', '300,00 TL'),
      ('50 TL banknot', '350,00 TL'),
      ('20 TL banknot', '370,00 TL'),
      ('10 TL banknot', '380,00 TL'),
      ('5 TL banknot', '385,00 TL'),
      ('5 TL madeni', '390,00 TL'),
      ('1 TL madeni', '391,00 TL'),
      ('50 kr madeni', '391,50 TL'),
      ('25 kr madeni', '391,75 TL'),
    ]) {
      await dokun(tester, find.byTooltip('$dugme artır'));
      expect(satir(tester, 'Sayılan nakit'), toplam, reason: dugme);
    }
  });

  testWidgets('eski adetlere dönülünce ekran onaysız ilerlemez', (
    tester,
  ) async {
    await ac(tester);
    await tester.runAsync(() async {
      await defter.vardiyaBaslat(0);
      await defter.nakitEkle(NakitTuru.giris, 5000_00);
      // 25 x 200 = 5.000 sayıldı, sonra 2.000 teslim edildi.
      await defter.sayimAdediKaydet(paraBirimleri[0], 25);
      await defter.nakitEkle(NakitTuru.teslim, 2000_00);
    });
    await tester.pumpAndSettle();
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.text('Vardiyayı Kapat'));
    await dokun(tester, find.text('İleri'));
    await dokun(tester, find.text('Evet, tutuyor')); // 3.000 TL
    await dokun(tester, find.byType(BackButton));
    await dokun(tester, find.text('Hayır, sayacağım'));
    await dokun(tester, find.text('Adetle say'));
    expect(defter.acik!.adet(paraBirimleri[0]), 25);
    await dokun(tester, find.text('İleri'));
    expect(
      find.text('Nakiti yeniden onayla'),
      findsOneWidget,
      reason: 'teslimden önceki 5.000 TL sayımla ilerledi',
    );
  });
}
