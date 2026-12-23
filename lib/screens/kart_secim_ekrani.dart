import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/hazir_kartlar.dart';
import '../providers/defter_provider.dart';
import '../widgets/diyaloglar.dart';

/// Hazır banka ve kart listesi. İlk açılışta kurulum ekranı, sonrasında
/// Ayarlar > Kart Ekle olarak kullanılır.
class KartSecimEkrani extends StatefulWidget {
  const KartSecimEkrani({super.key, required this.ilkKurulum});

  final bool ilkKurulum;

  @override
  State<KartSecimEkrani> createState() => _KartSecimEkraniState();
}

class _KartSecimEkraniState extends State<KartSecimEkrani> {
  final List<HazirKart> _elle = [];
  late final Set<HazirKart> _secilen = {
    if (widget.ilkKurulum) ...varsayilanKartlar,
  };
  bool _kaydediyor = false;

  Future<void> _elleEkle() async {
    final ad = await metinSor(
      context,
      baslik: 'Kart veya banka adı',
      yardim: 'Kart numarası yazma.',
      enUzun: 24,
    );
    if (ad == null || ad.isEmpty || !mounted) return;
    setState(() {
      final kart = HazirKart(ad);
      _elle.add(kart);
      _secilen.add(kart);
    });
  }

  Future<void> _kaydet() async {
    if (_kaydediyor) return;
    setState(() => _kaydediyor = true);
    final defter = context.read<DefterProvider>();
    // Ekrandaki sıra korunur; işaretleme sırası değil.
    final sirali = [
      for (final grup in [...hazirKartGruplari.values, _elle])
        for (final k in grup)
          if (_secilen.contains(k)) k,
    ];
    final oldu = await dene(
      context,
      () =>
          defter.kartlariEkle(kartlariHazirla(sirali, mevcut: defter.kartlar)),
    );
    if (!mounted) return;
    setState(() => _kaydediyor = false);
    if (oldu && !widget.ilkKurulum) Navigator.pop(context);
  }

  Widget _grup(String baslik, List<HazirKart> kartlar, Set<String> ekli) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 8),
            child: Text(
              baslik,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in kartlar)
                FilterChip(
                  label: Text(ekli.contains(k.ad) ? '${k.ad} (ekli)' : k.ad),
                  selected: _secilen.contains(k),
                  onSelected: (secildi) => setState(
                    () => secildi ? _secilen.add(k) : _secilen.remove(k),
                  ),
                  // Tik işareti kutucuğu genişletip düzeni kaydırıyordu.
                  showCheckmark: false,
                  selectedColor: Theme.of(context).colorScheme.primary,
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  side: BorderSide(
                    width: 1.5,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 12,
                  ),
                  labelStyle: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: _secilen.contains(k)
                        ? Theme.of(context).colorScheme.onPrimary
                        : Theme.of(context).colorScheme.onSurface,
                  ),
                ),
            ],
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final ekli = {
      for (final k in context.watch<DefterProvider>().kartlar) k.ad,
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.ilkKurulum ? 'Hoş geldin' : 'Kart Ekle'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  if (widget.ilkKurulum) ...[
                    const Text(
                      'Hangilerini kullanıyorsun?',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Yaygın olanlar işaretli. Kullanmadıklarına dokunup '
                      'işaretini kaldır. Sonradan Ayarlar\'dan ad, renk '
                      've sırayı değiştirebilirsin.',
                      style: TextStyle(fontSize: 17),
                    ),
                    const SizedBox(height: 10),
                  ],
                  const Text(
                    'Bankayı müşterinin kartına göre değil, fişin çıktığı POS '
                    'cihazına göre seç.',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  for (final MapEntry(key: ad, value: kartlar)
                      in hazirKartGruplari.entries)
                    _grup(ad, kartlar, ekli),
                  if (_elle.isNotEmpty) _grup('Elle eklenenler', _elle, ekli),
                  const SizedBox(height: 18),
                  OutlinedButton.icon(
                    onPressed: _elleEkle,
                    icon: const Icon(Icons.add),
                    label: const Text('Listede yok, elle yaz'),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _secilen.isEmpty || _kaydediyor ? null : _kaydet,
                  child: Text(
                    _secilen.isEmpty
                        ? 'En az bir kart seç'
                        : widget.ilkKurulum
                        ? '${_secilen.length} kartla başla'
                        : '${_secilen.length} kart ekle',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
