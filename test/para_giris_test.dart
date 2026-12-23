import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vardiya_defteri/models/hesap.dart';
import 'package:vardiya_defteri/models/nakit.dart';
import 'package:vardiya_defteri/models/para.dart';
import 'package:vardiya_defteri/widgets/tus_takimi.dart';

import 'bagimsiz_hesap.dart';

void main() {
  /// kuruş, basılan tuşlar, ekranda görünen giriş, biçimlenmiş hali
  const ornekler = [
    (1, '0,01', '0,01', '0,01 TL'),
    (10, '0,1', '0,1', '0,10 TL'),
    (105, '1,05', '1,05', '1,05 TL'),
    (99999, '999,99', '999,99', '999,99 TL'),
    (100000, '1000', '1.000', '1.000,00 TL'),
    (100000, '1000,00', '1.000,00', '1.000,00 TL'),
    (9999999999, '99999999,99', '99.999.999,99', '99.999.999,99 TL'),
  ];

  String bas(String tuslar) =>
      tuslar.split('').fold('', (giris, tus) => tutarTusBas(giris, tus));

  test('tuş takımı, ayrıştırma ve biçimlendirme örnekleri', () {
    for (final (kurus, tuslar, gorunen, bicimli) in ornekler) {
      expect(girisiGoster(bas(tuslar)), gorunen);
      expect(paraAyristir(bas(tuslar)), kurus, reason: tuslar);
      expect(paraBicimle(kurus), bicimli);
      expect(paraAyristir(bicimli), kurus, reason: bicimli);
      expect(paraAyristir(kurustanGiris(kurus)), kurus);
    }
  });

  testWidgets('gerçek tuşlara basılınca doğru kuruş çıkar', (tester) async {
    var giris = '';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, yenile) => Column(
              children: [
                GirisGostergesi(giris: giris),
                Expanded(
                  child: TusTakimi(
                    onTus: (t) => yenile(() => giris = tutarTusBas(giris, t)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    for (final (kurus, tuslar, gorunen, _) in ornekler) {
      for (final tus in tuslar.split('')) {
        await tester.tap(find.widgetWithText(InkWell, tus).last);
        await tester.pump();
      }
      expect(
        tester.widget<Text>(find.byKey(const Key('giris'))).data,
        '$gorunen TL',
      );
      expect(paraAyristir(giris), kurus);
      while (giris.isNotEmpty) {
        await tester.tap(find.byIcon(Icons.backspace_outlined));
        await tester.pump();
      }
    }
  });

  test('eksi tutar', () {
    expect(paraBicimle(-1), '-0,01 TL');
    expect(paraBicimle(-10), '-0,10 TL');
    expect(paraBicimle(-99999), '-999,99 TL');
    expect(paraBicimle(-100000), '-1.000,00 TL');
    expect(paraBicimle(-19999999998), '-199.999.999,98 TL');
  });

  test('geçersiz metin tutara çevrilmez', () {
    for (final metin in [
      '', ' ', 'TL', '₺', ',', '.', 'abc', '12a', '1e5', '0x10', '1,2,3',
      '1,234', '1.00', '12.50', '1.2345', '1..000', '.500', ',5', '-1',
      '-0,01', '+5', '1 000', '1.000.00', '1,000.00', '١٢', '100000000',
      '100.000.000,00', '99999999999999999999', 'NaN', 'Infinity', //
    ]) {
      expect(paraAyristir(metin), isNull, reason: '"$metin"');
    }
  });

  test('100.000 rastgele tutar biçimlenip geri ayrıştırılınca aynı', () {
    final r = Random(2026);
    for (var i = 0; i < 100000; i++) {
      final kurus = switch (i % 4) {
        0 => r.nextInt(1000),
        1 => r.nextInt(10000000),
        2 => enBuyuk - r.nextInt(100000),
        _ => r.nextInt(100000000) * 100 + r.nextInt(100),
      };
      final metin = paraBicimle(kurus);
      if (metin != tlYaz(kurus) ||
          paraAyristir(metin) != kurus ||
          paraAyristir(paraBicimle(kurus, birim: false)) != kurus ||
          paraAyristir(bas(kurustanGiris(kurus))) != kurus ||
          paraBicimle(-kurus) != tlYaz(-kurus)) {
        fail('$kurus -> "$metin", bağımsız "${tlYaz(kurus)}"');
      }
    }
  });

  group('banknot ve madeni para', () {
    const beklenen = [
      (ParaTuru.banknot, '200 TL', 200_00),
      (ParaTuru.banknot, '100 TL', 100_00),
      (ParaTuru.banknot, '50 TL', 50_00),
      (ParaTuru.banknot, '20 TL', 20_00),
      (ParaTuru.banknot, '10 TL', 10_00),
      (ParaTuru.banknot, '5 TL', 5_00),
      (ParaTuru.madeni, '5 TL', 5_00),
      (ParaTuru.madeni, '1 TL', 1_00),
      (ParaTuru.madeni, '50 kr', 50),
      (ParaTuru.madeni, '25 kr', 25),
    ];

    test('liste eksiksiz', () => expect(paraBirimleri, hasLength(10)));

    for (final (i, (tur, ad, kurus)) in beklenen.indexed) {
      test('$ad ${tur.name}', () {
        final birim = paraBirimleri[i];
        expect((birim.tur, birim.ad, birim.degerKurus), (tur, ad, kurus));
        for (final (adet, toplam) in [
          (0, 0),
          (1, kurus),
          (3, kurus + kurus + kurus),
          (9999, kurus * 10000 - kurus),
        ]) {
          expect(sayimToplami([NakitSayim(birim: birim, adet: adet)]), toplam);
        }
      });
    }
  });

  test('para hesabında ondalıklı sayı kullanılmaz', () {
    // Ekran kodundaki double'lar yalnızca ölçü ve genişliktir; tutarların
    // hesaplandığı, okunduğu ve yazıldığı klasörlerde hiç olmamalı.
    final yasak = RegExp(
      r'\bdouble\b|\bnum\b|\bREAL\b|toDouble|toStringAsFixed|\.round\(|'
      r'(?<![~/])/(?![/*])\s*\w',
    );
    final metin = RegExp("'[^']*'");
    var satirSayisi = 0;
    for (final klasor in ['lib/models', 'lib/data', 'lib/providers']) {
      for (final dosya in Directory(klasor).listSync().whereType<File>()) {
        for (final (i, satir) in dosya.readAsLinesSync().indexed) {
          final kod = satir.split('//').first.replaceAll(metin, "''");
          if (kod.startsWith('import')) continue;
          satirSayisi++;
          expect(
            yasak.hasMatch(kod),
            isFalse,
            reason: '${dosya.path}:${i + 1}',
          );
        }
      }
    }
    expect(satirSayisi, greaterThan(1000));
  });
}
