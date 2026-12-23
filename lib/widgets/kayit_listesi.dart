import 'package:flutter/material.dart';

import '../models/kart.dart';
import '../models/para.dart';
import 'ozet_satirlari.dart';

/// Saatli tutar kaydı: dokununca düzenlenir, çöp kutusuyla silinir.
class KayitKutucugu extends StatelessWidget {
  const KayitKutucugu({
    super.key,
    required this.sira,
    required this.tutarKurus,
    required this.saat,
    required this.not,
    this.kart,
    this.onDuzenle,
    this.onSil,
  });

  final int sira;
  final int tutarKurus;
  final String saat;
  final String? not;

  /// Verilirse sıra numarası yerine kartın rengi, saatin yanında adı görünür.
  final Kart? kart;

  /// null ise kayıt salt okunurdur.
  final VoidCallback? onDuzenle;
  final VoidCallback? onSil;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onDuzenle,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
    leading: SizedBox(
      width: 36,
      child: switch (kart) {
        final kart? => Align(
          alignment: Alignment.centerLeft,
          child: RenkNoktasi(kart.renk),
        ),
        null => Text(
          '$sira.',
          style: TextStyle(
            fontSize: 17,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      },
    ),
    title: Text(paraBicimle(tutarKurus)),
    subtitle: Text([?kart?.ad, saat, ?not].join(' · ')),
    trailing: onSil == null
        ? null
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Düzenle',
                iconSize: 30,
                onPressed: onDuzenle,
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Sil',
                iconSize: 30,
                onPressed: onSil,
                icon: Icon(
                  Icons.delete_outline,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ],
          ),
  );
}
