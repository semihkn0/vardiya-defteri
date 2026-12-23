import 'package:flutter_test/flutter_test.dart';
import 'package:vardiya_defteri/models/fis.dart';
import 'package:vardiya_defteri/models/hesap.dart';
import 'package:vardiya_defteri/models/nakit.dart';
import 'package:vardiya_defteri/models/ozet_metni.dart';
import 'package:vardiya_defteri/models/vardiya.dart';
import 'package:vardiya_defteri/models/vardiya_detayi.dart';

import 'bagimsiz_hesap.dart';

/// Bağımsız girdiyi uygulamanın nesnelerine çevirir. Hesap yapmaz.
VardiyaDetayi detayYap(Girdi g) {
  final saat = DateTime(2026, 12, 23, 22);
  var id = 0;
  List<NakitKaydi> nakit(NakitTuru tur, List<int> tutarlar) => [
    for (final t in tutarlar)
      NakitKaydi(tur: tur, id: ++id, vardiyaId: 1, tutarKurus: t, saat: saat),
  ];
  return VardiyaDetayi(
    vardiya: Vardiya(
      id: 1,
      baslangic: saat,
      bitis: saat,
      baslangicBozukKurus: g.bozuk,
      pompaSatisKurus: g.pompa,
      sayimYontemi: switch (g.yontem) {
        null => null,
        Yontem.adet => SayimYontemi.adet,
        Yontem.toplam => SayimYontemi.toplam,
      },
      sayilanToplamKurus: g.toplam,
      sayimBekliyor: g.bekliyor,
      durum: VardiyaDurumu.kapali,
    ),
    fisler: [
      for (final (kart, kurus) in g.fisler)
        Fis(
          id: ++id,
          vardiyaId: 1,
          kartId: kart,
          tutarKurus: kurus,
          saat: saat,
        ),
    ],
    nakitGirisleri: nakit(NakitTuru.giris, g.nakitler),
    teslimler: nakit(NakitTuru.teslim, g.teslimler),
    sayimlar: [
      for (var i = 0; i < paraBirimleri.length; i++)
        if (g.adetler[i] > 0)
          NakitSayim(birim: paraBirimleri[i], adet: g.adetler[i]),
    ],
  );
}

/// Uygulamanın sonucunu bağımsız hesapla kuruşu kuruşuna karşılaştırır.
void karsilastir(VardiyaDetayi detay, Girdi g, String nerede) {
  final h = vardiyaHesapla(detay);
  final s = elleHesapla(g);
  final neden = '$nerede\nGİRDİ: $g';
  void esit(String ad, Object? uygulama, Object? bagimsiz) =>
      expect(uygulama, bagimsiz, reason: '$ad — $neden');
  esit('kart toplamı', h.kartToplamKurus, s.kartToplam);
  esit('fiş adedi', h.fisAdedi, g.fisler.length);
  esit('kartlar', {
    for (final MapEntry(:key, :value) in h.kartlar.entries)
      key: (value.adet, value.kurus),
  }, s.kartlar);
  esit('nakit satış', h.alinanNakit.kurus, s.nakitSatis);
  esit('nakit satış adedi', h.alinanNakit.adet, g.nakitler.length);
  esit('teslim', h.teslimKurus, s.teslim);
  esit('bozuk', h.baslangicBozukKurus, g.bozuk);
  esit('beklenen nakit', h.beklenenNakitKurus, s.beklenen);
  esit('sayılan', h.sayilanNakitKurus, s.sayilan);
  esit('net nakit', h.netNakitKurus, s.net);
  esit('tahsilat', h.tahsilatKurus, s.tahsilat);
  esit('pompa', h.pompaSatisKurus, g.pompa);
  esit('fark', h.farkKurus, s.fark);
  esit('sonuç yazısı', sonucYazisi(h.durum, h.farkKurus), s.yazi);
}
