import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/hesap.dart';
import '../models/para.dart';
import '../models/vardiya_detayi.dart';
import '../models/zaman.dart';
import '../providers/defter_provider.dart';
import '../widgets/diyaloglar.dart';
import '../widgets/ozet_satirlari.dart';
import 'giris_ekrani.dart';
import 'kart_secim_ekrani.dart';
import 'ozet_ekrani.dart';
import 'vardiya_satiri.dart';

/// Açık vardiyada doğrudan giriş ekranı, vardiya yokken başlatma ekranı.
class AnaEkran extends StatelessWidget {
  const AnaEkran({super.key});

  @override
  Widget build(BuildContext context) {
    final defter = context.watch<DefterProvider>();
    if (!defter.hazir) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (defter.kartlar.isEmpty) return const KartSecimEkrani(ilkKurulum: true);
    final acik = defter.acik;
    // Anahtar vardiyaya bağlı: yeni vardiyada yarım tutar ve Geri Al kalmaz.
    if (acik != null) return GirisEkrani(key: ValueKey(acik.vardiya.id));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vardiya Defteri'),
        actions: const [GecmisDugmesi(), AyarlarDugmesi()],
      ),
      body: const SafeArea(child: _VardiyaYok()),
    );
  }
}

class _VardiyaYok extends StatelessWidget {
  const _VardiyaYok();

  Future<void> _sil(BuildContext context, VardiyaDetayi detay) async {
    final hesap = vardiyaHesapla(detay);
    final v = detay.vardiya;
    final onay = await onayla(
      context,
      baslik: 'Vardiya silinsin mi?',
      mesaj:
          '${vardiyaAraligi(v.baslangic, v.bitis)}\n'
          '${hesap.fisAdedi} fiş, ${hesap.alinanNakit.adet} nakit satış · '
          '${paraBicimle(hesap.tahsilatKurus ?? hesap.kartToplamKurus)}\n\n'
          'Bütün kayıtları silinir, geri getirilemez.',
      evet: 'Sil',
      tehlikeli: true,
    );
    if (!onay || !context.mounted) return;
    await dene(context, () => context.read<DefterProvider>().vardiyaSil(v.id));
  }

  @override
  Widget build(BuildContext context) {
    final vardiyalar = context.watch<DefterProvider>().sonVardiyalar;
    const yok = Text(
      'Açık vardiya yok',
      style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vardiyalar.isEmpty)
          const Expanded(child: Center(child: yok))
        else ...[
          const Padding(padding: EdgeInsets.fromLTRB(14, 8, 14, 0), child: yok),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: BolumBasligi('Son vardiyalar'),
          ),
          const Divider(),
          Expanded(
            child: ListView.separated(
              itemCount: vardiyalar.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (context, i) => VardiyaSatiri(
                vardiyalar[i],
                onSil: () => _sil(context, vardiyalar[i]),
              ),
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: SizedBox(
            height: 140,
            child: FilledButton.icon(
              onPressed: () => dene(
                context,
                () => context.read<DefterProvider>().vardiyaBaslat(0),
              ),
              icon: const Icon(Icons.play_arrow, size: 44),
              label: const Text(
                'Vardiya Başlat',
                style: TextStyle(fontSize: 28),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
