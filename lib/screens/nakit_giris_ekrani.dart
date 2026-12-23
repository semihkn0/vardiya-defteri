import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/nakit.dart';
import '../models/para.dart';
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
      onListe: () => Navigator.push<void>(
        context,
        MaterialPageRoute(builder: (_) => const NakitEkrani()),
      ),
      ek: const _TeslimDugmesi(),
    );
  }
}

/// Teslim tutarını doğrudan sorar. Kaydedilen teslim kısa süre düğmenin
/// üstünde görünür; alttan çıkan mesaj Kaydet ve Ana Sayfa'yı kapatırdı.
class _TeslimDugmesi extends StatefulWidget {
  const _TeslimDugmesi();

  @override
  State<_TeslimDugmesi> createState() => _TeslimDugmesiState();
}

class _TeslimDugmesiState extends State<_TeslimDugmesi> {
  int? _kaydedilen;
  Timer? _sayac;

  @override
  void dispose() {
    _sayac?.cancel();
    super.dispose();
  }

  Future<void> _teslim() async {
    final kurus = await teslimEkle(context);
    if (kurus == null || !mounted) return;
    setState(() => _kaydedilen = kurus);
    _sayac?.cancel();
    _sayac = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _kaydedilen = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final kaydedilen = _kaydedilen;
    // Büyük yazı ayarında toplamı sıkıştırmasın diye genişliği sınırlı.
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 150),
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          backgroundColor: kaydedilen == null ? null : const Color(0xFF1B5E20),
          foregroundColor: kaydedilen == null ? null : Colors.white,
        ),
        onPressed: _teslim,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            kaydedilen == null
                ? 'Kasaya Teslim'
                : '✓ ${paraBicimle(kaydedilen)}\nteslim edildi',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
