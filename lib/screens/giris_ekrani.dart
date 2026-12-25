import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/hesap.dart';
import '../models/nakit.dart';
import '../models/para.dart';
import '../models/zaman.dart';
import '../providers/defter_provider.dart';
import '../widgets/ana_sayfa_dugmesi.dart';
import '../widgets/diyaloglar.dart';
import '../widgets/tema.dart';
import '../widgets/titresim.dart';
import '../widgets/tus_takimi.dart';
import 'ozet_ekrani.dart';
import 'unutulan_vardiya.dart';

/// Kaydın kendisi değil yeri tutulur; listeden düzeltilir ya da silinirse son
/// kayıt kutusu da değişir.
typedef _Yer = ({bool nakit, int id});

typedef _Kayit = ({
  String ad,
  Color renk,
  int kurus,

  /// Peş peşe aynı yere aynı tutar girildiyse uyarı, yoksa null.
  String? tekrar,
  Future<void> Function() sil,
});

/// Açık vardiyanın ana sayfası: önce tutar yazılır, sonra bankaya ya da Nakit'e
/// dokununca kaydedilir. Bankaların yeri vardiya içinde değişmez; el alıştığı yere basar.
class GirisEkrani extends StatefulWidget {
  const GirisEkrani({super.key});

  @override
  State<GirisEkrani> createState() => _GirisEkraniState();
}

class _GirisEkraniState extends State<GirisEkrani> {
  static const double _dugmeBoyu = 56;
  static const double _aralik = 8;
  static const double _bosluk = 14;

  /// Küçük ekranda tuşlar bundan fazla sıkışmaz; kart bölümü kayar.
  static const double _enAzTusBoyu = 54;

  String _giris = '';
  bool _mesgul = false;
  bool _uyari = false;

  /// Bu ekranda en son kaydedilen; yeni kayda ya da geri almaya kadar durur.
  _Yer? _son;
  int? _geriAlinan;
  int _kayitSayisi = 0;

  /// Kayıttan hemen sonraki dokunuş, aynı düğmeye yanlışlıkla iki kez basmaktır.
  final _sonKayittanBeri = Stopwatch();

  int get _kurus => paraAyristir(_giris) ?? 0;

