import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/fis.dart';
import '../models/para.dart';
import '../models/zaman.dart';
import '../providers/defter_provider.dart';
import '../widgets/ana_sayfa_dugmesi.dart';
import '../widgets/diyaloglar.dart';
import '../widgets/kayit_listesi.dart';
import '../widgets/tema.dart';
import 'tutar_ekrani.dart';

/// Açık vardiyada bir kartın ya da ([kartId] verilmezse) bütün kartların saatli
/// fiş listesi.
class KartDetayEkrani extends StatelessWidget {
  const KartDetayEkrani({super.key, this.kartId});

  final int? kartId;

  Future<void> _duzenle(BuildContext context, Fis fis) async {
    final defter = context.read<DefterProvider>();
    final sonuc = await tutarSor(
      context,
      baslik: 'Fişi Düzenle',
      onay: 'Kaydet',
      baslangicKurus: fis.tutarKurus,
      notSorulsun: true,
      not: fis.not,
      kartId: fis.kartId,
      kartlar: [
        for (final k in defter.kartlar)
          if (k.aktif || k.id == fis.kartId) k,
      ],
    );
    if (sonuc == null || !context.mounted) return;
    await dene(
      context,
      () => defter.fisGuncelle(
        fis,
        kartId: sonuc.kartId!,
        tutarKurus: sonuc.kurus,
        not: sonuc.not,
      ),
    );
  }

  Future<void> _sil(BuildContext context, Fis fis, String saat) async {
    final onay = await onayla(
      context,
      baslik: 'Fiş silinsin mi?',
      mesaj: '${paraBicimle(fis.tutarKurus)} · $saat',
      evet: 'Sil',
      tehlikeli: true,
    );
    if (!onay || !context.mounted) return;
    await dene(context, () => context.read<DefterProvider>().fisSil(fis));
  }

  @override
  Widget build(BuildContext context) {
    final defter = context.watch<DefterProvider>();
    final kartId = this.kartId;
    final kart = kartId == null ? null : defter.kart(kartId);
    final detay = defter.acik;
    if (detay == null || (kartId != null && kart == null)) {
      return const Scaffold();
    }
    final hesap = defter.hesap!;
    final fisler = kartId == null ? detay.fisler : detay.kartFisleri(kartId);
    final kurus = kartId == null
        ? hesap.kartToplamKurus
        : hesap.kart(kartId).kurus;
    final renk = kart == null
        ? Theme.of(context).colorScheme.primary
        : Color(kart.renk);
    return Scaffold(
      appBar: AppBar(
        title: Text(kart == null ? 'Tüm Fişler' : '${kart.ad} fişleri'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              color: renk,
              padding: const EdgeInsets.all(14),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${fisler.length} fiş · ${paraBicimle(kurus)}',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: ustYazi(renk),
                  ),
                ),
              ),
            ),
            Expanded(
              child: fisler.isEmpty
                  ? Center(
                      child: Text(
                        kart == null ? 'Henüz fiş yok' : 'Bu kartta fiş yok',
                        style: const TextStyle(fontSize: 20),
                      ),
                    )
                  : ListView.separated(
                      itemCount: fisler.length,
                      separatorBuilder: (_, _) => const Divider(),
                      // En yeni fiş üstte.
                      itemBuilder: (context, i) {
                        final sira = fisler.length - i;
                        final fis = fisler[sira - 1];
                        final saat = kayitSaati(
                          fis.saat,
                          detay.vardiya.baslangic,
                        );
                        return KayitKutucugu(
                          sira: sira,
                          tutarKurus: fis.tutarKurus,
                          saat: saat,
                          not: fis.not,
                          kart: kart == null ? defter.kart(fis.kartId) : null,
                          onDuzenle: () => _duzenle(context, fis),
                          onSil: () => _sil(context, fis, saat),
                        );
                      },
                    ),
            ),
            const Padding(
              padding: EdgeInsets.all(12),
              child: AnaSayfaDugmesi(),
            ),
          ],
        ),
      ),
    );
  }
}
