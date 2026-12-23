import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/hesap.dart';
import '../models/nakit.dart';
import '../models/para.dart';
import '../providers/defter_provider.dart';
import '../widgets/ana_sayfa_dugmesi.dart';
import '../widgets/diyaloglar.dart';
import '../widgets/tema.dart';
import '../widgets/tus_takimi.dart';
import 'nakit_giris_ekrani.dart';

typedef _Kayit = ({
  String ad,
  Color renk,
  int kurus,
  Future<void> Function() sil,
});

/// Önce tutarın yazıldığı, sonra bankaya ya da Nakit'e dokununca kaydedilen
/// ekran. Bankaların yeri vardiya içinde değişmez; el alıştığı yere basar.
class HizliGirisEkrani extends StatefulWidget {
  const HizliGirisEkrani({super.key});

  @override
  State<HizliGirisEkrani> createState() => _HizliGirisEkraniState();
}

class _HizliGirisEkraniState extends State<HizliGirisEkrani> {
  static const double _dugmeBoyu = 56;
  static const double _aralik = 8;

  String _giris = '';
  bool _mesgul = false;
  bool _uyari = false;

  /// Bu ekranda en son kaydedilen; yeni kayda ya da geri almaya kadar durur.
  _Kayit? _son;
  int? _geriAlinan;
  int _kayitSayisi = 0;

  /// Kayıttan hemen sonraki dokunuş, aynı düğmeye yanlışlıkla iki kez basmaktır.
  final _sonKayittanBeri = Stopwatch();

  int get _kurus => paraAyristir(_giris) ?? 0;

  Future<void> _kaydet({
    required String ad,
    required Color renk,
    required bool Function(int kurus) tekrarMi,
    required Future<Future<void> Function()> Function(int kurus) ekle,
  }) async {
    if (_mesgul) return;
    final kurus = _kurus;
    if (kurus == 0) {
      if (_sonKayittanBeri.isRunning &&
          _sonKayittanBeri.elapsedMilliseconds < 600) {
        return;
      }
      HapticFeedback.heavyImpact();
      setState(() {
        _giris = '';
        _uyari = true;
      });
      return;
    }
    setState(() => _mesgul = true);
    try {
      final soru = tekrarMi(kurus)
          ? 'Bunu az önce girdin, yine de eklensin mi?'
          : alisilmadikTutarMi(kurus)
          ? 'Alışılmadık bir tutar. Doğru mu?'
          : null;
      if (soru != null) {
        HapticFeedback.heavyImpact();
        final eklensin = await onayla(
          context,
          baslik: paraBicimle(kurus),
          mesaj: '$ad\n\n$soru',
          evet: 'Evet, ekle',
          hayir: 'Hayır',
        );
        if (!eklensin || !mounted) return;
      }
      Future<void> Function()? sil;
      final oldu = await dene(context, () async => sil = await ekle(kurus));
      if (!oldu || !mounted) return;
      HapticFeedback.mediumImpact();
      _sonKayittanBeri
        ..reset()
        ..start();
      setState(() {
        _giris = '';
        _geriAlinan = null;
        _son = (ad: ad, renk: renk, kurus: kurus, sil: sil!);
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

  /// Yazılıp kaydedilmemiş tutar sessizce kaybolmasın.
  Future<bool> _cikilsinMi() async {
    if (_mesgul) return false;
    if (_kurus == 0) return true;
    return onayla(
      context,
      baslik: paraBicimle(_kurus),
      mesaj: 'Bu tutarı kaydetmedin. Kaydetmeden çıkılsın mı?',
      evet: 'Çık',
      hayir: 'Kal',
    );
  }

  @override
  Widget build(BuildContext context) {
    final defter = context.watch<DefterProvider>();
    if (defter.acik == null) return const Scaffold();
    final kartlar = [
      for (final k in defter.kartlar)
        if (k.aktif) k,
    ];
    final soluk = _kurus == 0;

    return PopScope(
      canPop: !_mesgul && _kurus == 0,
      onPopInvokedWithResult: (cikti, _) async {
        if (cikti || !await _cikilsinMi() || !context.mounted) return;
        Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Hızlı Giriş')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GirisGostergesi(giris: _giris, uyari: _uyari),
                const SizedBox(height: 6),
                TweenAnimationBuilder<double>(
                  key: ValueKey(_kayitSayisi),
                  tween: Tween(begin: _kayitSayisi == 0 ? 1 : 1.05, end: 1),
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                  builder: (_, olcek, kutu) =>
                      Transform.scale(scale: olcek, child: kutu),
                  child: _SonKutusu(
                    son: _son,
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
                      final boy = max(0.0, satir * (_dugmeBoyu + _aralik));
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
                          SizedBox(
                            height: 34,
                            child: Center(
                              child: FittedBox(
                                child: Text(
                                  soluk
                                      ? 'Önce tutarı yaz'
                                      : 'Dokununca kaydedilir',
                                  key: const Key('yonlendirme'),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            height: min(boy, sinir.maxHeight * 0.45),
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
                                    renk: Color(kart.renk),
                                    tekrarMi: (k) => defter.tekrarMi(id, k),
                                    ekle: (k) async {
                                      final fis = await defter.fisEkle(id, k);
                                      return () => defter.fisSil(fis);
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
                    AnaSayfaDugmesi(dar: true, cikilsinMi: _cikilsinMi),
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
                            renk: nakitRengi,
                            tekrarMi: defter.tekrarNakit,
                            ekle: (k) async {
                              await defter.nakitEkle(NakitTuru.giris, k);
                              final kayit = defter.acik!.nakitGirisleri.reduce(
                                (a, b) => a.id > b.id ? a : b,
                              );
                              return () => defter.nakitSil(kayit);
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
    );
  }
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
/// edilsin.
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
    final renk = son == null ? null : ustYazi(son.renk);
    return Container(
      height: 56,
      padding: const EdgeInsets.only(left: 14),
      decoration: BoxDecoration(
        color: son?.renk ?? Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                son != null
                    ? '✓ ${son.ad} · ${paraBicimle(son.kurus)}'
                    : geriAlinan != null
                    ? '${paraBicimle(geriAlinan)} geri alındı'
                    : 'Tutarı yaz, bankaya dokun',
                key: const Key('sonKayit'),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: renk,
                ),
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
