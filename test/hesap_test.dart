import 'package:flutter_test/flutter_test.dart';
import 'package:vardiya_defteri/models/fis.dart';
import 'package:vardiya_defteri/models/hazir_kartlar.dart';
import 'package:vardiya_defteri/models/hesap.dart';
import 'package:vardiya_defteri/models/kart.dart';
import 'package:vardiya_defteri/models/nakit.dart';
import 'package:vardiya_defteri/models/ozet_metni.dart';
import 'package:vardiya_defteri/models/vardiya.dart';
import 'package:vardiya_defteri/models/vardiya_detayi.dart';
import 'package:vardiya_defteri/models/zaman.dart';

final _baslangic = DateTime(2026, 12, 23, 22);

VardiyaDetayi _detay({
  int bozuk = 0,
  int? pompa,
  SayimYontemi? yontem = SayimYontemi.toplam,
  int? sayilan = 0,
  Map<int, List<int>> fisler = const {},
  List<int> teslimler = const [],
  List<int> nakitler = const [],
  List<NakitSayim> sayimlar = const [],
  VardiyaDurumu durum = VardiyaDurumu.kapali,
}) {
  var id = 0;
  List<NakitKaydi> nakit(NakitTuru tur, List<int> tutarlar) => [
    for (final tutar in tutarlar)
      NakitKaydi(
        tur: tur,
        id: ++id,
        vardiyaId: 1,
        tutarKurus: tutar,
        saat: _baslangic,
      ),
  ];
  return VardiyaDetayi(
    vardiya: Vardiya(
      id: 1,
      baslangic: _baslangic,
      bitis: DateTime(2026, 12, 24, 6, 5),
      baslangicBozukKurus: bozuk,
      pompaSatisKurus: pompa,
      sayimYontemi: yontem,
      sayilanToplamKurus: sayilan,
      durum: durum,
    ),
    fisler: [
      for (final MapEntry(key: kart, value: tutarlar) in fisler.entries)
        for (final tutar in tutarlar)
          Fis(
            id: ++id,
            vardiyaId: 1,
            kartId: kart,
            tutarKurus: tutar,
            saat: _baslangic,
          ),
    ],
    teslimler: nakit(NakitTuru.teslim, teslimler),
    nakitGirisleri: nakit(NakitTuru.giris, nakitler),
    sayimlar: sayimlar,
  );
}