  Future<void> _kaydet({
    required String ad,
    required Future<_Yer> Function(int kurus) ekle,
  }) async {
    if (_mesgul) return;
    final kurus = _kurus;
    if (kurus == 0) {
      if (_sonKayittanBeri.isRunning &&
          _sonKayittanBeri.elapsedMilliseconds < 600) {
        return;
      }
      titret();
      setState(() {
        _giris = '';
        _uyari = true;
      });
      return;
    }
    setState(() => _mesgul = true);
    try {
      if (alisilmadikTutarMi(kurus)) {
        titret();
        final eklensin = await onayla(
          context,
          baslik: paraBicimle(kurus),
          mesaj: '$ad\n\nAlışılmadık bir tutar. Doğru mu?',
          evet: 'Evet, ekle',
          hayir: 'Hayır',
        );
        if (!eklensin || !mounted) return;
      }
      // Tutar kutudan hemen alınır; kayıt sürerken yazılmaya başlanan yeni
      // tutarın ilk rakamları kayıt bitince silinmesin.
      final yazilan = _giris;
      setState(() => _giris = '');
      _Yer? yer;
      final oldu = await dene(context, () async => yer = await ekle(kurus));
      if (!mounted) return;
      if (!oldu) {
        if (_giris.isEmpty) setState(() => _giris = yazilan);
        return;
      }
      titret();
      _sonKayittanBeri
        ..reset()
        ..start();
      setState(() {
        _geriAlinan = null;
        _son = yer;
        _kayitSayisi++;
      });
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  /// Silinen tutar kutuya geri yazılır; yanlış bankaya basıldıysa doğrusuna
  /// dokunmak yeter. Yeni bir tutar yazılmaya başlandıysa ona dokunulmaz.
  Future<void> _geriAl(_Kayit son) async {
    if (_mesgul) return;
    setState(() => _mesgul = true);
    final oldu = await dene(context, son.sil);
    if (!mounted) return;
    setState(() {
      _mesgul = false;
      if (!oldu) return;
      _son = null;
      _geriAlinan = son.kurus;
      _uyari = false;
      if (_giris.isEmpty) _giris = kurustanGiris(son.kurus);
    });
  }

  _Kayit? _sonKayit(DefterProvider defter) {
    final son = _son;
    final detay = defter.acik;
    if (son == null || detay == null) return null;
    if (son.nakit) {
      for (final n in detay.nakitGirisleri) {
        if (n.id != son.id) continue;
        return (
          ad: 'Nakit',
          renk: nakitRengi,
          kurus: n.tutarKurus,
          tekrar: _tekrar(
            detay.nakitGirisleri
                .where((d) => d.tutarKurus == n.tutarKurus)
                .map((d) => d.saat),
            n.saat,
            'satış',
          ),
          sil: () => defter.nakitSil(n),
        );
      }
      return null;
    }
    for (final f in detay.fisler) {
      final kart = f.id == son.id ? defter.kart(f.kartId) : null;
      if (kart == null) continue;
      return (
        ad: kart.ad,
        renk: Color(kart.renk),
        kurus: f.tutarKurus,
        tekrar: _tekrar(
          detay.fisler
              .where(
                (d) => d.kartId == f.kartId && d.tutarKurus == f.tutarKurus,
              )
              .map((d) => d.saat),
          f.saat,
          'fiş',
        ),
        sil: () => defter.fisSil(f),
      );
    }
    return null;
  }

  /// Durdurmaz, yalnızca gösterir: aynı fiş unutulup yeniden yazılmış olabilir.
  static String? _tekrar(
    Iterable<DateTime> saatler,
    DateTime son,
    String birim,
  ) {
    final sayi = pesPeseSayisi(saatler, son);
    return sayi > 1 ? 'Aynısından $sayi. $birim' : null;
  }

  void _ozet() => Navigator.push<void>(
    context,
    MaterialPageRoute(builder: (_) => const OzetEkrani()),
  );

  /// Yazılıp kaydedilmemiş tutarla uygulamadan çıkılırken sorulur. Özet'e
  /// gidip dönünce tutar durduğu için orada sorulmaz.
  Future<void> _cik() async {
    if (_mesgul) return;
    final cikilsin = await onayla(
      context,
      baslik: paraBicimle(_kurus),
      mesaj: 'Bu tutarı kaydetmedin. Kaydetmeden çıkılsın mı?',
      evet: 'Çık',
      hayir: 'Kal',
    );
    if (cikilsin) await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final defter = context.watch<DefterProvider>();
    if (defter.acik == null) return const Scaffold();
    final kartlar = [
      for (final k in defter.kartlar)
        if (k.aktif) k,
    ];
    final vardiya = defter.acik!.vardiya;
    final hesap = defter.hesap!;
    final soluk = _kurus == 0;

    return PopScope(
      canPop: !_mesgul && _kurus == 0,
      onPopInvokedWithResult: (cikti, _) {
        if (!cikti) _cik();
      },
      child: UnutulanVardiyaDenetimi(
        sorulabilir: soluk && !_mesgul,
        child: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Yeniden açılan vardiyaya bugünün fişleri yazılmasın.
                  if (vardiya.bitis != null)
                    _EskiVardiyaSeridi(vardiya.baslangic),
                  _ToplamSatiri(
                    kart:
                        '${hesap.fisAdedi} fiş · '
                        '${paraBicimle(hesap.kartToplamKurus)}',
                    nakit:
                        '${hesap.alinanNakit.adet} satış · '
                        '${paraBicimle(hesap.alinanNakit.kurus)}',
                  ),
                  const SizedBox(height: 4),
                  GirisGostergesi(giris: _giris, uyari: _uyari, boy: 56),
                  const SizedBox(height: 6),
                  TweenAnimationBuilder<double>(
                    key: ValueKey(_kayitSayisi),
                    tween: Tween(begin: _kayitSayisi == 0 ? 1 : 1.05, end: 1),
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOut,
                    builder: (_, olcek, kutu) =>
                        Transform.scale(scale: olcek, child: kutu),
                    child: _SonKutusu(
                      son: _sonKayit(defter),
                      geriAlinan: _geriAlinan,
                      onGeriAl: _geriAl,
                    ),
                  ),
                  const SizedBox(height: 6),
                  HazirTutarlar(
                    onSec: (kurus) => setState(() {
                      _uyari = false;
                      _giris = kurustanGiris(kurus);
                    }),
                  ),
                  const SizedBox(height: 4),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, sinir) {
                        final satir = (kartlar.length / 3).ceil();
                        final boy = satir * (_dugmeBoyu + _aralik);
                        final kalan =
                            sinir.maxHeight - _bosluk - 4 * _enAzTusBoyu;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: TusTakimi(
                                onTus: (tus) => setState(() {
                                  _uyari = false;
                                  _giris = tutarTusBas(_giris, tus);
                                }),
                              ),
                            ),
                            // Tuşlarla bankalar arasında basılmayan boşluk: "0"a
                            // uzanan parmak yarım tutarı kaydetmesin.
                            const SizedBox(height: _bosluk),
                            SizedBox(
                              height: min(boy, max(_dugmeBoyu, kalan)),
                              child: GridView.builder(
                                padding: EdgeInsets.zero,
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 3,
                                      mainAxisSpacing: _aralik,
                                      crossAxisSpacing: _aralik,
                                      mainAxisExtent: _dugmeBoyu,
                                    ),
                                itemCount: kartlar.length,
                                itemBuilder: (context, i) {
                                  final kart = kartlar[i];
                                  final id = kart.id!;
                                  return _HedefDugmesi(
                                    ad: kart.ad,
                                    renk: Color(kart.renk),
                                    soluk: soluk,
                                    onTap: () => _kaydet(
                                      ad: kart.ad,
                                      ekle: (k) async {
                                        final fis = await defter.fisEkle(id, k);
                                        return (nakit: false, id: fis.id);
                                      },
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      DarDugme(
                        simge: Icons.list_alt,
                        yazi: 'Özet',
                        onPressed: _ozet,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: SizedBox(
                          height: 72,
                          child: _HedefDugmesi(
                            ad: 'Nakit',
                            renk: nakitRengi,
                            soluk: soluk,
                            onTap: () => _kaydet(
                              ad: 'Nakit',
                              ekle: (k) async {
                                await defter.nakitEkle(NakitTuru.giris, k);
                                final kayit = defter.acik!.nakitGirisleri
                                    .reduce((a, b) => a.id > b.id ? a : b);
                                return (nakit: true, id: kayit.id);
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Geçmişten yeniden açılmış vardiyada, girişlerin hangi güne yazıldığı.
class _EskiVardiyaSeridi extends StatelessWidget {
  const _EskiVardiyaSeridi(this.baslangic);

  final DateTime baslangic;

  @override
  Widget build(BuildContext context) => Container(
    height: 32,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: const Color(0xFFFF9800),
      borderRadius: BorderRadius.circular(8),
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        '${gunAyBicimle(baslangic)} vardiyası açık',
        key: const Key('eskiVardiya'),
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: Colors.black,
        ),
      ),
    ),
  );
}

/// Kart ve nakit toplamını hep gösteren ince satır. Düğme değildir.
class _ToplamSatiri extends StatelessWidget {
  const _ToplamSatiri({required this.kart, required this.nakit});

  final String kart;
  final String nakit;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 40,
    child: Row(
      spacing: 12,
      children: [
        for (final (anahtar, yazi) in [
          ('kartToplami', kart),
          ('nakitSatisi', nakit),
        ])
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                yazi,
                key: Key(anahtar),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Banka ya da Nakit düğmesi. Tutar yazılmadan soluk durur.
class _HedefDugmesi extends StatelessWidget {
  const _HedefDugmesi({
    required this.ad,
    required this.renk,
    required this.soluk,
    required this.onTap,
  });

  final String ad;
  final Color renk;
  final bool soluk;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: soluk ? 0.45 : 1,
    child: Material(
      color: renk,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: Theme.of(context).brightness == Brightness.dark
            ? const BorderSide(color: Colors.white38, width: 1.5)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                ad,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: ustYazi(renk),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Son kaydı bankasının renginde ve adıyla gösterir; yanlış banka hemen fark
/// edilsin. Aynı kayıt peş peşe girildiyse sarıya döner, bankanın rengi
/// solunda şerit olarak kalır.
class _SonKutusu extends StatelessWidget {
  const _SonKutusu({
    required this.son,
    required this.geriAlinan,
    required this.onGeriAl,
  });

  final _Kayit? son;
  final int? geriAlinan;
  final ValueChanged<_Kayit> onGeriAl;

  @override
  Widget build(BuildContext context) {
    final son = this.son;
    final geriAlinan = this.geriAlinan;
    // Yeri boş durur; ilk kayıtta tuşlar kayıp parmağın altından kaçmasın.
    if (son == null && geriAlinan == null) return const SizedBox(height: 56);
    final tekrar = son?.tekrar;
    final zemin = tekrar != null ? tekrarRengi : son?.renk;
    final renk = zemin == null ? null : ustYazi(zemin);
    return Container(
      height: 56,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: zemin ?? Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          if (tekrar != null)
            Container(width: 10, height: 56, color: son!.renk),
          SizedBox(width: tekrar != null ? 8 : 14),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    son != null
                        ? '✓ ${son.ad} · ${paraBicimle(son.kurus)}'
                        : '${paraBicimle(geriAlinan!)} geri alındı',
                    key: const Key('sonKayit'),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: renk,
                    ),
                  ),
                  if (tekrar != null)
                    Text(
                      tekrar,
                      key: const Key('tekrar'),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: renk,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (son != null)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: renk),
              onPressed: () => onGeriAl(son),
              icon: const Icon(Icons.undo),
              label: const Text('Geri Al'),
            ),
        ],
      ),
    );
  }
}
