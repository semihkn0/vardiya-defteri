import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/defter_provider.dart';
import '../widgets/pes_pese_giris.dart';
import 'kart_detay_ekrani.dart';

/// Bir karta peş peşe fiş girilen ekran.
class FisEklemeEkrani extends StatelessWidget {
  const FisEklemeEkrani({super.key, required this.kartId});

  final int kartId;

  @override
  Widget build(BuildContext context) {
    final defter = context.watch<DefterProvider>();
    final kart = defter.kart(kartId);
    final detay = defter.acik;
    if (kart == null || detay == null) return const Scaffold();
    final son = detay.kartFisleri(kartId).lastOrNull;
    return PesPeseGiris(
      baslik: kart.ad,
      renk: Color(kart.renk),
      birim: 'fiş',
      toplam: defter.hesap!.kart(kartId),
      son: son == null
          ? null
          : (
              kurus: son.tutarKurus,
              saat: son.saat,
              sil: () => defter.fisSil(son),
            ),
      vardiyaBaslangici: detay.vardiya.baslangic,
      tekrarMi: (kurus) => defter.tekrarMi(kartId, kurus),
      tekrarMesaji: 'Bu fişi az önce girdin, yine de eklensin mi?',
      kaydet: (kurus, not) => defter.fisEkle(kartId, kurus, not: not),
      listeAdi: 'Fişler',
      onListe: () => Navigator.push<void>(
        context,
        MaterialPageRoute(builder: (_) => KartDetayEkrani(kartId: kartId)),
      ),
    );
  }
}
