/// Uygulamadan bağımsız hesaplayıcı. Yalnızca yazılı kurallardan yazıldı ve
/// bilerek uygulamanın HİÇBİR dosyasını import etmez:
///
///   net nakit = sayılan nakit + teslimler - başlangıç bozuk parası
///   tahsilat  = net nakit + kart fişleri
///   fark      = tahsilat - pompa satışı (eksi AÇIK, artı FAZLA, sıfır TAM)
///   beklenen  = bozuk para + nakit satışlar - teslimler
library;

import 'dart:math';

/// 99.999.999,99 TL
const enBuyuk = 9999999999;

/// 200, 100, 50, 20, 10, 5 TL banknot; 5, 1, 0,50, 0,25 TL madeni.
const paraDegerleri = [20000, 10000, 5000, 2000, 1000, 500, 500, 100, 50, 25];

enum Yontem { adet, toplam }

class Girdi {
  Girdi({
    this.bozuk = 0,
    List<(int, int)>? fisler,
    List<int>? nakitler,
    List<int>? teslimler,
    List<int>? adetler,
    this.toplam,
    this.yontem,
    this.adetEski = false,
    this.toplamEski = false,
    this.pompa,
  }) : fisler = fisler ?? [],
       nakitler = nakitler ?? [],
       teslimler = teslimler ?? [],
       adetler = adetler ?? List.filled(paraDegerleri.length, 0);

  int bozuk;

  /// (kart, kuruş)
  List<(int, int)> fisler;
  List<int> nakitler;
  List<int> teslimler;

  /// [paraDegerleri] sırasıyla.
  List<int> adetler;
  int? toplam;

  /// null: nakit sayılmadı.
  Yontem? yontem;

  /// Sayım girildikten sonra nakit değişti ve sayım yeniden onaylanmadı.
  bool adetEski;
  bool toplamEski;
  int? pompa;

  bool get bekliyor => switch (yontem) {
    null => false,
    Yontem.adet => adetEski,
    Yontem.toplam => toplamEski,
  };

  @override
  String toString() =>
      'bozuk=$bozuk fisler=$fisler nakitler=$nakitler teslimler=$teslimler '
      'adetler=$adetler toplam=$toplam yontem=$yontem adetEski=$adetEski '
      'toplamEski=$toplamEski pompa=$pompa';
}

class Sonuc {
  int kartToplam = 0;
  int nakitSatis = 0;
  int teslim = 0;
  int beklenen = 0;
  Map<int, (int adet, int kurus)> kartlar = {};

  /// Sayılmadıysa ya da yeniden onay bekliyorsa null.
  int? sayilan;
  int? net;
  int? tahsilat;

  /// Pompa satışı boşsa da null.
  int? fark;
  String yazi = '';
}

Sonuc elleHesapla(Girdi g) {
  final s = Sonuc();
  for (final (kart, kurus) in g.fisler) {
    s.kartToplam += kurus;
    final (adet, toplam) = s.kartlar[kart] ?? (0, 0);
    s.kartlar[kart] = (adet + 1, toplam + kurus);
  }
  for (final n in g.nakitler) {
    s.nakitSatis += n;
  }
  for (final t in g.teslimler) {
    s.teslim += t;
  }
  s.beklenen = g.bozuk + s.nakitSatis - s.teslim;

  if (g.yontem == null || g.bekliyor) {
    s.yazi = 'Nakit sayılmadı';
    return s;
  }
  var sayilan = 0;
  if (g.yontem == Yontem.adet) {
    for (var i = 0; i < paraDegerleri.length; i++) {
      sayilan += paraDegerleri[i] * g.adetler[i];
    }
  } else {
    sayilan = g.toplam!;
  }
  s.sayilan = sayilan;
  s.net = sayilan + s.teslim - g.bozuk;
  s.tahsilat = s.net! + s.kartToplam;
  if (g.pompa == null) {
    s.yazi = 'Pompa satışı girilmedi';
    return s;
  }
  final fark = s.fark = s.tahsilat! - g.pompa!;
  if (fark < 0) s.yazi = '${tlYaz(-fark)} AÇIK';
  if (fark > 0) s.yazi = '${tlYaz(fark)} FAZLA';
  if (fark == 0) s.yazi = 'TAM';
  return s;
}

