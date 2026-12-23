import 'package:flutter_test/flutter_test.dart';
import 'package:vardiya_defteri/models/hesap.dart';
import 'package:vardiya_defteri/models/ozet_metni.dart';

import 'bagimsiz_hesap.dart';
import 'karsilastirma.dart';

/// Tutarlar kuruştur: 150,00 TL = 150_00.
typedef _Ornek = ({
  String ad,
  int bozuk,
  List<int> kart,
  List<int> teslim,
  int sayilan,
  int? pompa,
  int net,
  int tahsilat,
  int? fark,
  String yazi,
});

const List<_Ornek> _ornekler = [
  // net 805+2000-500=2305; tahsilat 2305+1000=3305; 3305-3455=-150
  (
    ad: '1',
    bozuk: 500_00,
    kart: [1000_00],
    teslim: [2000_00],
    sayilan: 805_00,
    pompa: 3455_00,
    net: 2305_00,
    tahsilat: 3305_00,
    fark: -150_00,
    yazi: '150,00 TL AÇIK',
  ),
  // net 3000+2000-0=5000; kart 1250,50+749,50=2000; tahsilat 7000; fark 0
  (
    ad: '2',
    bozuk: 0,
    kart: [1250_50, 749_50],
    teslim: [2000_00],
    sayilan: 3000_00,
    pompa: 7000_00,
    net: 5000_00,
    tahsilat: 7000_00,
    fark: 0,
    yazi: 'TAM',
  ),
  // net 300+0-300=0; tahsilat 0+0,01=0,01; 0,01-0=0,01
  (
    ad: '3',
    bozuk: 300_00,
    kart: [1],
    teslim: [],
    sayilan: 300_00,
    pompa: 0,
    net: 0,
    tahsilat: 1,
    fark: 1,
    yazi: '0,01 TL FAZLA',
  ),
  // net 400+0-1000=-600; tahsilat -600+5000=4400; 4400-5000=-600
  (
    ad: '4',
    bozuk: 1000_00,
    kart: [5000_00],
    teslim: [],
    sayilan: 400_00,
    pompa: 5000_00,
    net: -600_00,
    tahsilat: 4400_00,
    fark: -600_00,
    yazi: '600,00 TL AÇIK',
  ),
  // net 500; tahsilat 500+1000=1500; pompa boş, fark yok
  (
    ad: '5a pompa boş',
    bozuk: 0,
    kart: [1000_00],
    teslim: [],
    sayilan: 500_00,
    pompa: null,
    net: 500_00,
    tahsilat: 1500_00,
    fark: null,
    yazi: 'Pompa satışı girilmedi',
  ),
  // aynısı, pompa 0: 1500-0=1500
  (
    ad: '5b pompa 0',
    bozuk: 0,
    kart: [1000_00],
    teslim: [],
    sayilan: 500_00,
    pompa: 0,
    net: 500_00,
    tahsilat: 1500_00,
    fark: 1500_00,
    yazi: '1.500,00 TL FAZLA',
  ),
  // net 1000-250,75=749,25; tahsilat 749,25+99,99=849,24; fark 0
  (
    ad: '6',
    bozuk: 250_75,
    kart: [99_99],
    teslim: [],
    sayilan: 1000_00,
    pompa: 849_24,
    net: 749_25,
    tahsilat: 849_24,
    fark: 0,
    yazi: 'TAM',
  ),
  // net 0+(1500+500)-0=2000; kart yok; 2000-2000=0
  (
    ad: '7',
    bozuk: 0,
    kart: [],
    teslim: [1500_00, 500_00],
    sayilan: 0,
    pompa: 2000_00,
    net: 2000_00,
    tahsilat: 2000_00,
    fark: 0,
    yazi: 'TAM',
  ),
  // net 0+0-100=-100; tahsilat -100; -100-0=-100
  (
    ad: '8 bozuk para da yok',
    bozuk: 100_00,
    kart: [],
    teslim: [],
    sayilan: 0,
    pompa: 0,
    net: -100_00,
    tahsilat: -100_00,
    fark: -100_00,
    yazi: '100,00 TL AÇIK',
  ),
  // net 100-100=0; tahsilat 0; 0-0=0
  (
    ad: '9 hiç satış yok',
    bozuk: 100_00,
    kart: [],
    teslim: [],
    sayilan: 100_00,
    pompa: 0,
    net: 0,
    tahsilat: 0,
    fark: 0,
    yazi: 'TAM',
  ),
  // net 750,01+1000-750=1000,01; kart 3x333,33=999,99; tahsilat 2000,00
  (
    ad: '10 kuruş toplamı',
    bozuk: 750_00,
    kart: [333_33, 333_33, 333_33],
    teslim: [1000_00],
    sayilan: 750_01,
    pompa: 2000_00,
    net: 1000_01,
    tahsilat: 2000_00,
    fark: 0,
    yazi: 'TAM',
  ),
  // M=99.999.999,99: net M+M=199.999.999,98; tahsilat 3M=299.999.999,97;
  // 3M-M=199.999.999,98
  (
    ad: '11 en büyük tutarlar',
    bozuk: 0,
    kart: [99999999_99],
    teslim: [99999999_99],
    sayilan: 99999999_99,
    pompa: 99999999_99,
    net: 199999999_98,
    tahsilat: 299999999_97,
    fark: 199999999_98,
    yazi: '199.999.999,98 TL FAZLA',
  ),
  // net 0-M=-M; tahsilat -M; -M-M=-199.999.999,98
  (
    ad: '12 en büyük açık',
    bozuk: 99999999_99,
    kart: [],
    teslim: [],
    sayilan: 0,
    pompa: 99999999_99,
    net: -99999999_99,
    tahsilat: -99999999_99,
    fark: -199999999_98,
    yazi: '199.999.999,98 TL AÇIK',
  ),
  // net 2500+3000-1000=4500; kart 4000; tahsilat 8500; 8500-8499,99=0,01
  (
    ad: '13 bir kuruş fazla',
    bozuk: 1000_00,
    kart: [2500_25, 1499_75],
    teslim: [3000_00],
    sayilan: 2500_00,
    pompa: 8499_99,
    net: 4500_00,
    tahsilat: 8500_00,
    fark: 1,
    yazi: '0,01 TL FAZLA',
  ),
  // aynısı; 8500-8500,01=-0,01
  (
    ad: '14 bir kuruş açık',
    bozuk: 1000_00,
    kart: [2500_25, 1499_75],
    teslim: [3000_00],
    sayilan: 2500_00,
    pompa: 8500_01,
    net: 4500_00,
    tahsilat: 8500_00,
    fark: -1,
    yazi: '0,01 TL AÇIK',
  ),
  // net 0,04+0,01-0,05=0; tahsilat 0,10; 0,10-0,09=0,01
  (
    ad: '15 yalnız kuruş',
    bozuk: 5,
    kart: [10],
    teslim: [1],
    sayilan: 4,
    pompa: 9,
    net: 0,
    tahsilat: 10,
    fark: 1,
    yazi: '0,01 TL FAZLA',
  ),
  // net 901,23+3456,78=4358,01-1234,56=3123,45; +7890,12=11013,57; -11000
  (
    ad: '16',
    bozuk: 1234_56,
    kart: [7890_12],
    teslim: [3456_78],
    sayilan: 901_23,
    pompa: 11000_00,
    net: 3123_45,
    tahsilat: 11013_57,
    fark: 13_57,
    yazi: '13,57 TL FAZLA',
  ),
  // net 645+5000-300=5345; kart 4000+3000,50+0,17=7000,67; 12345,67
  (
    ad: '17',
    bozuk: 300_00,
    kart: [4000_00, 3000_50, 17],
    teslim: [5000_00],
    sayilan: 645_00,
    pompa: 12345_67,
    net: 5345_00,
    tahsilat: 12345_67,
    fark: 0,
    yazi: 'TAM',
  ),
  // net 500+10000-500=10000; kart yok; 10000-10250,50=-250,50
  (
    ad: '18',
    bozuk: 500_00,
    kart: [],
    teslim: [10000_00],
    sayilan: 500_00,
    pompa: 10250_50,
    net: 10000_00,
    tahsilat: 10000_00,
    fark: -250_50,
    yazi: '250,50 TL AÇIK',
  ),
  // net 0+(200+300+500)-400=600; tahsilat 1600; fark 0
  (
    ad: '19 bütün nakit teslim',
    bozuk: 400_00,
    kart: [1000_00],
    teslim: [200_00, 300_00, 500_00],
    sayilan: 0,
    pompa: 1600_00,
    net: 600_00,
    tahsilat: 1600_00,
    fark: 0,
    yazi: 'TAM',
  ),
  // net 1000+500-2000=-500; tahsilat -500+750=250; fark 0
  (
    ad: '20 net nakit eksi ama tam',
    bozuk: 2000_00,
    kart: [750_00],
    teslim: [500_00],
    sayilan: 1000_00,
    pompa: 250_00,
    net: -500_00,
    tahsilat: 250_00,
    fark: 0,
    yazi: 'TAM',
  ),
  // net 1100+0-100=1000; kart 4x250=1000; 2000-1999=1
  (
    ad: '21 aynı tutarlı fişler',
    bozuk: 100_00,
    kart: [250_00, 250_00, 250_00, 250_00],
    teslim: [],
    sayilan: 1100_00,
    pompa: 1999_00,
    net: 1000_00,
    tahsilat: 2000_00,
    fark: 1_00,
    yazi: '1,00 TL FAZLA',
  ),
];

