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
import 'package:vardiya_defteri/widgets/tema.dart';

import 'ortak.dart';

void main() {
  late Depo depo;
  late DefterProvider defter;
  late TemaProvider tema;
  late DateTime saat;

  Future<void> ac(WidgetTester tester, {bool kartli = true}) async {
    // Küçük bir telefon: 360 x 640.
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    saat = DateTime(2026, 12, 23, 22);
    await tester.runAsync(() async {
      depo = await bellekDeposu();
      if (kartli) {
        await depo.kartlariEkle(
          kartlariHazirla(const [HazirKart('Akbank'), HazirKart('Paro')]),
        );
      }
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
  }

  /// Dokunur, veritabanı yazımının bitmesini ve ekranın tazelenmesini bekler.
  Future<void> dokun(WidgetTester tester, Finder hedef) async {
    if (hedef.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        hedef,
        150,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
    }
    await tester.ensureVisible(hedef);
    await tester.pumpAndSettle();
    await tester.tap(hedef);
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pumpAndSettle();
    }
  }

  Future<void> yaz(WidgetTester tester, String tuslar) async {
    for (final tus in tuslar.split('')) {
      await tester.tap(find.widgetWithText(InkWell, tus).last);
      await tester.pump();
    }
  }

  String metin(WidgetTester tester, String anahtar) =>
      tester.widget<Text>(find.byKey(Key(anahtar))).data!;

  testWidgets('ilk açılışta seçilen kartlar ana ekrana gelir', (tester) async {
    await ac(tester, kartli: false);
    expect(find.text('Hangilerini kullanıyorsun?'), findsOneWidget);
    expect(find.text('Sık kullanılanlar'), findsNothing);
    expect(find.text('Yaygın bankalar'), findsOneWidget);
    expect(find.text('8 kartla başla'), findsOneWidget);
    // Seçim değişince kutucuklar büyüyüp küçülmez, düzen kaymaz.
    List<Size> boylar() => [
      for (final k in hazirKartGruplari['Yaygın bankalar']!)
        tester.getSize(find.widgetWithText(FilterChip, k.ad)),
    ];
    final once = boylar();
    await dokun(tester, find.text('Akbank'));
    expect(boylar(), once);
    await dokun(tester, find.text('7 kartla başla'));
    expect(find.text('Vardiya Başlat'), findsOneWidget);
    expect(
      [for (final k in defter.kartlar) k.ad],
      [
        'Garanti BBVA',
        'Halkbank',
        'İş Bankası',
        'VakıfBank',
        'Yapı Kredi',
        'Ziraat Bankası',
        'Paro',
      ],
    );
  });

  testWidgets('başlat, fiş gir, tekrar uyarısı, geri al', (tester) async {
    await ac(tester);
    // Vardiya yokken yalnızca başlatma, Geçmiş ve Ayarlar vardır.
    expect(find.byType(IconButton), findsNWidgets(2));
    expect(find.byTooltip('Geçmiş'), findsOneWidget);
    expect(find.byTooltip('Ayarlar'), findsOneWidget);
    await dokun(tester, find.text('Vardiya Başlat'));
    await dokun(tester, find.text('Vardiyayı Başlat'));
    expect(defter.acik!.vardiya.baslangicBozukKurus, 0);
    expect(metin(tester, 'kartToplami'), '0 fiş · 0,00 TL');

    await yaz(tester, '1250,5');
    expect(metin(tester, 'giris'), '1.250,5 TL');
    await dokun(tester, find.text('Akbank'));
    expect(metin(tester, 'giris'), '0 TL');
    expect(metin(tester, 'kartToplami'), '1 fiş · 1.250,50 TL');
    expect(metin(tester, 'sonKayit'), '✓ Akbank · 1.250,50 TL');

    // Aynı tutar 20 saniye sonra: uyarır, "Hayır" eklemez, "Evet" ekler.
    saat = saat.add(const Duration(seconds: 20));
    final uyari = find.textContaining('Bunu az önce girdin');
    await yaz(tester, '1250,5');
    await dokun(tester, find.text('Akbank'));
    expect(uyari, findsOneWidget);
    await dokun(tester, find.text('Hayır'));
    expect(defter.acik!.fisler, hasLength(1));
    await dokun(tester, find.text('Akbank'));
    await dokun(tester, find.text('Evet, ekle'));
    expect(defter.acik!.fisler, hasLength(2));

    // Geri Al yalnızca son fişi siler, sonra düğme kaybolur.
    await dokun(tester, find.text('Geri Al'));
    expect(defter.acik!.fisler, hasLength(1));
    expect(find.text('Geri Al'), findsNothing);
    expect(metin(tester, 'sonKayit'), '1.250,50 TL geri alındı');

    // 30 saniye geçince uyarı çıkmaz.
    saat = saat.add(const Duration(seconds: 40));
    await dokun(tester, find.text('Akbank'));
    expect(uyari, findsNothing);
    expect(metin(tester, 'kartToplami'), '2 fiş · 2.501,00 TL');
    // Üstteki satır düğme değildir; Özet yalnızca kendi düğmesiyle açılır.
    await dokun(tester, find.byKey(const Key('kartToplami')));
    expect(find.byKey(const Key('genelToplam')), findsNothing);
    await dokun(tester, find.text('Özet'));
    expect(metin(tester, 'genelToplam'), '2.501,00 TL');
  });

  testWidgets('fiş düzenlenir ve onayla silinir', (tester) async {
    await ac(tester);
    await tester.runAsync(() async {
      await defter.vardiyaBaslat(0);
      await defter.fisEkle(1, 50000);
    });
    await tester.pumpAndSettle();
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.text('Akbank'));
    await dokun(tester, find.text('500,00 TL'));
    // İlk rakam eski tutarın yerine geçer.
    await yaz(tester, '75');
    await dokun(tester, find.text('Kaydet'));
    expect(find.text('75,00 TL'), findsOneWidget);

    await dokun(tester, find.byTooltip('Sil'));
    await dokun(tester, find.text('Vazgeç'));
    expect(defter.acik!.fisler, hasLength(1));
    await dokun(tester, find.byTooltip('Sil'));
    await dokun(tester, find.widgetWithText(FilledButton, 'Sil'));
    expect(defter.acik!.fisler, isEmpty);
  });

  testWidgets('teslim, sayım, pompa satışı ve kapatma', (tester) async {
    await ac(tester);
    await tester.runAsync(() async {
      await defter.vardiyaBaslat(50000);
      await defter.fisEkle(1, 100000);
    });
    await tester.pumpAndSettle();

    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.text('Kasaya Teslim'));
    await yaz(tester, '2000');
    await dokun(tester, find.text('Teslimi Kaydet'));
    // Nakit satış girilmeden bozuk paradan fazlası teslim edilirse sorar.
    expect(
      find.textContaining('Hiç nakit satış girmedin, elinde 500,00 TL'),
      findsOneWidget,
    );
    await dokun(tester, find.text('Evet, kaydet'));
    expect(defter.hesap!.teslimKurus, 200000);
    expect(find.text('Nakit satışlar eksik girilmiş'), findsOneWidget);
    await dokun(tester, find.text('Nakit'));
    expect(find.text('Nakit satışlar eksik girilmiş'), findsOneWidget);
    expect(find.textContaining('-1.500'), findsNothing);
    await dokun(tester, find.byType(BackButton));

    await dokun(tester, find.text('Vardiyayı Kapat'));
    while (tester
        .widgetList<Checkbox>(find.byType(Checkbox))
        .any((c) => !c.value!)) {
      await dokun(
        tester,
        find.byWidgetPredicate((w) => w is Checkbox && !w.value!).first,
      );
    }
    await dokun(tester, find.text('İleri'));

    // Nakit sayılmadan geçilmek istenirse sorar.
    await dokun(tester, find.text('İleri'));
    expect(find.text('Nakit sayılmadı'), findsOneWidget);
    await dokun(tester, find.text('Sayacağım'));

    // 4 x 200 TL + 1 x 5 TL madeni = 805 TL
    await dokun(tester, find.byKey(const Key('adet-banknot-20000')));
    await yaz(tester, '4');
    await dokun(tester, find.text('Tamam'));
    await dokun(tester, find.byTooltip('5 TL madeni artır'));
    expect(defter.hesap!.sayilanNakitKurus, 80500);
    await dokun(tester, find.text('İleri'));

    // Net nakit 805 + 2000 - 500 = 2305; tahsilat 3305; pompa 3455 => 150 açık
    expect(find.text('Pompa Satışını Atla'), findsOneWidget);
    await yaz(tester, '3455');
    await dokun(tester, find.text('İleri'));
    expect(find.text('150,00 TL AÇIK'), findsOneWidget);

    // Geri tuşu önceki adıma döner, girilen değer durur.
    await dokun(tester, find.byType(BackButton));
    expect(metin(tester, 'giris'), '3.455 TL');
    await dokun(tester, find.text('İleri'));

    saat = DateTime(2026, 12, 24, 6);
    await dokun(tester, find.text('Vardiyayı Kapat'));
    await dokun(
      tester,
      find.widgetWithText(FilledButton, 'Vardiyayı Kapat').last,
    );
    expect(defter.acik, isNull);
    expect(find.text('Özeti Paylaş'), findsOneWidget);
    expect(find.text('150,00 TL AÇIK'), findsOneWidget);
    expect(find.text('23.12.2026 22:00 – 06:00 (24.12)'), findsOneWidget);

    // Yeniden açılınca ana ekrana döner.
    await dokun(tester, find.text('Vardiyayı Yeniden Aç'));
    await dokun(tester, find.text('Yeniden Aç'));
    expect(defter.acik, isNotNull);
    expect(metin(tester, 'kartToplami'), '1 fiş · 1.000,00 TL');
  });

  testWidgets('pompa satışı atlanınca fark yazılmaz', (tester) async {
    await ac(tester);
    await tester.runAsync(() => defter.vardiyaBaslat(0));
    await tester.pumpAndSettle();
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.text('Vardiyayı Kapat'));
    await dokun(tester, find.text('İleri'));
    await dokun(tester, find.text('İleri'));
    await dokun(tester, find.text('Evet, nakit yok'));
    await dokun(tester, find.text('Pompa Satışını Atla'));
    expect(find.text('Pompa satışı girilmedi'), findsOneWidget);
    expect(find.textContaining('AÇIK'), findsNothing);
  });

  testWidgets('geçmişte vardiya, aylık özet ve yeniden açma engeli', (
    tester,
  ) async {
    await ac(tester);
    await tester.runAsync(() async {
      await defter.vardiyaBaslat(0);
      await defter.fisEkle(1, 100000);
      await defter.sayimToplamiKaydet(50000);
      await defter.pompaSatisiKaydet(140000);
      saat = DateTime(2026, 12, 24, 6);
      await defter.vardiyaKapat();
      await defter.vardiyaBaslat(0);
    });
    await tester.pumpAndSettle();
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.byTooltip('Geçmiş'));
    expect(metin(tester, 'ay'), 'Aralık 2026');
    expect(find.text('100,00 TL FAZLA'), findsOneWidget);
    expect(find.textContaining('devam ediyor'), findsOneWidget);

    await dokun(tester, find.text('Aylık Özet'));
    expect(find.text('1 kapalı vardiya'), findsOneWidget);
    expect(find.text('Akbank (1 fiş)'), findsOneWidget);
    await dokun(tester, find.text('Net fazla'));
    await dokun(tester, find.text('Vardiyalar'));

    await dokun(tester, find.text('100,00 TL FAZLA'));
    await dokun(tester, find.text('Vardiyayı Yeniden Aç'));
    expect(
      find.text('Zaten açık bir vardiya var. Önce onu kapat.'),
      findsOneWidget,
    );
    await dokun(tester, find.text('Tamam'));
    await dokun(tester, find.byType(BackButton));

    await dokun(tester, find.byTooltip('Önceki ay'));
    expect(metin(tester, 'ay'), 'Kasım 2026');
    expect(find.text('Bu ayda vardiya yok'), findsOneWidget);
  });

  testWidgets('kart eklenir, pasife alınır, fişi olan silinemez', (
    tester,
  ) async {
    await ac(tester);
    await tester.runAsync(() async {
      await defter.vardiyaBaslat(0);
      await defter.fisEkle(1, 100000);
    });
    await tester.pumpAndSettle();
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.byTooltip('Ayarlar'));
    await dokun(tester, find.text('Kart Ekle'));
    await dokun(tester, find.text('Akbank (ekli)'));
    await dokun(tester, find.text('1 kart ekle'));
    expect(defter.kartlar.last.ad, 'Akbank 2');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 2000));
    await tester.pumpAndSettle();

    await dokun(tester, find.text('Akbank'));
    expect(find.text('Kartı Sil'), findsNothing);
    await dokun(tester, find.text('Kullanılıyor'));
    await dokun(tester, find.text('Kaydet'));
    expect(defter.kart(1)!.aktif, isFalse);
    // Fişi olduğu için açık vardiyada görünmeye devam eder.
    expect(defter.gorunenKartlar.first.id, 1);

    await dokun(tester, find.text('Paro'));
    await dokun(tester, find.text('Kartı Sil'));
    await dokun(tester, find.widgetWithText(FilledButton, 'Sil'));
    expect([for (final k in defter.kartlar) k.ad], ['Akbank', 'Akbank 2']);

    await tester.runAsync(() => defter.kartTasi(0, 1));
    expect([for (final k in defter.kartlar) k.ad], ['Akbank 2', 'Akbank']);
  });

  testWidgets('büyük yazı ayarında ekranlar taşmaz', (tester) async {
    await ac(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.runAsync(() async {
      await defter.vardiyaBaslat(12345678);
      await defter.fisEkle(1, 9999999999);
      await defter.nakitEkle(
        NakitTuru.teslim,
        9999999999,
        not: 'uzun bir not ' * 6,
      );
    });
    await tester.pumpAndSettle();
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.text('Tüm Fişler'));
    await dokun(tester, find.byType(BackButton));
    await dokun(tester, find.text('Akbank'));
    await dokun(tester, find.byType(BackButton));
    await dokun(tester, find.text('Kasaya Teslim'));
    await dokun(tester, find.byType(BackButton));
    await dokun(tester, find.text('Nakit'));
    await dokun(tester, find.text('Kasaya Teslim'));
    await dokun(tester, find.byType(BackButton));
    await dokun(tester, find.text('Vardiyayı Kapat'));
    while (tester
        .widgetList<Checkbox>(find.byType(Checkbox))
        .any((c) => !c.value!)) {
      await dokun(
        tester,
        find.byWidgetPredicate((w) => w is Checkbox && !w.value!).first,
      );
    }
    await dokun(tester, find.text('İleri'));
    await dokun(tester, find.byTooltip('200 TL banknot artır'));
    await dokun(tester, find.byKey(const Key('adet-banknot-20000')));
    await dokun(tester, find.text('Tamam'));
    await dokun(tester, find.text('İleri'));
    await yaz(tester, '99999999,99');
    await dokun(tester, find.text('İleri'));
    expect(find.textContaining('FAZLA'), findsOneWidget);
  });

  testWidgets('tema seçilmemişse telefona uyar, seçilmişse seçim kalır', (
    tester,
  ) async {
    final telefon = tester.platformDispatcher;
    addTearDown(telefon.clearPlatformBrightnessTestValue);
    Brightness ekran() =>
        Theme.of(tester.element(find.byType(Scaffold).first)).brightness;

    telefon.platformBrightnessTestValue = Brightness.dark;
    await ac(tester);
    expect(ekran(), Brightness.dark);
    telefon.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(ekran(), Brightness.light);

    await tester.runAsync(() => tema.degistir(ThemeMode.light));
    telefon.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(ekran(), Brightness.light);
  });

  testWidgets('koyu tema düğmeyle açılır ve hatırlanır', (tester) async {
    await ac(tester);
    await tester.runAsync(() => defter.vardiyaBaslat(0));
    await tester.pumpAndSettle();
    await dokun(tester, find.text('Özet'));
    Brightness parlaklik() =>
        Theme.of(tester.element(find.text('Tüm Fişler'))).brightness;
    expect(parlaklik(), Brightness.light);
    await dokun(tester, find.byTooltip('Koyu ekrana geç'));
    expect(parlaklik(), Brightness.dark);

    final yeniden = TemaProvider(depo);
    await tester.runAsync(yeniden.yukle);
    expect(yeniden.mod, ThemeMode.dark);

    await dokun(tester, find.byTooltip('Ayarlar'));
    await dokun(tester, find.text('Açık'));
    await dokun(tester, find.byType(BackButton));
    expect(parlaklik(), Brightness.light);
  });

  testWidgets('koyu temada yazılar zeminden ayrılır', (tester) async {
    for (final tema in [acikTema(), koyuTema()]) {
      final r = tema.colorScheme;
      double oran(Color a, Color b) {
        final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
        return x > y ? x / y : y / x;
      }

      expect(oran(r.onSurface, r.surface), greaterThan(12));
      expect(oran(r.onSurface, r.surfaceContainerHigh), greaterThan(7));
      expect(oran(r.onSurfaceVariant, r.surface), greaterThan(7));
      expect(oran(r.onPrimary, r.primary), greaterThan(7));
      expect(oran(r.error, r.surface), greaterThan(5));
    }
  });

  testWidgets('nakit kart gibi girilir, kapatırken tek dokunuşla geçilir', (
    tester,
  ) async {
    await ac(tester);
    await tester.runAsync(() => defter.vardiyaBaslat(5000));
    await tester.pumpAndSettle();
    for (final tutar in ['1000', '250,5', '60']) {
      await yaz(tester, tutar);
      await dokun(tester, find.text('Nakit'));
    }
    expect(defter.hesap!.alinanNakit.kurus, 131050);
    await dokun(tester, find.text('Geri Al'));
    // Geri alınan 60 kutuda durur, silinip 1.000 yazılır.
    await tester.tap(find.bySemanticsLabel('Sil'));
    await tester.tap(find.bySemanticsLabel('Sil'));
    await yaz(tester, '1000');
    await dokun(tester, find.text('Nakit'));
    expect(find.textContaining('Bunu az önce girdin'), findsOneWidget);
    await dokun(tester, find.text('Hayır'));

    // Listeden düzeltme: 1.000 -> 900
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.text('Nakit'));
    await dokun(tester, find.text('1.000,00 TL'));
    await yaz(tester, '900');
    await dokun(tester, find.text('Kaydet'));
    await dokun(tester, find.byType(BackButton));
    expect(metin(tester, 'nakitToplami'), '1.150,50 TL');

    await dokun(tester, find.text('Vardiyayı Kapat'));
    await dokun(tester, find.text('İleri'));
    expect(metin(tester, 'nakitSorusu'), '1.200,50 TL');
    await dokun(tester, find.text('Evet, tutuyor'));
    await yaz(tester, '1150,5');
    await dokun(tester, find.text('İleri'));
    expect(find.text('TAM'), findsOneWidget);
  });

  testWidgets('nakit tutmuyorsa sayılır ve eksik gösterilir', (tester) async {
    await ac(tester);
    await tester.runAsync(() async {
      await defter.vardiyaBaslat(0);
      await defter.nakitEkle(NakitTuru.giris, 50000);
    });
    await tester.pumpAndSettle();
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.text('Vardiyayı Kapat'));
    await dokun(tester, find.text('İleri'));
    await dokun(tester, find.text('Hayır, sayacağım'));
    await dokun(tester, find.byTooltip('200 TL banknot artır'));
    await dokun(tester, find.byTooltip('200 TL banknot artır'));
    expect(metin(tester, 'nakitFarki'), '100,00 TL eksik');
    await dokun(tester, find.text('İleri'));
    await yaz(tester, '500');
    await dokun(tester, find.text('İleri'));
    expect(find.text('100,00 TL AÇIK'), findsOneWidget);
    expect(defter.hesap!.durum, SonucDurumu.acik);
  });

  test('kart renklerinin üstündeki yazı okunur', () {
    for (final renk in bankaRenkleri.keys) {
      expect(ustYazi(Color(renk)), Colors.white);
    }
    for (final renk in {...kartRenkleri, ...bankaRenkleri}.keys) {
      final a = Color(renk).computeLuminance();
      final b = ustYazi(Color(renk)).computeLuminance();
      final kontrast = a > b
          ? (a + 0.05) / (b + 0.05)
          : (b + 0.05) / (a + 0.05);
      expect(kontrast, greaterThan(4.5), reason: renk.toRadixString(16));
    }
  });

  testWidgets('Özet ve listelerden dönünce yazılı tutar durur', (tester) async {
    await ac(tester);
    await tester.runAsync(() => defter.vardiyaBaslat(0));
    await tester.pumpAndSettle();
    await yaz(tester, '250');
    Rect dugme(String ad) =>
        tester.getRect(find.widgetWithText(OutlinedButton, ad));
    final ozetYeri = dugme('Özet');
    await dokun(tester, find.text('Özet'));
    // Ana Sayfa, Özet düğmesiyle aynı yerdedir.
    expect(dugme('Ana Sayfa'), ozetYeri);
    await dokun(tester, find.text('Ana Sayfa'));
    expect(metin(tester, 'giris'), '250 TL');
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.byType(BackButton));
    expect(metin(tester, 'giris'), '250 TL');

    // Liste ekranlarındaki Ana Sayfa aradaki Özet'i atlar.
    for (final liste in ['Tüm Fişler', 'Akbank', 'Nakit']) {
      await dokun(tester, find.text('Özet'));
      await dokun(tester, find.text(liste));
      await dokun(tester, find.text('Ana Sayfa'));
      expect(metin(tester, 'giris'), '250 TL');
    }
    await dokun(tester, find.text('Paro'));
    expect(defter.acik!.fisler.single.tutarKurus, 25000);
  });

  testWidgets('kapatırken bakılmayan kart için uyarır', (tester) async {
    await ac(tester);
    final akbank = defter.kartlar.firstWhere((k) => k.ad == 'Akbank').id!;
    await tester.runAsync(() async {
      await defter.vardiyaBaslat(0);
      await defter.fisEkle(akbank, 10000);
    });
    await tester.pumpAndSettle();
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.text('Vardiyayı Kapat'));
    // Fişi olmayan Paro için işaret istenmez.
    expect(find.byType(Checkbox), findsOneWidget);

    await dokun(tester, find.text('İleri'));
    expect(find.textContaining('Akbank\n'), findsOneWidget);
    await dokun(tester, find.text('Bakacağım'));
    await dokun(tester, find.byType(Checkbox));
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);

    // Fiş değişince işaret kalkar.
    await tester.runAsync(() => defter.fisEkle(akbank, 5000));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);

    await dokun(tester, find.byType(Checkbox));
    await dokun(tester, find.text('İleri'));
    expect(find.text('Bakmadığın kart var'), findsNothing);
    expect(find.textContaining('2/4'), findsOneWidget);
  });

  testWidgets('Tüm Fişler bütün kartların fişlerini gösterir', (tester) async {
    await ac(tester);
    int kart(String ad) => defter.kartlar.firstWhere((k) => k.ad == ad).id!;
    await tester.runAsync(() => defter.vardiyaBaslat(0));
    await tester.pumpAndSettle();
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.text('Tüm Fişler'));
    expect(find.text('Henüz fiş yok'), findsOneWidget);
    await dokun(tester, find.text('Ana Sayfa'));

    await tester.runAsync(() async {
      await defter.fisEkle(kart('Akbank'), 10000);
      await defter.fisEkle(kart('Paro'), 25050, not: 'plaka yok');
    });
    await tester.pumpAndSettle();
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.text('Tüm Fişler'));
    expect(find.text('2 fiş · 350,50 TL'), findsOneWidget);
    expect(find.text('Akbank · 22:00'), findsOneWidget);
    // En yeni fiş üstte.
    expect(
      tester.getTopLeft(find.text('Paro · 22:00 · plaka yok')).dy,
      lessThan(tester.getTopLeft(find.text('Akbank · 22:00')).dy),
    );

    // Buradan da düzeltilir ve silinir.
    await dokun(tester, find.text('100,00 TL'));
    await yaz(tester, '90');
    await dokun(tester, find.text('Kaydet'));
    expect(find.text('2 fiş · 340,50 TL'), findsOneWidget);
    await dokun(tester, find.byTooltip('Sil').first);
    await dokun(tester, find.text('Sil'));
    expect(find.text('1 fiş · 90,00 TL'), findsOneWidget);
    await dokun(tester, find.text('Ana Sayfa'));
    expect(metin(tester, 'kartToplami'), '1 fiş · 90,00 TL');
  });

  testWidgets('hazır tutar kutuyu doldurur, kendiliğinden kaydetmez', (
    tester,
  ) async {
    await ac(tester);
    await tester.runAsync(() => defter.vardiyaBaslat(0));
    await tester.pumpAndSettle();
    await yaz(tester, '7');
    await dokun(tester, find.text('1.500'));
    expect(metin(tester, 'giris'), '1.500 TL');
    expect(defter.acik!.fisler, isEmpty);
    await dokun(tester, find.text('Akbank'));
    expect(defter.acik!.fisler.single.tutarKurus, 150000);
  });

  testWidgets('açık unutulan vardiya sorulur, ısrar edilmez', (tester) async {
    const baslik = 'Vardiya hâlâ açık';
    Future<void> bekle() async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pumpAndSettle();
      }
    }

    /// Uygulama arka plana gidip geri gelir.
    Future<void> geriDon() async {
      for (final durum in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(durum);
      }
      await bekle();
    }

    await ac(tester);
    await tester.runAsync(() => defter.vardiyaBaslat(0));
    await tester.pumpAndSettle();
    saat = saat.add(const Duration(hours: 13));
    await geriDon();
    expect(find.text(baslik), findsNothing);

    // Tutar yazılıyken araya girmez, ana sayfaya boş dönünce sorar.
    await yaz(tester, '500');
    saat = saat.add(const Duration(hours: 1));
    await geriDon();
    expect(find.text(baslik), findsNothing);
    await dokun(tester, find.text('Akbank'));
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.byType(BackButton));
    expect(find.text(baslik), findsOneWidget);
    await dokun(tester, find.text('Devam ediyorum'));

    // Bir daha ancak 12 saat sonra sorar.
    await geriDon();
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.byType(BackButton));
    expect(find.text(baslik), findsNothing);
    saat = saat.add(const Duration(hours: 12));
    await geriDon();
    expect(find.text(baslik), findsOneWidget);
    await dokun(
      tester,
      find.widgetWithText(FilledButton, 'Vardiyayı Kapat').last,
    );
    expect(find.textContaining('1/4'), findsOneWidget);
  });

  testWidgets('yeniden açılan eski vardiya belli olur ve sorulur', (
    tester,
  ) async {
    await ac(tester);
    await tester.runAsync(() async {
      await defter.vardiyaBaslat(0);
      await defter.sayimToplamiKaydet(0);
    });
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('eskiVardiya')), findsNothing);
    final id = defter.acik!.vardiya.id;
    saat = DateTime(2026, 12, 24, 6);
    await tester.runAsync(defter.vardiyaKapat);
    saat = DateTime(2026, 12, 25, 20);
    await tester.runAsync(() => defter.vardiyaYenidenAc(id));
    await tester.pumpAndSettle();
    Future<void> gitGel() async {
      await dokun(tester, find.text('Özet'));
      await dokun(tester, find.byType(BackButton));
    }

    // Tarihi yazar, düzeltme sürerken sormaz.
    expect(metin(tester, 'eskiVardiya'), '23.12 vardiyası açık');
    await gitGel();
    expect(find.text('Vardiya hâlâ açık'), findsNothing);
    // Ertesi güne unutulursa sorar.
    saat = DateTime(2026, 12, 26, 8);
    await gitGel();
    expect(find.text('Vardiya hâlâ açık'), findsOneWidget);
    expect(find.textContaining('23.12.2026 vardiyasını'), findsOneWidget);
    await dokun(tester, find.text('Devam ediyorum'));
    await gitGel();
    expect(find.text('Vardiya hâlâ açık'), findsNothing);
  });

  testWidgets('eldekinden fazla ve tekrar teslim sorulur', (tester) async {
    await ac(tester);
    await tester.runAsync(() async {
      await defter.vardiyaBaslat(50000);
      await defter.nakitEkle(NakitTuru.giris, 300000);
    });
    await tester.pumpAndSettle();
    await dokun(tester, find.text('Özet'));
    Future<void> teslim(String tutar) async {
      await dokun(tester, find.text('Kasaya Teslim'));
      await yaz(tester, tutar);
      await dokun(tester, find.text('Teslimi Kaydet'));
    }

    Future<void> dugmeDonsun() async {
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    }

    // Bir sıfır fazla: Düzelt deyince tutar silinmeden giriş ekranına dönülür.
    await teslim('10000');
    expect(find.textContaining('3.500,00 TL. Daha fazlasını'), findsOneWidget);
    await dokun(tester, find.text('Düzelt'));
    expect(metin(tester, 'giris'), '10.000 TL');
    expect(defter.acik!.teslimler, isEmpty);
    await yaz(tester, '1000');
    await dokun(tester, find.text('Teslimi Kaydet'));
    expect(defter.hesap!.teslimKurus, 100000);
    await dugmeDonsun();

    await teslim('1000');
    expect(find.textContaining('Bunu az önce teslim ettin'), findsOneWidget);
    await dokun(tester, find.text('Hayır'));
    expect(defter.hesap!.teslimKurus, 100000);

    // Elindekinin tamamı sorulmaz; fazlası onaylanırsa kaydedilir.
    await teslim('2500');
    expect(defter.hesap!.beklenenNakitKurus, 0);
    await dugmeDonsun();
    await teslim('100');
    await dokun(tester, find.text('Evet, kaydet'));
    expect(defter.hesap!.beklenenNakitKurus, -10000);
    expect(find.text('Nakit satışlar eksik girilmiş'), findsOneWidget);
    expect(find.textContaining('-100'), findsNothing);

    // Düzeltirken yalnızca büyütülürse sorulur. En yeni kayıt üstte.
    await dokun(tester, find.text('Nakit'));
    await dokun(tester, find.text('Kasaya Teslim'));
    await dokun(tester, find.byTooltip('Düzenle').at(1));
    expect(metin(tester, 'giris'), '2.500 TL');
    await yaz(tester, '2400');
    await dokun(tester, find.text('Kaydet'));
    expect(defter.hesap!.beklenenNakitKurus, 0);
    await dokun(tester, find.text('2.400,00 TL'));
    await yaz(tester, '24000');
    await dokun(tester, find.text('Kaydet'));
    expect(find.textContaining('2.400,00 TL. Daha fazlasını'), findsOneWidget);
    await dokun(tester, find.text('Düzelt'));
    await dokun(tester, find.byType(BackButton));
    expect(defter.hesap!.beklenenNakitKurus, 0);
  });

  testWidgets('pompa satışına 0 yazmak boş bırakmakla aynıdır', (tester) async {
    await ac(tester);
    await tester.runAsync(() async {
      await defter.vardiyaBaslat(0);
      await defter.sayimToplamiKaydet(100000);
    });
    await tester.pumpAndSettle();
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.text('Vardiyayı Kapat'));
    await dokun(tester, find.text('İleri'));
    await dokun(tester, find.text('İleri'));
    await yaz(tester, '0,00');
    await dokun(tester, find.text('Pompa Satışını Atla'));
    expect(defter.acik!.vardiya.pompaSatisKurus, isNull);
    expect(find.text('Pompa satışı girilmedi'), findsOneWidget);
    expect(find.textContaining('FAZLA'), findsNothing);
  });

  testWidgets('sayımdan sonra teslim girilince nakit yeniden onaylanır', (
    tester,
  ) async {
    await ac(tester);
    await tester.runAsync(() async {
      await defter.vardiyaBaslat(0);
      await defter.nakitEkle(NakitTuru.giris, 500000);
    });
    await tester.pumpAndSettle();

    // Nakit 5.000 TL onaylanır, vardiya kapatılmadan geri çıkılır.
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.text('Vardiyayı Kapat'));
    await dokun(tester, find.text('İleri'));
    expect(metin(tester, 'nakitSorusu'), '5.000,00 TL');
    await dokun(tester, find.text('Evet, tutuyor'));
    expect(find.textContaining('3/4'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await dokun(tester, find.byType(BackButton));
    }

    await dokun(tester, find.text('Kasaya Teslim'));
    await yaz(tester, '2000');
    await dokun(tester, find.text('Teslimi Kaydet'));

    // Hiçbir şey değiştirmeden ilerlenir.
    await dokun(tester, find.text('Vardiyayı Kapat'));
    await dokun(tester, find.text('İleri'));
    final soru = find.byKey(const Key('nakitSorusu'));
    final yenidenSoruldu = soru.evaluate().isNotEmpty;
    final tutar = yenidenSoruldu ? metin(tester, 'nakitSorusu') : null;
    await dokun(tester, find.byType(FilledButton).last);
    await yaz(tester, '5000');
    await dokun(tester, find.text('İleri'));
    expect(find.text('2.000,00 TL FAZLA'), findsNothing);
    expect(find.text('TAM'), findsOneWidget);
    expect(yenidenSoruldu, isTrue);
    expect(tutar, '3.000,00 TL');
  });

  testWidgets('adetle sayılmış nakit onaylanmadan ilerlenmez', (tester) async {
    await ac(tester);
    await tester.runAsync(() async {
      await defter.vardiyaBaslat(0);
      await defter.sayimAdediKaydet(paraBirimleri.first, 25);
      await defter.nakitEkle(NakitTuru.teslim, 200000);
    });
    await tester.pumpAndSettle();
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.text('Vardiyayı Kapat'));
    await dokun(tester, find.text('İleri'));
    expect(find.textContaining('Sayımdan sonra nakit değişti'), findsOneWidget);
    await dokun(tester, find.text('İleri'));
    await dokun(tester, find.text('Sayacağım'));
    expect(find.textContaining('2/4'), findsOneWidget);
    expect(defter.acik!.adet(paraBirimleri.first), 25);
    await dokun(tester, find.text('İleri'));
    await dokun(tester, find.text('Evet, bu kadar'));
    expect(find.textContaining('3/4'), findsOneWidget);
    expect(defter.acik!.vardiya.sayimBekliyor, isFalse);
  });

  testWidgets('teslim doğrudan girilir, Özet elde olanı gösterir', (
    tester,
  ) async {
    await ac(tester);
    await tester.runAsync(() => defter.vardiyaBaslat(50000));
    await tester.pumpAndSettle();
    await dokun(tester, find.text('Özet'));
    expect(find.textContaining('Elinde olmalı'), findsNothing);
    await tester.runAsync(() => defter.nakitEkle(NakitTuru.giris, 300000));
    await tester.pumpAndSettle();
    expect(find.text('Elinde olmalı: 3.500,00 TL'), findsOneWidget);

    // Vazgeçilirse kayıt da onay da olmaz.
    await dokun(tester, find.text('Kasaya Teslim'));
    await dokun(tester, find.byType(BackButton));
    expect(defter.acik!.teslimler, isEmpty);
    expect(find.textContaining('teslim edildi'), findsNothing);

    await dokun(tester, find.text('Kasaya Teslim'));
    await yaz(tester, '2000');
    await dokun(tester, find.text('Teslimi Kaydet'));
    expect(find.text('✓ 2.000,00 TL\nteslim edildi'), findsOneWidget);
    expect(find.text('Elinde olmalı: 1.500,00 TL'), findsOneWidget);

    // Kutunun geri kalanı listeyi açar.
    await dokun(tester, find.text('Nakit'));
    expect(find.text('3.000,00 TL'), findsOneWidget);
    await dokun(tester, find.text('Kasaya Teslim'));
    expect(find.text('2.000,00 TL'), findsOneWidget);
  });

  testWidgets('8 kartla Özet normal telefonda kaydırmadan sığar', (
    tester,
  ) async {
    await ac(tester);
    // 411 x 923; üstte 48 durum çubuğu, altta 48 düğme çubuğu.
    tester.view.physicalSize = const Size(822, 1846);
    tester.view.padding = const FakeViewPadding(top: 96, bottom: 96);
    await tester.runAsync(() async {
      await defter.kartlariEkle(
        kartlariHazirla([for (var i = 3; i <= 8; i++) HazirKart('Kart $i')]),
      );
      await defter.vardiyaBaslat(0);
      await defter.nakitEkle(NakitTuru.giris, 50000);
    });
    await tester.pumpAndSettle();
    await dokun(tester, find.text('Özet'));
    expect(
      tester.getRect(find.text('Elinde olmalı: 500,00 TL')).bottom,
      lessThan(tester.getRect(find.text('Tüm Fişler')).top - 40),
    );
  });

  testWidgets('vardiya kapanınca geri dönüş Vardiya Başlat ekranınadır', (
    tester,
  ) async {
    await ac(tester);
    await tester.runAsync(() async {
      await defter.vardiyaBaslat(0);
      await defter.sayimToplamiKaydet(0);
    });
    await tester.pumpAndSettle();
    await dokun(tester, find.text('Özet'));
    await dokun(tester, find.text('Vardiyayı Kapat'));
    await dokun(tester, find.text('İleri'));
    await dokun(tester, find.text('İleri'));
    await dokun(tester, find.text('Pompa Satışını Atla'));
    await dokun(tester, find.text('Vardiyayı Kapat'));
    await dokun(
      tester,
      find.widgetWithText(FilledButton, 'Vardiyayı Kapat').last,
    );
    await dokun(tester, find.byType(BackButton));
    expect(find.text('Vardiya Başlat'), findsOneWidget);
  });

  group('Giriş ekranı', () {
    Future<void> girisAc(WidgetTester tester) async {
      await ac(tester);
      await tester.runAsync(() => defter.vardiyaBaslat(0));
      await tester.pumpAndSettle();
    }

    testWidgets('tutar yazılıp bankaya dokununca kaydolur', (tester) async {
      await girisAc(tester);
      await dokun(tester, find.text('1.000'));
      expect(defter.acik!.fisler, isEmpty);
      await dokun(tester, find.text('Paro'));
      expect(defter.hesap!.kart(2).kurus, 100000);
      expect(defter.hesap!.kart(1).adet, 0);
      expect(metin(tester, 'giris'), '0 TL');
      expect(metin(tester, 'sonKayit'), '✓ Paro · 1.000,00 TL');

      await yaz(tester, '750,5');
      await dokun(tester, find.text('Nakit'));
      expect(defter.hesap!.alinanNakit.kurus, 75050);
      expect(metin(tester, 'sonKayit'), '✓ Nakit · 750,50 TL');

      // Geri Al yalnızca son kaydı siler.
      await dokun(tester, find.text('Geri Al'));
      expect(defter.acik!.nakitGirisleri, isEmpty);
      expect(defter.acik!.fisler, hasLength(1));
      expect(find.text('Geri Al'), findsNothing);
    });

    testWidgets('tutar yokken dokunmak ve çift dokunmak kaydetmez', (
      tester,
    ) async {
      await girisAc(tester);
      await dokun(tester, find.text('Akbank'));
      await dokun(tester, find.text('Nakit'));
      expect(metin(tester, 'giris'), 'Önce tutarı yaz');
      expect(defter.acik!.fisler, isEmpty);
      expect(defter.acik!.nakitGirisleri, isEmpty);

      await yaz(tester, '500');
      await tester.tap(find.text('Akbank'));
      await tester.tap(find.text('Akbank'));
      await dokun(tester, find.text('Akbank'));
      expect(defter.acik!.fisler, hasLength(1));
      expect(metin(tester, 'giris'), '0 TL');
    });

    testWidgets('yanlış banka: geri al tutarı kutuya koyar', (tester) async {
      await girisAc(tester);
      await yaz(tester, '1250,5');
      await dokun(tester, find.text('Akbank'));
      await dokun(tester, find.text('Geri Al'));
      expect(defter.acik!.fisler, isEmpty);
      expect(metin(tester, 'giris'), '1.250,50 TL');
      await dokun(tester, find.text('Paro'));
      expect(defter.acik!.fisler.single.kartId, 2);
      expect(defter.acik!.fisler.single.tutarKurus, 125050);

      // Yeni tutar yazılmaya başlandıysa üstüne yazılmaz.
      await yaz(tester, '30');
      await dokun(tester, find.text('Geri Al'));
      expect(defter.acik!.fisler, isEmpty);
      expect(metin(tester, 'giris'), '30 TL');
    });

    testWidgets('az önce girilen ve alışılmadık tutar sorulur', (tester) async {
      await girisAc(tester);
      await dokun(tester, find.text('500'));
      await dokun(tester, find.text('Akbank'));
      await dokun(tester, find.text('500'));
      await dokun(tester, find.text('Akbank'));
      expect(find.textContaining('Bunu az önce girdin'), findsOneWidget);
      await dokun(tester, find.text('Hayır'));
      expect(defter.acik!.fisler, hasLength(1));
      expect(metin(tester, 'giris'), '500 TL');
      // Aynı tutar başka bankaya sorulmadan girer.
      await dokun(tester, find.text('Paro'));
      expect(defter.acik!.fisler, hasLength(2));

      await yaz(tester, '10000');
      await dokun(tester, find.text('Nakit'));
      expect(find.textContaining('Alışılmadık bir tutar'), findsOneWidget);
      await dokun(tester, find.text('Hayır'));
      expect(defter.acik!.nakitGirisleri, isEmpty);
      await dokun(tester, find.text('Nakit'));
      await dokun(tester, find.text('Evet, ekle'));
      expect(defter.hesap!.alinanNakit.kurus, 1000000);
    });

    testWidgets('kaydedilmemiş tutarla uygulamadan çıkarken sorar', (
      tester,
    ) async {
      final cagrilar = <String>[];
      final kanal = tester.binding.defaultBinaryMessenger;
      kanal.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        cagrilar.add(c.method);
        return null;
      });
      addTearDown(
        () => kanal.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await girisAc(tester);
      await yaz(tester, '900');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.textContaining('Bu tutarı kaydetmedin'), findsOneWidget);
      await dokun(tester, find.text('Kal'));
      expect(metin(tester, 'giris'), '900 TL');
      expect(cagrilar, isNot(contains('SystemNavigator.pop')));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await dokun(tester, find.text('Çık'));
      expect(cagrilar, contains('SystemNavigator.pop'));
      expect(defter.acik!.fisler, isEmpty);
    });

    testWidgets('son kayıt başka yerde değişirse kutu da değişir', (
      tester,
    ) async {
      await girisAc(tester);
      await yaz(tester, '500');
      await dokun(tester, find.text('Akbank'));
      await tester.runAsync(
        () => defter.fisGuncelle(
          defter.acik!.fisler.single,
          kartId: 2,
          tutarKurus: 60000,
        ),
      );
      await tester.pumpAndSettle();
      expect(metin(tester, 'sonKayit'), '✓ Paro · 600,00 TL');
      await tester.runAsync(() => defter.fisSil(defter.acik!.fisler.single));
      await tester.pumpAndSettle();
      expect(find.text('Geri Al'), findsNothing);
    });

    testWidgets('8 kartla küçük ekranda tuşlar en az 48, Nakit sabit', (
      tester,
    ) async {
      await ac(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.runAsync(() async {
        await defter.kartlariEkle(
          kartlariHazirla([for (var i = 3; i <= 8; i++) HazirKart('Kart $i')]),
        );
        await defter.vardiyaBaslat(0);
      });
      await tester.pumpAndSettle();
      final tus = tester.getSize(find.widgetWithText(InkWell, '5'));
      expect(tus.height, greaterThanOrEqualTo(48));
      final nakitYeri = tester.getRect(find.text('Nakit'));
      await yaz(tester, '500');
      await dokun(tester, find.text('Kart 8'));
      expect(defter.acik!.fisler.single.kartId, 8);
      expect(tester.getRect(find.text('Nakit')), nakitYeri);
    });

    testWidgets('çok kartla ve büyük yazıyla taşmaz, pasif kart çıkmaz', (
      tester,
    ) async {
      await ac(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.runAsync(() async {
        await defter.kartlariEkle(
          kartlariHazirla([for (var i = 0; i < 15; i++) HazirKart('Kart $i')]),
        );
        await defter.kartGuncelle(defter.kart(1)!.kopyala(aktif: false));
        await defter.vardiyaBaslat(0);
      });
      await tester.pumpAndSettle();
      expect(find.text('Akbank'), findsNothing);
      final tus = find.widgetWithText(InkWell, '5');
      expect(tester.getSize(tus).height, greaterThanOrEqualTo(48));
      final nakitYeri = tester.getRect(find.text('Nakit'));
      await yaz(tester, '99999999,99');
      await dokun(tester, find.text('Kart 14'));
      await dokun(tester, find.text('Evet, ekle'));
      expect(defter.hesap!.kartToplamKurus, 9999999999);
      expect(metin(tester, 'sonKayit'), '✓ Kart 14 · 99.999.999,99 TL');
      expect(tester.getRect(find.text('Nakit')), nakitYeri);
    });
  });
}