/// Ayrı yazılmış biçimleyici: 125050 -> "1.250,50 TL"
String tlYaz(int kurus) {
  final eksi = kurus < 0;
  var r = (eksi ? -kurus : kurus).toString();
  while (r.length < 3) {
    r = '0$r';
  }
  var lira = r.substring(0, r.length - 2);
  final parcalar = <String>[];
  while (lira.length > 3) {
    parcalar.insert(0, lira.substring(lira.length - 3));
    lira = lira.substring(0, lira.length - 3);
  }
  parcalar.insert(0, lira);
  return '${eksi ? '-' : ''}${parcalar.join('.')},'
      '${r.substring(r.length - 2)} TL';
}

class AySonucu {
  int vardiya = 0;
  int kart = 0;
  int nakit = 0;
  int acik = 0;
  int fazla = 0;
  int farksiz = 0;
  Map<int, (int adet, int kurus)> kartlar = {};
}

/// Vardiya başladığı aya aittir; açık vardiya sayılmaz.
AySonucu ayHesapla(
  Iterable<({DateTime baslangic, bool acik, Girdi girdi})> vardiyalar,
  int yil,
  int ay,
) {
  final a = AySonucu();
  for (final v in vardiyalar) {
    if (v.acik || v.baslangic.year != yil || v.baslangic.month != ay) continue;
    final s = elleHesapla(v.girdi);
    a.vardiya++;
    a.kart += s.kartToplam;
    a.nakit += s.net!;
    s.kartlar.forEach((kart, t) {
      final (adet, kurus) = a.kartlar[kart] ?? (0, 0);
      a.kartlar[kart] = (adet + t.$1, kurus + t.$2);
    });
    final fark = s.fark;
    if (fark == null) {
      a.farksiz++;
    } else if (fark < 0) {
      a.acik += -fark;
    } else {
      a.fazla += fark;
    }
  }
  return a;
}

/// 1 kuruş, en büyük tutar, kuruşlu, yuvarlak ve çok büyük tutarlar.
int rastgeleTutar(Random r) => switch (r.nextInt(9)) {
  0 => 1,
  1 => enBuyuk,
  2 => enBuyuk - r.nextInt(100),
  3 => 1 + r.nextInt(100),
  4 => (1 + r.nextInt(5000)) * 100,
  5 => (1 + r.nextInt(99999998)) * 100 + r.nextInt(100),
  _ => 1 + r.nextInt(1000000),
};

int sifirOlabilen(Random r) => r.nextInt(5) == 0 ? 0 : rastgeleTutar(r);

int rastgeleAdet(Random r) => switch (r.nextInt(6)) {
  0 || 1 => 0,
  2 => 9999,
  _ => r.nextInt(60),
};

Girdi rastgeleGirdi(Random r) {
  final g = Girdi(
    bozuk: sifirOlabilen(r),
    fisler: [
      for (var i = r.nextInt(12); i > 0; i--)
        (1 + r.nextInt(4), sifirOlabilen(r)),
    ],
    nakitler: [for (var i = r.nextInt(6); i > 0; i--) sifirOlabilen(r)],
    teslimler: [for (var i = r.nextInt(5); i > 0; i--) sifirOlabilen(r)],
    adetler: [for (final _ in paraDegerleri) rastgeleAdet(r)],
    toplam: sifirOlabilen(r),
    yontem: switch (r.nextInt(12)) {
      0 => null,
      < 6 => Yontem.adet,
      _ => Yontem.toplam,
    },
    adetEski: r.nextInt(10) == 0,
    toplamEski: r.nextInt(10) == 0,
  );
  // TAM ve 1 kuruşluk farklar rastgele çıkmaz; bilerek üretilir.
  final tahsilat = elleHesapla(g).tahsilat;
  g.pompa = switch (r.nextInt(6)) {
    0 => null,
    1 when tahsilat != null && tahsilat >= 0 => tahsilat,
    2 when tahsilat != null && tahsilat >= 1 => tahsilat - 1 + r.nextInt(3),
    _ => sifirOlabilen(r),
  };
  return g;
}
