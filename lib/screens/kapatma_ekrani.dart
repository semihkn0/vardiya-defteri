import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/hesap.dart';
import '../models/para.dart';
import '../models/vardiya.dart';
import '../providers/defter_provider.dart';
import '../widgets/diyaloglar.dart';
import '../widgets/nakit_sayimi.dart';
import '../widgets/ozet_satirlari.dart';
import '../widgets/tus_takimi.dart';
import 'kart_detay_ekrani.dart';
import 'vardiya_detay_ekrani.dart';

const _basliklar = ['Kart fişleri', 'Nakit', 'Pompa satışı', 'Sonuç'];

/// Adım adım vardiya kapatma. Girilenler vardiyaya anında yazıldığı için
/// ekrandan çıkılsa ya da uygulama kapansa da kaybolmaz.
class KapatmaEkrani extends StatefulWidget {
  const KapatmaEkrani({super.key});

  @override
  State<KapatmaEkrani> createState() => _KapatmaEkraniState();
}

class _KapatmaEkraniState extends State<KapatmaEkrani> {
  int _adim = 0;
  bool _mesgul = false;

  /// "Hayır, sayacağım" dendi mi?
  bool _sayimAcik = false;

  /// Elindeki fişlerle karşılaştırıp işaretlediği kartlar ve o anki toplamları.
  /// Fişler sonradan değişirse işaret kendiliğinden kalkar.
  final Map<int, (int, int)> _bakilan = {};

  bool _bakildi(int kartId, KartToplami toplam) =>
      _bakilan[kartId] == (toplam.adet, toplam.kurus);
  late String _pompa;
  late bool _eskiPompa;

  @override
  void initState() {
    super.initState();
    final kurus = context.read<DefterProvider>().acik?.vardiya.pompaSatisKurus;
    _pompa = kurus == null ? '' : kurustanGiris(kurus);
    _eskiPompa = kurus != null;
  }

  /// Boş ya da 0 ise null: satış 0 sayılırsa bütün tahsilat FAZLA çıkardı.
  int? get _pompaKurus {
    final kurus = paraAyristir(_pompa);
    return kurus == 0 ? null : kurus;
  }

