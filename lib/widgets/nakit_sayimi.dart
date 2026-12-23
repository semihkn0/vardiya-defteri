import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/hesap.dart';
import '../models/nakit.dart';
import '../models/para.dart';
import '../models/vardiya.dart';
import '../providers/defter_provider.dart';
import '../screens/tutar_ekrani.dart';
import 'diyaloglar.dart';
import 'ozet_satirlari.dart';
import 'tus_takimi.dart';

const int _enCokAdet = 9999;

/// Banknot ve madeni para adetleri ya da doğrudan toplam. Her değişiklik anında
/// kaydedilir.
class NakitSayimi extends StatelessWidget {
  const NakitSayimi({super.key});

  Future<void> _toplamYaz(BuildContext context) async {
    final defter = context.read<DefterProvider>();
    final v = defter.acik!.vardiya;
    final sonuc = await tutarSor(
      context,
      baslik: 'Sayılan nakit',
      aciklama: 'Bozuk para dahil, elindeki bütün nakit.',
      onay: 'Kaydet',
      baslangicKurus: v.sayilanToplamKurus,
      sifirOlabilir: true,
    );
    if (sonuc == null || !context.mounted) return;
    await dene(context, () => defter.sayimToplamiKaydet(sonuc.kurus));
  }

  Future<void> _bozukDuzelt(BuildContext context) async {
    final defter = context.read<DefterProvider>();
    final sonuc = await tutarSor(
      context,
      baslik: 'Başlangıç bozuk parası',
      onay: 'Kaydet',
      baslangicKurus: defter.acik!.vardiya.baslangicBozukKurus,
      sifirOlabilir: true,
    );
    if (sonuc == null || !context.mounted) return;
    await dene(context, () => defter.baslangicBozukKaydet(sonuc.kurus));
  }

  @override
  Widget build(BuildContext context) {
    final defter = context.watch<DefterProvider>();
    final v = defter.acik!.vardiya;
    final hesap = defter.hesap!;
    final toplamla = v.sayimYontemi == SayimYontemi.toplam;
    final liste = ListView(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      children: [
        const Text(
          'Elindeki bütün nakiti say. Kasaya teslim ettiklerini ekleme.',
          style: TextStyle(fontSize: 18),
        ),
        const SizedBox(height: 10),
        SegmentedButton<SayimYontemi>(
          segments: const [
            ButtonSegment(value: SayimYontemi.adet, label: Text('Adetle say')),
            ButtonSegment(
              value: SayimYontemi.toplam,
              label: Text('Toplam yaz'),
            ),
          ],
          selected: {v.sayimYontemi ?? SayimYontemi.adet},
          onSelectionChanged: (secim) {
            if (secim.first == SayimYontemi.adet) {
              dene(context, () => defter.sayimYontemiKaydet(SayimYontemi.adet));
            } else {
              _toplamYaz(context);
            }
          },
        ),
        if (hesap.alinanNakit.adet > 0 &&
            hesap.beklenenNakitKurus >= 0 &&
            hesap.sayilanNakitKurus != hesap.beklenenNakitKurus)
          TextButton(
            onPressed: () => dene(
              context,
              () => defter.sayimToplamiKaydet(hesap.beklenenNakitKurus),
            ),
            child: Text(
              'Elimde ${paraBicimle(hesap.beklenenNakitKurus)} var, sayma',
            ),
          ),
        if (toplamla)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: OutlinedButton.icon(
              onPressed: () => _toplamYaz(context),
              icon: const Icon(Icons.edit),
              label: const Text('Toplamı Değiştir'),
            ),
          )
        else
          for (final tur in ParaTuru.values) ...[
            BolumBasligi(tur == ParaTuru.banknot ? 'Banknot' : 'Madeni para'),
            for (final birim in paraBirimleri)
              if (birim.tur == tur)
                _AdetSatiri(birim: birim, adet: defter.acik!.adet(birim)),
          ],
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TutarSatiri(
                'Başlangıç bozuk para',
                hesap.baslangicBozukKurus,
              ),
            ),
            TextButton(
              onPressed: () => _bozukDuzelt(context),
              child: const Text('Düzelt'),
            ),
          ],
        ),
        const SizedBox(height: 12),
      ],
    );
    return Column(
      children: [
        _SayimKutusu(hesap, bekliyor: v.sayimBekliyor),
        const SizedBox(height: 8),
        Expanded(child: liste),
      ],
    );
  }
}

