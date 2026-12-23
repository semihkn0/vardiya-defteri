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
import '../widgets/tema.dart';
import 'ayarlar_ekrani.dart';
import 'fis_ekleme_ekrani.dart';
import 'gecmis_ekrani.dart';
import 'hizli_giris_ekrani.dart';
import 'kapatma_ekrani.dart';
import 'kart_detay_ekrani.dart';
import 'kart_secim_ekrani.dart';
import 'nakit_giris_ekrani.dart';
import 'tutar_ekrani.dart';
import 'unutulan_vardiya.dart';

void _git(BuildContext context, Widget ekran) =>
    Navigator.push<void>(context, MaterialPageRoute(builder: (_) => ekran));

class AnaEkran extends StatelessWidget {
  const AnaEkran({super.key});

  @override
  Widget build(BuildContext context) {
    final defter = context.watch<DefterProvider>();
    if (!defter.hazir) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (defter.kartlar.isEmpty) return const KartSecimEkrani(ilkKurulum: true);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vardiya Defteri'),
        actions: [
          const _TemaDugmesi(),
          IconButton(
            tooltip: 'Geçmiş',
            iconSize: 30,
            onPressed: () => _git(context, const GecmisEkrani()),
            icon: const Icon(Icons.history),
          ),
          IconButton(
            tooltip: 'Ayarlar',
            iconSize: 30,
            onPressed: () => _git(context, const AyarlarEkrani()),
            icon: const Icon(Icons.settings),
          ),
        ],
      ),
      body: SafeArea(
        child: defter.acik == null
            ? const _VardiyaYok()
            : UnutulanVardiyaDenetimi(child: _AcikVardiya(defter: defter)),
      ),
    );
  }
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

class _VardiyaYok extends StatelessWidget {
  const _VardiyaYok();

  Future<void> _baslat(BuildContext context) async {
    final defter = context.read<DefterProvider>();
    final sonuc = await tutarSor(
      context,
      baslik: 'Başlangıç bozuk parası',
      aciklama: 'Vardiyaya kaç TL bozuk parayla başlıyorsun? Yoksa boş bırak.',
      onay: 'Vardiyayı Başlat',
      sifirOlabilir: true,
    );
    if (sonuc == null || !context.mounted) return;
    await dene(context, () => defter.vardiyaBaslat(sonuc.kurus));
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Expanded(
          child: Center(
            child: Text(
              'Açık vardiya yok',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        SizedBox(
          height: 140,
          child: FilledButton.icon(
            onPressed: () => _baslat(context),
            icon: const Icon(Icons.play_arrow, size: 44),
            label: const Text('Vardiya Başlat', style: TextStyle(fontSize: 28)),
          ),
        ),
      ],
    ),
  );
}

class _AcikVardiya extends StatelessWidget {
  const _AcikVardiya({required this.defter});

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
                    mainAxisExtent: 24 + olcek.scale(96),
                  ),
                  itemCount: defter.gorunenKartlar.length,
                  itemBuilder: (context, i) {
                    final kart = defter.gorunenKartlar[i];
                    return _KartKutusu(
                      kart: kart,
                      toplam: hesap.kart(kart.id!),
                      onTap: () =>
                          _git(context, FisEklemeEkrani(kartId: kart.id!)),
                    );
                  },
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: _NakitKutusu(
                    hesap: hesap,
                    onTap: () => _git(context, const NakitGirisEkrani()),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => _git(context, const HizliGirisEkrani()),
              icon: const Icon(Icons.bolt),
              label: const Text('Hızlı Giriş'),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Row(
            children: [
              DarDugme(
                simge: Icons.receipt_long,
                yazi: 'Tüm Fişler',
                onPressed: () => _git(context, const KartDetayEkrani()),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 72),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: () => _git(context, const KapatmaEkrani()),
                  icon: const Icon(Icons.lock_clock),
                  label: const Text('Vardiyayı Kapat'),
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
        padding: const EdgeInsets.all(12),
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
          child: Row(
            children: [
              const Icon(
                Icons.payments_outlined,
                size: 40,
                color: Colors.white,
              ),
              const SizedBox(width: 14),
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
                    Text('Kasaya teslim: ${paraBicimle(hesap.teslimKurus)}'),
                    if (hesap.alinanNakit.adet > 0)
                      Text(
                        'Elinde olmalı: '
                        '${paraBicimle(hesap.beklenenNakitKurus)}',
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
