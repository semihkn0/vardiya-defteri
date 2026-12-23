import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/defter_provider.dart';
import '../widgets/diyaloglar.dart';
import 'giris_ekrani.dart';
import 'kart_secim_ekrani.dart';
import 'ozet_ekrani.dart';
import 'tutar_ekrani.dart';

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
