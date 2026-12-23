import 'package:flutter_test/flutter_test.dart';
import 'package:vardiya_defteri/models/para.dart';

void main() {
  test('kuruşu Türkçe biçimde yazar', () {
    expect(paraBicimle(125050), '1.250,50 TL');
    expect(paraBicimle(0), '0,00 TL');
    expect(paraBicimle(5), '0,05 TL');
    expect(paraBicimle(99999), '999,99 TL');
    expect(paraBicimle(100000), '1.000,00 TL');
    expect(paraBicimle(123456789), '1.234.567,89 TL');
    expect(paraBicimle(-15000), '-150,00 TL');
    expect(paraBicimle(-5), '-0,05 TL');
    expect(paraBicimle(125050, birim: false), '1.250,50');
  });

  test('geçerli metni kuruşa çevirir', () {
    const beklenen = {
      '1.250,50 TL': 125050,
      '1250,50': 125050,
      '1250,5': 125050,
      '1250,': 125000,
      '1250': 125000,
      '1.250': 125000,
      '1.234.567,89': 123456789,
      '₺50': 5000,
      '  0,05 tl ': 5,
      '0': 0,
    };
    beklenen.forEach((metin, kurus) {
      expect(paraAyristir(metin), kurus, reason: metin);
    });
  });

  test('belirsiz veya bozuk metinde tahmin yürütmez', () {
    for (final metin in [
      '', 'abc', '12.50', '1.25', '1,2,3', '12,345', ',50', '-5', '1 250',
      '1.2500', '999999999999', //
    ]) {
      expect(paraAyristir(metin), isNull, reason: metin);
    }
  });

  test('biçimlenen her tutar aynı kuruşa geri döner', () {
    for (var kurus = 0; kurus < 3000000; kurus += 737) {
      expect(paraAyristir(paraBicimle(kurus)), kurus);
      expect(paraAyristir(kurustanGiris(kurus)), kurus);
    }
  });

  group('tuş takımı', () {
    String yaz(String tuslar) =>
        tuslar.split('').fold('', (giris, tus) => tutarTusBas(giris, tus));

    test('lira ve kuruş yazılır', () {
      expect(paraAyristir(yaz('500')), 50000);
      expect(paraAyristir(yaz('1250,5')), 125050);
      expect(yaz(',5'), '0,5');
      expect(yaz('05'), '5');
    });

    test('fazla virgül, üçüncü kuruş hanesi ve aşırı uzunluk yok sayılır', () {
      expect(yaz('12,3,45'), '12,34');
      expect(yaz('12345678901'), '12345678');
      expect(paraAyristir(yaz('99999999,99')), enBuyukTutarKurus);
    });

    test('silme ve gösterim', () {
      expect(yaz('12,<'), '12');
      expect(yaz('<'), '');
      expect(girisiGoster(''), '0');
      expect(girisiGoster('1250,5'), '1.250,5');
      expect(girisiGoster('1250,'), '1.250,');
    });
  });
}
