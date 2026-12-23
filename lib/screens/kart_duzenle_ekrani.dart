import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/hazir_kartlar.dart';
import '../models/kart.dart';
import '../providers/defter_provider.dart';
import '../widgets/diyaloglar.dart';
import '../widgets/ozet_satirlari.dart';
import '../widgets/tema.dart';

class KartDuzenleEkrani extends StatefulWidget {
  const KartDuzenleEkrani({super.key, required this.kart});

  final Kart kart;

  @override
  State<KartDuzenleEkrani> createState() => _KartDuzenleEkraniState();
}

class _KartDuzenleEkraniState extends State<KartDuzenleEkrani> {
  late final _ad = TextEditingController(text: widget.kart.ad);
  late int _renk = widget.kart.renk;
  late bool _aktif = widget.kart.aktif;
  late final Future<int> _fisSayisi = context
      .read<DefterProvider>()
      .depo
      .kartFisSayisi(widget.kart.id!);
  String? _adHatasi;

  @override
  void dispose() {
    _ad.dispose();
    super.dispose();
  }

  Future<void> _kaydet() async {
    final defter = context.read<DefterProvider>();
    final ad = _ad.text.trim();
    final hata = ad.isEmpty
        ? 'Kart adı boş olamaz'
        : defter.kartlar.any((k) => k.id != widget.kart.id && k.ad == ad)
        ? 'Bu adda başka bir kart var'
        : null;
    if (hata != null) {
      setState(() => _adHatasi = hata);
      return;
    }
    final oldu = await dene(
      context,
      () => defter.kartGuncelle(
        widget.kart.kopyala(ad: ad, renk: _renk, aktif: _aktif),
      ),
    );
    if (oldu && mounted) Navigator.pop(context);
  }

  Future<void> _sil() async {
    final onay = await onayla(
      context,
      baslik: '${widget.kart.ad} silinsin mi?',
      evet: 'Sil',
      tehlikeli: true,
    );
    if (!onay || !mounted) return;
    final oldu = await dene(
      context,
      () => context.read<DefterProvider>().kartSil(widget.kart.id!),
    );
    if (oldu && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kartı Düzenle')),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                TextField(
                  controller: _ad,
                  maxLength: 24,
                  textCapitalization: TextCapitalization.words,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Kart adı',
                    helperText: 'Kart numarası yazma.',
                    errorText: _adHatasi,
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (_) => setState(() => _adHatasi = null),
                ),
                const BolumBasligi('Renk'),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final MapEntry(key: renk, value: ad) in {
                      ...kartRenkleri,
                      ...bankaRenkleri,
                    }.entries)
                      Semantics(
                        label: ad,
                        button: true,
                        selected: _renk == renk,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => setState(() => _renk = renk),
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: Color(renk),
                              shape: BoxShape.circle,
                            ),
                            child: _renk == renk
                                ? Icon(
                                    Icons.check,
                                    color: ustYazi(Color(renk)),
                                    size: 34,
                                  )
                                : null,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _aktif,
                  onChanged: (aktif) => setState(() => _aktif = aktif),
                  title: const Text('Kullanılıyor'),
                  subtitle: const Text(
                    'Kapatırsan kart ana ekranda görünmez, eski fişleri durur.',
                  ),
                ),
                const SizedBox(height: 16),
                FutureBuilder(
                  future: _fisSayisi,
                  builder: (context, durum) => switch (durum.data) {
                    null => const SizedBox(),
                    0 => OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                      onPressed: _sil,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Kartı Sil'),
                    ),
                    final sayi => Text(
                      'Bu kartta $sayi fiş var. Silinemez; kullanmıyorsan '
                      '"Kullanılıyor" ayarını kapat.',
                      style: const TextStyle(fontSize: 16),
                    ),
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _kaydet,
                child: const Text('Kaydet'),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