void main() {
  group('elle hesaplanmış örnek', () {
    for (final o in _ornekler) {
      test(o.ad, () {
        final g = Girdi(
          bozuk: o.bozuk,
          fisler: [for (final (i, k) in o.kart.indexed) (i % 3, k)],
          teslimler: [...o.teslim],
          yontem: Yontem.toplam,
          toplam: o.sayilan,
          pompa: o.pompa,
        );
        final h = vardiyaHesapla(detayYap(g));
        expect(h.netNakitKurus, o.net);
        expect(h.tahsilatKurus, o.tahsilat);
        expect(h.farkKurus, o.fark);
        expect(sonucYazisi(h.durum, h.farkKurus), o.yazi);
        // Bağımsız hesaplayıcının kendisi de elle bulunan sonuçla sınanır.
        final s = elleHesapla(g);
        expect(
          (s.net, s.tahsilat, s.fark, s.yazi),
          (
            o.net, o.tahsilat, o.fark, o.yazi, //
          ),
        );
      });
    }

    test('22 adetle sayım', () {
      // 3x200=600, 2x100=200, 1x50, 4x20=80, 5x10=50, 6x5=30 => 1010
      // madeni 7x5=35, 8x1=8, 9x0,50=4,50, 10x0,25=2,50 => 50
      // sayılan 1060; net 1060-60=1000; tahsilat 1000+500=1500; fark 0
      final h = vardiyaHesapla(
        detayYap(
          Girdi(
            bozuk: 60_00,
            fisler: [(1, 500_00)],
            adetler: [3, 2, 1, 4, 5, 6, 7, 8, 9, 10],
            yontem: Yontem.adet,
            pompa: 1500_00,
          ),
        ),
      );
      expect(h.sayilanNakitKurus, 1060_00);
      expect(h.netNakitKurus, 1000_00);
      expect(h.farkKurus, 0);
      expect(h.durum, SonucDurumu.tam);
    });

    test('23 nakit satış tahsilata ikinci kez eklenmez', () {
      // beklenen 100+5000-2000=3100; sayılan 3000
      // net 3000+2000-100=4900; tahsilat 4900; 4900-5000=-100
      final h = vardiyaHesapla(
        detayYap(
          Girdi(
            bozuk: 100_00,
            nakitler: [3500_00, 1500_00],
            teslimler: [2000_00],
            yontem: Yontem.toplam,
            toplam: 3000_00,
            pompa: 5000_00,
          ),
        ),
      );
      expect(h.beklenenNakitKurus, 3100_00);
      expect(h.netNakitKurus, 4900_00);
      expect(h.farkKurus, -100_00);
      expect(h.durum, SonucDurumu.acik);
    });

    test('24 satıştan çok teslim: beklenen nakit eksi olur', () {
      // beklenen 0+100-250=-150; net 0+250-0=250; 250-250=0
      final h = vardiyaHesapla(
        detayYap(
          Girdi(
            nakitler: [100_00],
            teslimler: [250_00],
            yontem: Yontem.toplam,
            toplam: 0,
            pompa: 250_00,
          ),
        ),
      );
      expect(h.beklenenNakitKurus, -150_00);
      expect(h.netNakitKurus, 250_00);
      expect(h.farkKurus, 0);
    });

    test('25 nakit sayılmamış ya da onay bekliyor: fark yok', () {
      for (final g in [
        Girdi(fisler: [(1, 100_00)], pompa: 50_00),
        Girdi(
          fisler: [(1, 100_00)],
          pompa: 50_00,
          yontem: Yontem.toplam,
          toplam: 70_00,
          toplamEski: true,
        ),
        Girdi(
          fisler: [(1, 100_00)],
          pompa: 50_00,
          yontem: Yontem.adet,
          adetler: [1, 0, 0, 0, 0, 0, 0, 0, 0, 0],
          adetEski: true,
        ),
      ]) {
        final h = vardiyaHesapla(detayYap(g));
        expect(h.kartToplamKurus, 100_00);
        expect(h.sayilanNakitKurus, isNull);
        expect(h.netNakitKurus, isNull);
        expect(h.tahsilatKurus, isNull);
        expect(h.farkKurus, isNull);
        expect(sonucYazisi(h.durum, h.farkKurus), 'Nakit sayılmadı');
      }
    });
  });
}
