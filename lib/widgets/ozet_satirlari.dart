import 'package:flutter/material.dart';

import '../models/hesap.dart';
import '../models/ozet_metni.dart';
import '../models/para.dart';

/// Solda ad, sağda tutar.
class TutarSatiri extends StatelessWidget {
  const TutarSatiri(
    this.ad,
    this.kurus, {
    super.key,
    this.kalin = false,
    this.renk,
  });

  final String ad;

  /// null ise "–" yazılır.
  final int? kurus;
  final bool kalin;

  /// Verilirse adın önüne kart renginde bir nokta konur.
  final int? renk;

  @override
  Widget build(BuildContext context) {
    final stil = TextStyle(
      fontSize: kalin ? 20 : 18,
      fontWeight: kalin ? FontWeight.w800 : FontWeight.w500,
      color: Theme.of(context).colorScheme.onSurface,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: LayoutBuilder(
        builder: (context, sinir) => Row(
          children: [
            if (renk != null) ...[
              RenkNoktasi(renk!, boyut: 18),
              const SizedBox(width: 10),
            ],
            Expanded(child: Text(ad, style: stil)),
            const SizedBox(width: 12),
            // Çok büyük tutarlar satırı taşırmak yerine küçülür.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: sinir.maxWidth * 0.55),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  kurus == null ? '–' : paraBicimle(kurus!),
                  style: stil,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Elde eksi nakit olamaz; teslimler girilen nakitten fazlaysa tutar yerine bu
/// yazılır.
const String eksikNakitYazisi = 'Nakit satışlar eksik girilmiş';

class RenkNoktasi extends StatelessWidget {
  const RenkNoktasi(this.renk, {super.key, this.boyut = 28});

  final int renk;
  final double boyut;

  @override
  Widget build(BuildContext context) => Container(
    width: boyut,
    height: boyut,
    decoration: BoxDecoration(
      color: Color(renk),
      shape: BoxShape.circle,
      border: Theme.of(context).brightness == Brightness.dark
          ? Border.all(color: Colors.white54, width: 1.5)
          : null,
    ),
  );
}

class BolumBasligi extends StatelessWidget {
  const BolumBasligi(this.yazi, {super.key});

  final String yazi;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 6),
    child: Text(
      yazi,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
    ),
  );
}

({Color zemin, Color yazi, IconData simge}) sonucGorunumu(SonucDurumu durum) =>
    switch (durum) {
      SonucDurumu.acik => (
        zemin: const Color(0xFFB71C1C),
        yazi: Colors.white,
        simge: Icons.arrow_downward,
      ),
      SonucDurumu.fazla => (
        zemin: const Color(0xFFFF9800),
        yazi: Colors.black,
        simge: Icons.arrow_upward,
      ),
      SonucDurumu.tam => (
        zemin: const Color(0xFF1B5E20),
        yazi: Colors.white,
        simge: Icons.check,
      ),
      SonucDurumu.pompaGirilmedi || SonucDurumu.nakitSayilmadi => (
        zemin: const Color(0xFF424242),
        yazi: Colors.white,
        simge: Icons.info_outline,
      ),
    };

/// Kırmızı AÇIK, turuncu FAZLA, yeşil TAM kutusu.
class SonucKutusu extends StatelessWidget {
  const SonucKutusu(this.hesap, {super.key});

  final VardiyaHesabi hesap;

  @override
  Widget build(BuildContext context) {
    final g = sonucGorunumu(hesap.durum);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
      decoration: BoxDecoration(
        color: g.zemin,
        borderRadius: BorderRadius.circular(16),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          children: [
            Icon(g.simge, color: g.yazi, size: 38),
            const SizedBox(width: 10),
            Text(
              sonucYazisi(hesap.durum, hesap.farkKurus),
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w900,
                color: g.yazi,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kart, nakit ve toplam tahsilat dökümü.
class HesapDokumu extends StatelessWidget {
  const HesapDokumu(this.hesap, {super.key});

  final VardiyaHesabi hesap;

  @override
  Widget build(BuildContext context) => hesap.sade ? _sade() : _ayrintili();

  Widget _sade() {
    // Açık vardiyada nakit, o ana kadar girilen satışlardır.
    final nakit = hesap.netNakitKurus ?? hesap.alinanNakit.kurus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TutarSatiri('Kart fişleri', hesap.kartToplamKurus),
        TutarSatiri('Net nakit', nakit),
        if (hesap.beklenenNakitKurus < 0)
          const Text(eksikNakitYazisi, style: TextStyle(fontSize: 16)),
        const Divider(),
        TutarSatiri(
          'Toplam tahsilat',
          hesap.tahsilatKurus ?? hesap.kartToplamKurus + nakit,
          kalin: true,
        ),
      ],
    );
  }

  Widget _ayrintili() => Column(
    children: [
      TutarSatiri('Sayılan nakit', hesap.sayilanNakitKurus),
      TutarSatiri('+ Ara teslimler', hesap.teslimKurus),
      if (hesap.baslangicBozukKurus != 0)
        TutarSatiri('− Başlangıç bozuk para', hesap.baslangicBozukKurus),
      const Divider(),
      TutarSatiri('Net nakit', hesap.netNakitKurus, kalin: true),
      TutarSatiri('+ Kart fişleri', hesap.kartToplamKurus),
      const Divider(),
      TutarSatiri('Toplam tahsilat', hesap.tahsilatKurus, kalin: true),
      if (hesap.pompaSatisKurus != null)
        TutarSatiri('Pompa satışı', hesap.pompaSatisKurus, kalin: true),
    ],
  );
}
