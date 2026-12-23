import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/para.dart';

/// Bulunduğu alanı dolduran büyük sayı tuş takımı.
class TusTakimi extends StatelessWidget {
  const TusTakimi({super.key, required this.onTus, this.virgullu = true});

  /// Rakam, "," ya da [silTusu] ile çağrılır.
  final ValueChanged<String> onTus;
  final bool virgullu;

  @override
  Widget build(BuildContext context) {
    final satirlar = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      [virgullu ? ',' : '', '0', silTusu],
    ];
    return Column(
      children: [
        for (final satir in satirlar)
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final tus in satir)
                  Expanded(
                    child: tus.isEmpty
                        ? const SizedBox()
                        : _Tus(tus: tus, onTus: onTus),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Tus extends StatelessWidget {
  const _Tus({required this.tus, required this.onTus});

  final String tus;
  final ValueChanged<String> onTus;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(3),
    child: Material(
      color: tus == silTusu
          ? Theme.of(context).colorScheme.surfaceContainerHighest
          : Theme.of(context).colorScheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTus(tus);
        },
        child: Center(
          child: tus == silTusu
              ? const Icon(
                  Icons.backspace_outlined,
                  size: 32,
                  semanticLabel: 'Sil',
                )
              : FittedBox(
                  child: Text(
                    tus,
                    semanticsLabel: tus == ',' ? 'Virgül' : tus,
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
        ),
      ),
    ),
  );
}

/// Sık geçen yuvarlak tutarlar. Dokununca yalnızca tutar kutusunu doldurur;
/// kaydetmek yine Kaydet düğmesiyledir.
class HazirTutarlar extends StatelessWidget {
  const HazirTutarlar({super.key, required this.onSec});

  static const List<int> kuruslar = [50000, 100000, 150000, 200000];

  final ValueChanged<int> onSec;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final kurus in kuruslar)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                onSec(kurus);
              },
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  // "1.000,00 TL" yerine "1.000"
                  paraBicimle(kurus).split(',').first,
                  semanticsLabel: paraBicimle(kurus),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// Yazılmakta olan tutarı ya da adedi büyük harflerle gösterir.
class GirisGostergesi extends StatelessWidget {
  const GirisGostergesi({
    super.key,
    required this.giris,
    this.birim = 'TL',
    this.uyari = false,
    this.boy = 76,
  });

  final String giris;
  final String birim;

  /// Tutar yazılmadan kaydedilmek istenince kutu kırmızıya döner. Alttan çıkan
  /// mesaj Kaydet düğmesini kapattığı için uyarı burada gösterilir.
  final bool uyari;
  final double boy;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    height: boy,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    decoration: BoxDecoration(
      border: Border.all(
        width: uyari ? 4 : 2.5,
        color: uyari
            ? Theme.of(context).colorScheme.error
            : Theme.of(context).colorScheme.outline,
      ),
      borderRadius: BorderRadius.circular(14),
    ),
    alignment: Alignment.centerRight,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        uyari ? 'Önce tutarı yaz' : '${girisiGoster(giris)} $birim',
        key: const Key('giris'),
        style: TextStyle(
          fontSize: 48,
          fontWeight: FontWeight.w900,
          color: uyari
              ? Theme.of(context).colorScheme.error
              : giris.isEmpty
              ? Theme.of(context).colorScheme.onSurfaceVariant
              : Theme.of(context).colorScheme.onSurface,
        ),
      ),
    ),
  );
}