  Future<void> _ileri() async {
    if (_mesgul) return;
    setState(() => _mesgul = true);
    try {
      if (await _adimiTamamla() && mounted) setState(() => _adim++);
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  /// Nakitler tek tek girildiyse saymak yerine yalnızca toplam sorulur.
  bool _soruluyor(DefterProvider defter) {
    final hesap = defter.hesap!;
    return !_sayimAcik &&
        hesap.alinanNakit.adet > 0 &&
        hesap.beklenenNakitKurus >= 0 &&
        (hesap.sayilanNakitKurus == null ||
            hesap.sayilanNakitKurus == hesap.beklenenNakitKurus);
  }

  Future<bool> _adimiTamamla() async {
    final defter = context.read<DefterProvider>();
    if (_adim == 0) {
      final hesap = defter.hesap!;
      final eksik = [
        for (final kart in defter.gorunenKartlar)
          if (hesap.kart(kart.id!) case final toplam
              when toplam.adet > 0 && !_bakildi(kart.id!, toplam))
            kart.ad,
      ];
      return eksik.isEmpty ||
          await onayla(
            context,
            baslik: 'Bakmadığın kart var',
            mesaj: '${eksik.join(', ')}\n\nİşaretlemeden devam edilsin mi?',
            evet: 'Devam et',
            hayir: 'Bakacağım',
          );
    }
    if (_adim == 1 && _soruluyor(defter)) {
      return dene(
        context,
        () => defter.sayimToplamiKaydet(defter.hesap!.beklenenNakitKurus),
      );
    }
    if (_adim == 1 && defter.acik!.vardiya.sayimYontemi == null) {
      final devam = await onayla(
        context,
        baslik: 'Nakit sayılmadı',
        mesaj: 'Elinde hiç nakit yok mu? 0,00 TL olarak kaydedilecek.',
        evet: 'Evet, nakit yok',
        hayir: 'Sayacağım',
      );
      if (!devam || !mounted) return false;
      return dene(context, () => defter.sayimYontemiKaydet(SayimYontemi.adet));
    }
    if (_adim == 1 && defter.acik!.vardiya.sayimBekliyor) {
      final dogru = await onayla(
        context,
        baslik: 'Nakiti yeniden onayla',
        mesaj:
            'Sayımdan sonra nakit kayıtları değişti. Elinde şu an '
            '${paraBicimle(defter.hesap!.kayitliSayimKurus!)} mi var?',
        evet: 'Evet, bu kadar',
        hayir: 'Sayacağım',
      );
      if (!dogru || !mounted) return false;
      return dene(context, defter.sayimOnayla);
    }
    if (_adim == 2) {
      return dene(context, () => defter.pompaSatisiKaydet(_pompaKurus));
    }
    return true;
  }

  Future<void> _kapat() async {
    if (_mesgul) return;
    final defter = context.read<DefterProvider>();
    final id = defter.acik!.vardiya.id;
    final onay = await onayla(
      context,
      baslik: 'Vardiya kapatılsın mı?',
      mesaj: 'Kapattıktan sonra Geçmiş\'ten yeniden açabilirsin.',
      evet: 'Vardiyayı Kapat',
    );
    if (!onay || !mounted) return;
    setState(() => _mesgul = true);
    final oldu = await dene(context, defter.vardiyaKapat);
    if (!mounted) return;
    setState(() => _mesgul = false);
    if (oldu) {
      // Aradaki Özet kapanan vardiyayla birlikte boşalır; geri dönüş ana sayfaya.
      Navigator.pushAndRemoveUntil<void>(
        context,
        MaterialPageRoute(builder: (_) => VardiyaDetayEkrani(vardiyaId: id)),
        (yol) => yol.isFirst,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final defter = context.watch<DefterProvider>();
    if (defter.acik == null) return const Scaffold();
    final sonAdim = _adim == _basliklar.length - 1;
    return PopScope(
      canPop: _adim == 0,
      onPopInvokedWithResult: (cikti, _) {
        if (!cikti && !_mesgul) setState(() => _adim--);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            '${_adim + 1}/${_basliklar.length} · ${_basliklar[_adim]}',
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(8),
            child: LinearProgressIndicator(
              value: (_adim + 1) / _basliklar.length,
              minHeight: 8,
              color: Theme.of(context).colorScheme.primary,
              backgroundColor: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHigh,
            ),
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 10),
              Expanded(
                child: switch (_adim) {
                  0 => _kartlar(defter),
                  1 =>
                    _soruluyor(defter)
                        ? _NakitSorusu(
                            hesap: defter.hesap!,
                            onSay: () => setState(() => _sayimAcik = true),
                          )
                        : const NakitSayimi(),
                  2 => _pompaGirisi(),
                  _ => _Sonuc(defter: defter),
                },
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: sonAdim ? _kapat : _ileri,
                    child: Text(
                      sonAdim
                          ? 'Vardiyayı Kapat'
                          : _adim == 2 && _pompaKurus == null
                          ? 'Pompa Satışını Atla'
                          : _adim == 1 && _soruluyor(defter)
                          ? 'Evet, tutuyor'
                          : 'İleri',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kartlar(DefterProvider defter) {
    final hesap = defter.hesap!;
    final renkler = Theme.of(context).colorScheme;
    final tutanZemin = renkler.brightness == Brightness.dark
        ? const Color(0xFF1B5E20)
        : const Color(0xFFC8E6C9);
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      children: [
        const Text(
          'Elindeki fişlerle karşılaştır, tutanı işaretle. Tutmuyorsa kartın '
          'adına dokunup fişleri düzelt.',
          style: TextStyle(fontSize: 18),
        ),
        const SizedBox(height: 8),
        for (final kart in defter.gorunenKartlar)
          if (hesap.kart(kart.id!) case final toplam)
            Card(
              color: _bakildi(kart.id!, toplam) ? tutanZemin : renkler.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Color(kart.renk), width: 3),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => KartDetayEkrani(kartId: kart.id!),
                  ),
                ),
                leading: RenkNoktasi(kart.renk),
                title: Text(kart.ad),
                subtitle: Text(
                  '${toplam.adet} fiş · ${paraBicimle(toplam.kurus)}',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: renkler.onSurface,
                  ),
                ),
                // Fişi olmayan kartta bakılacak bir şey yok.
                trailing: toplam.adet == 0
                    ? null
                    : Transform.scale(
                        scale: 1.5,
                        child: Checkbox(
                          semanticLabel: '${kart.ad} fişleri tutuyor',
                          value: _bakildi(kart.id!, toplam),
                          onChanged: (isaretli) => setState(
                            () => isaretli!
                                ? _bakilan[kart.id!] = (
                                    toplam.adet,
                                    toplam.kurus,
                                  )
                                : _bakilan.remove(kart.id),
                          ),
                        ),
                      ),
              ),
            ),
        const SizedBox(height: 8),
        TutarSatiri(
          'Kart toplamı (${hesap.fisAdedi} fiş)',
          hesap.kartToplamKurus,
          kalin: true,
        ),
      ],
    );
  }

  Widget _pompaGirisi() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Vardiyanın toplam pompa satışını yaz. Bilmiyorsan boş bırakıp '
          'geçebilirsin.',
          style: TextStyle(fontSize: 18),
        ),
        const SizedBox(height: 8),
        GirisGostergesi(giris: _pompa),
        const SizedBox(height: 8),
        Expanded(
          child: TusTakimi(
            onTus: (tus) => setState(() {
              if (_eskiPompa && tus != silTusu) _pompa = '';
              _eskiPompa = false;
              _pompa = tutarTusBas(_pompa, tus);
            }),
          ),
        ),
      ],
    ),
  );
}

