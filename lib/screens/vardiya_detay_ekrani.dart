import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/paylasim.dart';
import '../models/hesap.dart';
import '../models/nakit.dart';
import '../models/ozet_metni.dart';
import '../models/para.dart';
import '../models/vardiya.dart';
import '../models/vardiya_detayi.dart';
import '../models/zaman.dart';
import '../providers/defter_provider.dart';
import '../widgets/diyaloglar.dart';
import '../widgets/kayit_listesi.dart';
import '../widgets/ozet_satirlari.dart';

/// Bir vardiyanın salt okunur dökümü: paylaşma ve yeniden açma buradan yapılır.
class VardiyaDetayEkrani extends StatefulWidget {
  const VardiyaDetayEkrani({super.key, required this.vardiyaId});

  final int vardiyaId;

  @override
  State<VardiyaDetayEkrani> createState() => _VardiyaDetayEkraniState();
}

class _VardiyaDetayEkraniState extends State<VardiyaDetayEkrani> {
  late final Future<VardiyaDetayi?> _detay = context
      .read<DefterProvider>()
      .depo
      .detay(widget.vardiyaId);

  Future<void> _yenidenAc() async {
    final defter = context.read<DefterProvider>();
    if (defter.acik != null) {
      await dene(context, () => defter.vardiyaYenidenAc(widget.vardiyaId));
      return;
    }
    final onay = await onayla(
      context,
      baslik: 'Vardiya yeniden açılsın mı?',
      mesaj:
          'Kayıtları düzeltebilirsin. İşin bitince vardiyayı tekrar kapatman '
          'gerekir. Bitiş saati değişmez.',
      evet: 'Yeniden Aç',
    );
    if (!onay || !mounted) return;
    final oldu = await dene(
      context,
      () => defter.vardiyaYenidenAc(widget.vardiyaId),
    );
    if (oldu && mounted) Navigator.popUntil(context, (r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _detay,
    builder: (context, durum) {
      final detay = durum.data;
      return Scaffold(
        appBar: AppBar(title: const Text('Vardiya Detayı')),
        body: detay == null
            ? Center(
                child: durum.connectionState == ConnectionState.done
                    ? const Text(
                        'Vardiya okunamadı',
                        style: TextStyle(fontSize: 20),
                      )
                    : const CircularProgressIndicator(),
              )
            : SafeArea(child: _icerik(detay)),
      );
    },
  );

  Widget _icerik(VardiyaDetayi detay) {
    final defter = context.watch<DefterProvider>();
    final v = detay.vardiya;
    final hesap = vardiyaHesapla(detay);
    final sayimlar = [
      for (final s in detay.sayimlar)
        if (s.adet > 0) s,
    ];
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              Text(
                vardiyaAraligi(v.baslangic, v.acik ? null : v.bitis),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              if (hesap.farkKurus != null) ...[
                SonucKutusu(hesap),
                const SizedBox(height: 10),
              ],
              HesapDokumu(hesap),
              if (v.not != null) ...[
                const BolumBasligi('Not'),
                Text(v.not!, style: const TextStyle(fontSize: 18)),
              ],
              const BolumBasligi('Kartlar'),
              if (detay.fisler.isEmpty)
                const Text('Fiş yok', style: TextStyle(fontSize: 18)),
              for (final kart in defter.kartlar)
                if (hesap.kart(kart.id!).adet > 0)
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    leading: RenkNoktasi(kart.renk),
                    title: Text(kart.ad),
                    subtitle: Text(
                      '${hesap.kart(kart.id!).adet} fiş · '
                      '${paraBicimle(hesap.kart(kart.id!).kurus)}',
                    ),
                    children: [
                      for (final (i, fis)
                          in detay.kartFisleri(kart.id!).indexed)
                        KayitKutucugu(
                          sira: i + 1,
                          tutarKurus: fis.tutarKurus,
                          saat: kayitSaati(fis.saat, v.baslangic),
                          not: fis.not,
                        ),
                    ],
                  ),
              if (detay.nakitGirisleri.isNotEmpty) ...[
                const BolumBasligi('Alınan nakit'),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  leading: const Icon(Icons.payments_outlined, size: 30),
                  title: const Text('Nakit satışlar'),
                  subtitle: Text(
                    '${hesap.alinanNakit.adet} satış · '
                    '${paraBicimle(hesap.alinanNakit.kurus)}',
                  ),
                  children: [
                    for (final (i, n) in detay.nakitGirisleri.indexed)
                      KayitKutucugu(
                        sira: i + 1,
                        tutarKurus: n.tutarKurus,
                        saat: kayitSaati(n.saat, v.baslangic),
                        not: n.not,
                      ),
                  ],
                ),
              ],
              if (detay.teslimler.isNotEmpty) ...[
                const BolumBasligi('Kasaya teslimler'),
                for (final (i, t) in detay.teslimler.indexed)
                  KayitKutucugu(
                    sira: i + 1,
                    tutarKurus: t.tutarKurus,
                    saat: kayitSaati(t.saat, v.baslangic),
                    not: t.not,
                  ),
              ],
              if (v.sayimYontemi == SayimYontemi.adet &&
                  sayimlar.isNotEmpty) ...[
                const BolumBasligi('Nakit sayımı'),
                for (final birim in paraBirimleri)
                  for (final s in sayimlar)
                    if (s.birim == birim)
                      TutarSatiri(
                        '${s.adet} × ${birim.ad}'
                        '${birim.tur == ParaTuru.madeni ? ' (madeni)' : ''}',
                        s.toplamKurus,
                      ),
              ],
              const SizedBox(height: 16),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                onPressed: () => dene(
                  context,
                  () => metinPaylas(vardiyaOzetMetni(detay, defter.kartlar)),
                ),
                icon: const Icon(Icons.share),
                label: const Text('Özeti Paylaş'),
              ),
              if (!v.acik) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _yenidenAc,
                  icon: const Icon(Icons.lock_open),
                  label: const Text('Vardiyayı Yeniden Aç'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
