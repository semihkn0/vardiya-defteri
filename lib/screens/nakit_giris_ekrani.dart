import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/nakit.dart';
import '../providers/defter_provider.dart';
import '../widgets/pes_pese_giris.dart';
import 'nakit_ekrani.dart';

/// Nakit kutusunun rengi. Kart renklerinden hiçbiriyle aynı değildir.
const Color nakitRengi = Color(0xFF37474F);

/// Müşteriden alınan nakitin kart fişi gibi peş peşe girildiği ekran.
class NakitGirisEkrani extends StatelessWidget {
  const NakitGirisEkrani({super.key});

  @override
  Widget build(BuildContext context) {
    final defter = context.watch<DefterProvider>();
    final detay = defter.acik;
    if (detay == null) return const Scaffold();
    final son = detay.nakitGirisleri.lastOrNull;
    void liste(NakitTuru tur) => Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => NakitEkrani(ilkSekme: tur)),
    );
    return PesPeseGiris(
      baslik: 'Nakit',
      renk: nakitRengi,
      birim: 'satış',
      toplam: defter.hesap!.alinanNakit,
      son: son == null
          ? null
          : (
              kurus: son.tutarKurus,
              saat: son.saat,
              sil: () => defter.nakitSil(son),
            ),
      vardiyaBaslangici: detay.vardiya.baslangic,
      tekrarMi: defter.tekrarNakit,
      tekrarMesaji: 'Bu nakiti az önce girdin, yine de eklensin mi?',
      kaydet: (kurus, not) =>
          defter.nakitEkle(NakitTuru.giris, kurus, not: not),
      listeAdi: 'Liste',
      onListe: () => liste(NakitTuru.giris),
      // Büyük yazı ayarında toplamı sıkıştırmasın diye genişliği sınırlı.
      ek: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 150),
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 10),
          ),
          onPressed: () => liste(NakitTuru.teslim),
          child: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Kasaya Teslim'),
          ),
        ),
      ),
    );
  }
}
