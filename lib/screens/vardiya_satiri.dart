import 'package:flutter/material.dart';

import '../models/hesap.dart';
import '../models/ozet_metni.dart';
import '../models/para.dart';
import '../models/vardiya_detayi.dart';
import '../models/zaman.dart';
import '../widgets/ozet_satirlari.dart';
import 'vardiya_detay_ekrani.dart';

/// Listedeki bir vardiya: zamanı, tutarı ve varsa eski AÇIK/FAZLA sonucu.
/// Dokununca özeti açılır.
class VardiyaSatiri extends StatelessWidget {
  const VardiyaSatiri(this.detay, {super.key, this.onSil});

  final VardiyaDetayi detay;

  /// Verilirse sağda ok yerine çöp kutusu durur.
  final VoidCallback? onSil;

  @override
  Widget build(BuildContext context) {
    final v = detay.vardiya;
    final hesap = vardiyaHesapla(detay);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      onTap: () => Navigator.push<void>(
        context,
        MaterialPageRoute(builder: (_) => VardiyaDetayEkrani(vardiyaId: v.id)),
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
      trailing: onSil == null
          ? const Icon(Icons.chevron_right, size: 30)
          : IconButton(
              tooltip: 'Vardiyayı sil',
              iconSize: 30,
              onPressed: onSil,
              icon: Icon(
                Icons.delete_outline,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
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