/// "Elinde bu kadar var mı?" sorusu. Tutuyorsa banknot saymaya gerek kalmaz.
class _NakitSorusu extends StatelessWidget {
  const _NakitSorusu({required this.hesap, required this.onSay});

  final VardiyaHesabi hesap;
  final VoidCallback onSay;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    children: [
      const Text(
        'Elindeki toplam nakit bu kadar mı?',
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 10),
      Container(
        height: 100,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          border: Border.all(
            width: 3,
            color: Theme.of(context).colorScheme.outline,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            paraBicimle(hesap.beklenenNakitKurus),
            key: const Key('nakitSorusu'),
            style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w900),
          ),
        ),
      ),
      const SizedBox(height: 10),
      BeklenenNakitDokumu(hesap),
      const SizedBox(height: 14),
      OutlinedButton(onPressed: onSay, child: const Text('Hayır, sayacağım')),
    ],
  );
}

class _Sonuc extends StatelessWidget {
  const _Sonuc({required this.defter});

  final DefterProvider defter;

  Future<void> _notYaz(BuildContext context) async {
    final not = await metinSor(
      context,
      baslik: 'Vardiya notu',
      baslangic: defter.acik!.vardiya.not ?? '',
      yardim: notUyarisi,
      enUzun: 300,
    );
    if (not == null || !context.mounted) return;
    await dene(context, () => defter.vardiyaNotuKaydet(not));
  }

  @override
  Widget build(BuildContext context) {
    final not = defter.acik!.vardiya.not;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      children: [
        SonucKutusu(defter.hesap!),
        const SizedBox(height: 12),
        HesapDokumu(defter.hesap!),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _notYaz(context),
          icon: const Icon(Icons.edit_note),
          label: Text(
            not ?? 'Vardiya notu ekle',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}