/// Sayım sırasında hep görünen toplam ve girilen nakitle karşılaştırması.
class _SayimKutusu extends StatelessWidget {
  const _SayimKutusu(this.hesap, {required this.bekliyor});

  final VardiyaHesabi hesap;

  /// Sayımdan sonra nakit değişti, yeniden onay gerekiyor.
  final bool bekliyor;

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    final sayilan = hesap.kayitliSayimKurus;
    final fark = sayilan == null ? null : sayilan - hesap.beklenenNakitKurus;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(width: 3, color: renkler.outline),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TutarSatiri('Sayılan nakit', sayilan, kalin: true),
          if (bekliyor)
            Text(
              'Sayımdan sonra nakit değişti, kontrol et.',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: renkler.error,
              ),
            ),
          if (hesap.beklenenNakitKurus < 0)
            const Text(
              eksikNakitYazisi,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            )
          else if (hesap.alinanNakit.adet > 0) ...[
            TutarSatiri('Olması gereken', hesap.beklenenNakitKurus),
            if (fark != null)
              Text(
                fark == 0
                    ? 'Tutuyor'
                    : '${paraBicimle(fark.abs())} '
                          '${fark < 0 ? 'eksik' : 'fazla'}',
                key: const Key('nakitFarki'),
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: fark < 0 ? renkler.error : null,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _AdetSatiri extends StatelessWidget {
  const _AdetSatiri({required this.birim, required this.adet});

  final ParaBirimi birim;
  final int adet;

  void _kaydet(BuildContext context, int yeni) => dene(
    context,
    () => context.read<DefterProvider>().sayimAdediKaydet(birim, yeni),
  );

  Future<void> _adetYaz(BuildContext context) async {
    final yeni = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AdetGirisi(birim: birim, adet: adet),
    );
    if (yeni != null && context.mounted) _kaydet(context, yeni);
  }

  @override
  Widget build(BuildContext context) {
    final turAdi = birim.tur == ParaTuru.banknot ? 'banknot' : 'madeni';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 76,
            child: Text(
              birim.ad,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
          ),
          IconButton.outlined(
            tooltip: '${birim.ad} $turAdi azalt',
            constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
            onPressed: adet == 0 ? null : () => _kaydet(context, adet - 1),
            icon: const Icon(Icons.remove, size: 28),
          ),
          SizedBox(
            width: 76,
            height: 52,
            child: TextButton(
              key: Key('adet-${birim.tur.name}-${birim.degerKurus}'),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.onSurface,
                padding: EdgeInsets.zero,
              ),
              onPressed: () => _adetYaz(context),
              child: Text(
                '$adet',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
          IconButton.outlined(
            tooltip: '${birim.ad} $turAdi artır',
            constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
            onPressed: adet >= _enCokAdet
                ? null
                : () => _kaydet(context, adet + 1),
            icon: const Icon(Icons.add, size: 28),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                paraBicimle(birim.degerKurus * adet, birim: false),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: adet == 0
                      ? Theme.of(context).colorScheme.onSurfaceVariant
                      : Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AdetGirisi extends StatefulWidget {
  const _AdetGirisi({required this.birim, required this.adet});

  final ParaBirimi birim;
  final int adet;

  @override
  State<_AdetGirisi> createState() => _AdetGirisiState();
}

class _AdetGirisiState extends State<_AdetGirisi> {
  late String _giris = widget.adet == 0 ? '' : '${widget.adet}';

  /// İlk rakam eski adedin yerine geçer.
  bool _eski = true;

  void _tusBas(String tus) => setState(() {
    if (_eski && tus != silTusu) _giris = '';
    _eski = false;
    final yeni = tutarTusBas(_giris, tus);
    if ((int.tryParse(yeni) ?? 0) <= _enCokAdet) _giris = yeni;
  });

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Kaç tane ${widget.birim.ad} '
            '${widget.birim.tur == ParaTuru.banknot ? 'banknot' : 'madeni para'}?',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          GirisGostergesi(giris: _giris, birim: 'adet'),
          const SizedBox(height: 8),
          SizedBox(
            height: 290,
            child: TusTakimi(onTus: _tusBas, virgullu: false),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () =>
                  Navigator.pop(context, int.tryParse(_giris) ?? 0),
              child: const Text('Tamam'),
            ),
          ),
        ],
      ),
    ),
  );
}
