import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/hesap.dart';
import '../models/kart.dart';
import '../models/para.dart';
import '../models/zaman.dart';
import '../providers/defter_provider.dart';
import '../providers/tema_provider.dart';
import '../widgets/ana_sayfa_dugmesi.dart';
import '../widgets/diyaloglar.dart';
import '../widgets/ozet_satirlari.dart';
import '../widgets/tema.dart';
import 'ayarlar_ekrani.dart';
import 'gecmis_ekrani.dart';
import 'kapatma_ekrani.dart';
import 'kart_detay_ekrani.dart';
import 'nakit_ekrani.dart';

void _git(BuildContext context, Widget ekran) =>
    Navigator.push<void>(context, MaterialPageRoute(builder: (_) => ekran));

/// Açık vardiyanın kart ve nakit toplamları. Giriş yapılmaz, bakılır.
class OzetEkrani extends StatelessWidget {
  const OzetEkrani({super.key});

  @override
  Widget build(BuildContext context) {
    final defter = context.watch<DefterProvider>();
    if (defter.acik == null) return const Scaffold();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Özet'),
        actions: const [_TemaDugmesi(), GecmisDugmesi(), AyarlarDugmesi()],
      ),
      body: SafeArea(child: _Ozet(defter: defter)),
    );
  }
}

class GecmisDugmesi extends StatelessWidget {
  const GecmisDugmesi({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Geçmiş',
    iconSize: 30,
    onPressed: () => _git(context, const GecmisEkrani()),
    icon: const Icon(Icons.history),
  );
}

class AyarlarDugmesi extends StatelessWidget {
  const AyarlarDugmesi({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Ayarlar',
    iconSize: 30,
    onPressed: () => _git(context, const AyarlarEkrani()),
    icon: const Icon(Icons.settings),
  );
}

/// Gündüz/gece arasında tek dokunuşla geçiş.
class _TemaDugmesi extends StatelessWidget {
  const _TemaDugmesi();

  @override
  Widget build(BuildContext context) {
    final koyu = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: koyu ? 'Açık ekrana geç' : 'Koyu ekrana geç',
      iconSize: 30,
      onPressed: () => dene(
        context,
        () => context.read<TemaProvider>().degistir(
          koyu ? ThemeMode.light : ThemeMode.dark,
        ),
      ),
      icon: Icon(koyu ? Icons.light_mode : Icons.dark_mode),
    );
  }
}

class _Ozet extends StatelessWidget {
  const _Ozet({required this.defter});

  final DefterProvider defter;

  @override
  Widget build(BuildContext context) {
    final detay = defter.acik!;
    final hesap = defter.hesap!;
    final olcek = MediaQuery.textScalerOf(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Kart toplamı · ${hesap.fisAdedi} fiş',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  paraBicimle(hesap.kartToplamKurus),
                  key: const Key('genelToplam'),
                  style: const TextStyle(
                    fontSize: 42,
                    fontWeight: FontWeight.w900,
                    height: 1.15,
                  ),
                ),
              ),
              Text(
                'Başlangıç: ${tarihSaatBicimle(detay.vardiya.baslangic)}',
                style: const TextStyle(fontSize: 16),
              ),
            ],
          ),
        ),
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    mainAxisExtent: 16 + olcek.scale(76),
                  ),
                  itemCount: defter.gorunenKartlar.length,
                  itemBuilder: (context, i) {
                    final kart = defter.gorunenKartlar[i];
                    return _KartKutusu(
                      kart: kart,
                      toplam: hesap.kart(kart.id!),
                      onTap: () =>
                          _git(context, KartDetayEkrani(kartId: kart.id!)),
                    );
                  },
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: _NakitKutusu(
                    hesap: hesap,
                    onTap: () => _git(context, const NakitEkrani()),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Row(
            children: [
              const AnaSayfaDugmesi(dar: true),
              const SizedBox(width: 8),
              DarDugme(
                simge: Icons.receipt_long,
                yazi: 'Tüm Fişler',
                onPressed: () => _git(context, const KartDetayEkrani()),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 72),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () => _git(context, const KapatmaEkrani()),
                  child: const Text(
                    'Vardiyayı Kapat',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _KartKutusu extends StatelessWidget {
  const _KartKutusu({
    required this.kart,
    required this.toplam,
    required this.onTap,
  });

  final Kart kart;
  final KartToplami toplam;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Color(kart.renk),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      // Lacivert ve siyah kutular koyu zeminde kaybolmasın.
      side: Theme.of(context).brightness == Brightness.dark
          ? const BorderSide(color: Colors.white38, width: 1.5)
          : BorderSide.none,
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: DefaultTextStyle(
          style: TextStyle(
            color: ustYazi(Color(kart.renk)),
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                kart.ad,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text('${toplam.adet} fiş${kart.aktif ? '' : ' · pasif'}'),
              const Spacer(),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  paraBicimle(toplam.kurus),
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _NakitKutusu extends StatelessWidget {
  const _NakitKutusu({required this.hesap, required this.onTap});

  final VardiyaHesabi hesap;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: nakitRengi,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: Theme.of(context).brightness == Brightness.dark
          ? const BorderSide(color: Colors.white38, width: 1.5)
          : BorderSide.none,
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: DefaultTextStyle(
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Nakit',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text('${hesap.alinanNakit.adet} satış'),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            paraBicimle(hesap.alinanNakit.kurus),
                            key: const Key('nakitToplami'),
                            style: const TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  const _TeslimDugmesi(),
                ],
              ),
              Text('Kasaya teslim: ${paraBicimle(hesap.teslimKurus)}'),
              if (hesap.beklenenNakitKurus < 0)
                const Text(eksikNakitYazisi)
              else if (hesap.alinanNakit.adet > 0)
                Text('Elinde olmalı: ${paraBicimle(hesap.beklenenNakitKurus)}'),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Teslim tutarını doğrudan sorar. Kaydedilen teslim kısa süre düğmenin
/// üstünde görünür; alttan çıkan mesaj Vardiyayı Kapat'ı kapatırdı.
class _TeslimDugmesi extends StatefulWidget {
  const _TeslimDugmesi();

  @override
  State<_TeslimDugmesi> createState() => _TeslimDugmesiState();
}

class _TeslimDugmesiState extends State<_TeslimDugmesi> {
  int? _kaydedilen;
  Timer? _sayac;

  @override
  void dispose() {
    _sayac?.cancel();
    super.dispose();
  }

  Future<void> _teslim() async {
    final kurus = await teslimEkle(context);
    if (kurus == null || !mounted) return;
    setState(() => _kaydedilen = kurus);
    _sayac?.cancel();
    _sayac = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _kaydedilen = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final kaydedilen = _kaydedilen;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 140),
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 56),
          side: const BorderSide(width: 2, color: Colors.white),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          backgroundColor: kaydedilen == null ? null : const Color(0xFF1B5E20),
          foregroundColor: Colors.white,
        ),
        onPressed: _teslim,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            kaydedilen == null
                ? 'Kasaya Teslim'
                : '✓ ${paraBicimle(kaydedilen)}\nteslim edildi',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