void main() {
  group('fark', () {
    test('açık', () {
      final h = vardiyaHesapla(
        _detay(
          sayilan: 10000,
          fisler: {
            1: [20000],
          },
          pompa: 45000,
        ),
      );
      expect(h.farkKurus, -15000);
      expect(h.durum, SonucDurumu.acik);
      expect(sonucYazisi(h.durum, h.farkKurus), '150,00 TL AÇIK');
    });

    test('fazla', () {
      final h = vardiyaHesapla(
        _detay(
          sayilan: 10000,
          fisler: {
            1: [20000],
          },
          pompa: 29999,
        ),
      );
      expect(h.farkKurus, 1);
      expect(h.durum, SonucDurumu.fazla);
      expect(sonucYazisi(h.durum, h.farkKurus), '0,01 TL FAZLA');
    });

    test('tam', () {
      final h = vardiyaHesapla(
        _detay(
          sayilan: 10000,
          fisler: {
            1: [20000],
          },
          pompa: 30000,
        ),
      );
      expect(h.farkKurus, 0);
      expect(h.durum, SonucDurumu.tam);
      expect(sonucYazisi(h.durum, h.farkKurus), 'TAM');
    });

    test('pompa satışı boşsa fark hesaplanmaz', () {
      final h = vardiyaHesapla(_detay(sayilan: 10000));
      expect(h.tahsilatKurus, 10000);
      expect(h.farkKurus, isNull);
      expect(h.durum, SonucDurumu.pompaGirilmedi);
      expect(sonucYazisi(h.durum, h.farkKurus), 'Pompa satışı girilmedi');
    });

    test('pompa satışı 0 girilmişse boş sayılmaz', () {
      final h = vardiyaHesapla(_detay(sayilan: 10000, pompa: 0));
      expect(h.durum, SonucDurumu.fazla);
    });

    test('nakit sayılmadıysa 0 varsayılıp açık gösterilmez', () {
      final h = vardiyaHesapla(
        _detay(yontem: null, sayilan: null, pompa: 50000),
      );
      expect(h.farkKurus, isNull);
      expect(h.durum, SonucDurumu.nakitSayilmadi);
    });
  });

  test('bozuk para ve ara teslim hesaba katılır', () {
    final h = vardiyaHesapla(
      _detay(
        bozuk: 50000,
        sayilan: 175050,
        teslimler: [300000, 200000],
        fisler: {
          1: [100000, 50025],
          2: [74975],
        },
        pompa: 850050,
      ),
    );
    // 1.750,50 + 5.000,00 - 500,00
    expect(h.netNakitKurus, 625050);
    expect(h.kart(1).adet, 2);
    expect(h.kart(1).kurus, 150025);
    expect(h.kart(3).adet, 0);
    expect(h.kartToplamKurus, 225000);
    expect(h.tahsilatKurus, 850050);
    expect(h.durum, SonucDurumu.tam);
  });

  test('sayılan nakit bozuk paradan azsa net nakit eksiye düşer', () {
    final h = vardiyaHesapla(_detay(bozuk: 50000, sayilan: 20000, pompa: 0));
    expect(h.netNakitKurus, -30000);
    expect(h.durum, SonucDurumu.acik);
  });

  test('adetle sayımda 5 TL banknot ve madeni para ayrı tutulur', () {
    final detay = _detay(
      yontem: SayimYontemi.adet,
      sayilan: 999999, // eski doğrudan toplam; adet yönteminde yok sayılır
      sayimlar: const [
        NakitSayim(birim: ParaBirimi(ParaTuru.banknot, 20000), adet: 3),
        NakitSayim(birim: ParaBirimi(ParaTuru.banknot, 500), adet: 2),
        NakitSayim(birim: ParaBirimi(ParaTuru.madeni, 500), adet: 4),
        NakitSayim(birim: ParaBirimi(ParaTuru.madeni, 25), adet: 3),
      ],
    );
    expect(vardiyaHesapla(detay).sayilanNakitKurus, 60000 + 1000 + 2000 + 75);
    expect(detay.adet(const ParaBirimi(ParaTuru.madeni, 500)), 4);
    expect(detay.adet(const ParaBirimi(ParaTuru.banknot, 500)), 2);
  });

  test('girilen nakitten elde olması gereken bulunur', () {
    final h = vardiyaHesapla(
      _detay(
        bozuk: 5000,
        nakitler: [100000, 25050],
        teslimler: [80000],
        sayilan: 50050,
        fisler: {
          1: [10000],
        },
        pompa: 135050,
      ),
    );
    expect(h.alinanNakit.adet, 2);
    expect(h.beklenenNakitKurus, 50050);
    // Sayım tutunca net nakit, girilen nakit satışların toplamına eşittir.
    expect(h.netNakitKurus, h.alinanNakit.kurus);
    expect(h.durum, SonucDurumu.tam);
  });

  test('girilen nakit iki kez sayılmaz, sayım esas alınır', () {
    final h = vardiyaHesapla(
      _detay(nakitler: [100000], sayilan: 90000, pompa: 100000),
    );
    expect(h.tahsilatKurus, 90000);
    expect(h.farkKurus, -10000);
  });

  test('uzun açık kalan vardiya', () {
    final bas = DateTime(2026, 12, 23, 22);
    Vardiya v({DateTime? bitis}) => Vardiya(
      id: 1,
      baslangic: bas,
      bitis: bitis,
      baslangicBozukKurus: 0,
      durum: VardiyaDurumu.acik,
    );
    bool sor(int saat, {int? son, DateTime? bitis}) => uzunVardiyaMi(
      v(bitis: bitis),
      simdi: bas.add(Duration(hours: saat)),
      sonSorulan: son == null ? null : bas.add(Duration(hours: son)),
    );
    expect(sor(13), isFalse);
    expect(sor(14), isTrue);
    expect(sor(20, son: 14), isFalse);
    expect(sor(26, son: 14), isTrue);
    // Telefonun saati geri gitmişse sorulmaz.
    expect(sor(-48), isFalse);
    // Geçmişten yeniden açılan vardiyada açıldığı andan 2 saat sonra sorulur.
    final bitis = bas.add(const Duration(hours: 8));
    expect(sor(200, bitis: bitis), isTrue);
    expect(sor(201, son: 200, bitis: bitis), isFalse);
    expect(sor(202, son: 200, bitis: bitis), isTrue);
  });

  test('iki dakika içindeki aynı fiş yakalanır', () {
    final fisler = _detay(
      fisler: {
        1: [50000],
      },
    ).fisler;
    bool tekrar(int kart, int tutar, Duration sonra) => tekrarFisMi(
      fisler,
      kartId: kart,
      tutarKurus: tutar,
      simdi: _baslangic.add(sonra),
    );
    expect(tekrar(1, 50000, const Duration(seconds: 30)), isTrue);
    expect(tekrar(1, 50000, const Duration(minutes: 2)), isTrue);
    expect(tekrar(1, 50000, const Duration(minutes: 2, seconds: 1)), isFalse);
    expect(tekrar(1, 50001, Duration.zero), isFalse);
    expect(tekrar(2, 50000, Duration.zero), isFalse);
  });

  test('aylık özet açık ve fazlayı ayrı toplar', () {
    final ozet = aylikOzetHesapla([
      _detay(
        sayilan: 10000,
        fisler: {
          1: [5000],
        },
        pompa: 20000,
      ), // 50 açık
      _detay(
        sayilan: 10000,
        fisler: {
          1: [5000],
          2: [700],
        },
        pompa: 12700,
      ), // 30 fazla
      _detay(
        sayilan: 4000,
        fisler: {
          2: [300],
        },
      ), // pompa yok
      _detay(
        sayilan: 99999,
        pompa: 1,
        durum: VardiyaDurumu.acik,
      ), // dahil değil
    ]);
    expect(ozet.vardiyaSayisi, 3);
    expect(ozet.kartlar[1]!.kurus, 10000);
    expect(ozet.kartlar[2]!.adet, 2);
    expect(ozet.kartToplamKurus, 11000);
    expect(ozet.nakitKurus, 24000);
    expect(ozet.acikKurus, 5000);
    expect(ozet.fazlaKurus, 3000);
    expect(ozet.netFarkKurus, -2000);
    expect(ozet.farksizVardiya, 1);
  });

  test('gece yarısından sonraki kayıtta gün de yazılır', () {
    expect(kayitSaati(DateTime(2026, 12, 23, 23, 5), _baslangic), '23:05');
    expect(
      kayitSaati(DateTime(2026, 12, 24, 1, 20), _baslangic),
      '01:20 (24.12)',
    );
    expect(
      vardiyaAraligi(_baslangic, DateTime(2026, 12, 24, 6, 5)),
      '23.12.2026 22:00 – 06:05 (24.12)',
    );
  });

  test('paylaşım metni', () {
    final metin = vardiyaOzetMetni(
      _detay(
        bozuk: 50000,
        sayilan: 60000,
        teslimler: [100000],
        fisler: {
          1: [125050],
        },
        pompa: 250050,
      ),
      const [
        Kart(id: 1, ad: 'Paro', renk: 0),
        Kart(id: 2, ad: 'Boş Kart', renk: 0),
      ],
    );
    expect(metin, contains('Paro: 1 fiş, 1.250,50 TL'));
    expect(metin, isNot(contains('Boş Kart')));
    expect(metin, contains('Net nakit: 1.100,00 TL'));
    expect(metin, contains('SONUÇ: 150,00 TL AÇIK'));
  });

  group('hazır kartlar', () {
    final hepsi = [for (final g in hazirKartGruplari.values) ...g];

    test('varsayılan kartların renkleri farklı', () {
      final kartlar = kartlariHazirla(varsayilanKartlar);
      expect(kartlar, hasLength(8));
      expect({for (final k in kartlar) k.renk}, hasLength(8));
    });

    test('listedeki her bankanın kendi rengi var', () {
      expect(hepsi.where((k) => k.renk == null), isEmpty);
      expect({for (final k in hepsi) k.renk}, hasLength(hepsi.length));
    });

    test('ona kadar seçimde renkler çakışmaz', () {
      final kartlar = kartlariHazirla(hepsi.take(10));
      expect({for (final k in kartlar) k.renk}, hasLength(10));
      expect([for (final k in kartlar) k.sira], List.generate(10, (i) => i));
    });

    test('aynı bankadan ikinci POS numaralanır', () {
      final yeni = kartlariHazirla(
        const [HazirKart('Akbank')],
        mevcut: const [Kart(id: 1, ad: 'Akbank', renk: 0xFF1565C0, sira: 4)],
      ).single;
      expect(yeni.ad, 'Akbank 2');
      expect(yeni.sira, 5);
      expect(yeni.renk, isNot(0xFF1565C0));
    });
  });

  test('alışılmadık tutar sınırları', () {
    expect(alisilmadikTutarMi(4999), isTrue);
    expect(alisilmadikTutarMi(5000), isFalse);
    expect(alisilmadikTutarMi(999999), isFalse);
    expect(alisilmadikTutarMi(1000000), isTrue);
  });
}
