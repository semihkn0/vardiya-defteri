import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/hesap.dart';
import '../models/ozet_metni.dart';
import '../models/para.dart';
import '../models/vardiya_detayi.dart';
import '../models/zaman.dart';
import '../providers/defter_provider.dart';
import '../providers/gecmis_provider.dart';
import '../widgets/ozet_satirlari.dart';
import 'vardiya_detay_ekrani.dart';

/// Ay ay vardiya listesi ve aylık özet.
class GecmisEkrani extends StatelessWidget {
  const GecmisEkrani({super.key});

  @override
  Widget build(BuildContext context) {
    final defter = context.read<DefterProvider>();
    return ChangeNotifierProvider(
      create: (_) => GecmisProvider(defter.depo, defter.simdi()),
      child: const DefaultTabController(length: 2, child: _GecmisIcerigi()),
    );
  }
}

class _GecmisIcerigi extends StatelessWidget {
  const _GecmisIcerigi();

  @override
  Widget build(BuildContext context) {
    final gecmis = context.watch<GecmisProvider>();
    final detaylar = gecmis.detaylar;
    const sekmeYazisi = TextStyle(fontSize: 18, fontWeight: FontWeight.w800);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Geçmiş'),
        bottom: TabBar(
          labelColor: Theme.of(context).colorScheme.onSurface,
          unselectedLabelColor: Theme.of(context).colorScheme.onSurfaceVariant,
          indicatorColor: Theme.of(context).colorScheme.primary,
          indicatorWeight: 4,
          labelStyle: sekmeYazisi,
          unselectedLabelStyle: sekmeYazisi,
          tabs: const [
            Tab(height: 52, text: 'Vardiyalar'),
            Tab(height: 52, text: 'Aylık Özet'),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Önceki ay',
                  iconSize: 40,
                  onPressed: () => gecmis.ayDegistir(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    ayBicimle(gecmis.ay),
                    key: const Key('ay'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Sonraki ay',
                  iconSize: 40,
                  onPressed: () => gecmis.ayDegistir(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const Divider(),
            Expanded(
              child: detaylar == null
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      children: [
                        _VardiyaListesi(detaylar),
                        _AylikOzetSayfasi(
                          ozet: gecmis.ozet!,
                          acikVarMi: detaylar.any((d) => d.vardiya.acik),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VardiyaListesi extends StatelessWidget {
  const _VardiyaListesi(this.detaylar);

  final List<VardiyaDetayi> detaylar;

  @override
  Widget build(BuildContext context) {
    if (detaylar.isEmpty) {
      return const Center(
        child: Text('Bu ayda vardiya yok', style: TextStyle(fontSize: 20)),
      );
    }
    return ListView.separated(
      itemCount: detaylar.length,
      separatorBuilder: (_, _) => const Divider(),
      itemBuilder: (context, i) {
        final v = detaylar[i].vardiya;
        final hesap = vardiyaHesapla(detaylar[i]);
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 6,
          ),
          onTap: () => Navigator.push<void>(
            context,
            MaterialPageRoute(
              builder: (_) => VardiyaDetayEkrani(vardiyaId: v.id),
            ),
          ),
          title: Text(vardiyaAraligi(v.baslangic, v.acik ? null : v.bitis)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hesap.tahsilatKurus == null
                      ? 'Kart: ${paraBicimle(hesap.kartToplamKurus)}'
                      : 'Tahsilat: ${paraBicimle(hesap.tahsilatKurus!)}',
                ),
                if (!v.acik && hesap.farkKurus != null) ...[
                  const SizedBox(height: 6),
                  _SonucEtiketi(hesap),
                ],
              ],
            ),
          ),
          trailing: const Icon(Icons.chevron_right, size: 30),
        );
      },
    );
  }
}

class _SonucEtiketi extends StatelessWidget {
  const _SonucEtiketi(this.hesap);

  final VardiyaHesabi hesap;

  @override
  Widget build(BuildContext context) {
    final g = sonucGorunumu(hesap.durum);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: g.zemin,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        sonucYazisi(hesap.durum, hesap.farkKurus),
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: g.yazi,
        ),
      ),
    );
  }
}

class _AylikOzetSayfasi extends StatelessWidget {
  const _AylikOzetSayfasi({required this.ozet, required this.acikVarMi});

  final AylikOzet ozet;
  final bool acikVarMi;

  @override
  Widget build(BuildContext context) {
    final kartlar = context.watch<DefterProvider>().kartlar;
    const bilgi = TextStyle(fontSize: 16);
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      children: [
        Text(
          '${ozet.vardiyaSayisi} kapalı vardiya',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        if (acikVarMi)
          const Text('Devam eden vardiya özete dahil değil.', style: bilgi),
        const BolumBasligi('Kartlar'),
        for (final k in kartlar)
          if (ozet.kartlar[k.id] case final toplam?)
            TutarSatiri(
              '${k.ad} (${toplam.adet} fiş)',
              toplam.kurus,
              renk: k.renk,
            ),
        TutarSatiri('Kart toplamı', ozet.kartToplamKurus, kalin: true),
        const Divider(),
        TutarSatiri('Net nakit', ozet.nakitKurus, kalin: true),
        TutarSatiri('Toplam tahsilat', ozet.tahsilatKurus, kalin: true),
        // Pompa satışı yalnızca eski sürümde kapatılan vardiyalarda vardır.
        if (ozet.farksizVardiya < ozet.vardiyaSayisi) ...[
          const BolumBasligi('Açık / Fazla'),
          TutarSatiri('Toplam açık', ozet.acikKurus),
          TutarSatiri('Toplam fazla', ozet.fazlaKurus),
          const Divider(),
          TutarSatiri(
            ozet.netFarkKurus < 0
                ? 'Net açık'
                : ozet.netFarkKurus > 0
                ? 'Net fazla'
                : 'Net fark',
            ozet.netFarkKurus.abs(),
            kalin: true,
          ),
          if (ozet.farksizVardiya > 0)
            Text(
              'Pompa satışı girilmeyen ${ozet.farksizVardiya} vardiya '
              'açık/fazla hesabına katılmadı.',
              style: bilgi,
            ),
        ],
      ],
    );
  }
}
