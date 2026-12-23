import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/kart.dart';
import '../models/para.dart';
import '../widgets/diyaloglar.dart';
import '../widgets/ozet_satirlari.dart';
import '../widgets/tus_takimi.dart';

class TutarSonucu {
  const TutarSonucu({required this.kurus, this.not, this.kartId});

  final int kurus;
  final String? not;
  final int? kartId;
}

/// Tam ekran tuş takımıyla tek bir tutar sorar. Vazgeçilirse null döner.
Future<TutarSonucu?> tutarSor(
  BuildContext context, {
  required String baslik,
  required String onay,
  String? aciklama,
  int? baslangicKurus,
  bool sifirOlabilir = false,
  bool notSorulsun = false,
  String? not,
  List<Kart> kartlar = const [],
  int? kartId,
}) => Navigator.push<TutarSonucu>(
  context,
  MaterialPageRoute(
    builder: (_) => _TutarEkrani(
      baslik: baslik,
      onay: onay,
      aciklama: aciklama,
      baslangicKurus: baslangicKurus,
      sifirOlabilir: sifirOlabilir,
      notSorulsun: notSorulsun,
      not: not,
      kartlar: kartlar,
      kartId: kartId,
    ),
  ),
);

class _TutarEkrani extends StatefulWidget {
  const _TutarEkrani({
    required this.baslik,
    required this.onay,
    required this.aciklama,
    required this.baslangicKurus,
    required this.sifirOlabilir,
    required this.notSorulsun,
    required this.not,
    required this.kartlar,
    required this.kartId,
  });

  final String baslik;
  final String onay;
  final String? aciklama;
  final int? baslangicKurus;
  final bool sifirOlabilir;
  final bool notSorulsun;
  final String? not;

  /// Boş değilse fişin kartı da değiştirilebilir.
  final List<Kart> kartlar;
  final int? kartId;

  @override
  State<_TutarEkrani> createState() => _TutarEkraniState();
}

class _TutarEkraniState extends State<_TutarEkrani> {
  late String _giris = widget.baslangicKurus == null
      ? ''
      : kurustanGiris(widget.baslangicKurus!);
  late String? _not = widget.not;
  late int? _kartId = widget.kartId;
  bool _uyari = false;

  /// Düzenlemede ilk rakam eski tutarın yerine geçer; silme tuşu ise eski
  /// tutarı düzeltmeye devam eder.
  late bool _eskiTutar = widget.baslangicKurus != null;

  void _tusBas(String tus) => setState(() {
    if (_eskiTutar && tus != silTusu) _giris = '';
    _eskiTutar = false;
    _uyari = false;
    _giris = tutarTusBas(_giris, tus);
  });

  void _tamam() {
    final kurus = _giris.isEmpty ? 0 : paraAyristir(_giris);
    if (kurus == null || (kurus == 0 && !widget.sifirOlabilir)) {
      HapticFeedback.heavyImpact();
      setState(() {
        _giris = '';
        _uyari = true;
      });
      return;
    }
    Navigator.pop(
      context,
      TutarSonucu(kurus: kurus, not: _not, kartId: _kartId),
    );
  }

  Future<void> _notYaz() async {
    final yeni = await metinSor(
      context,
      baslik: 'Not',
      baslangic: _not ?? '',
      yardim: notUyarisi,
    );
    if (yeni != null && mounted) {
      setState(() => _not = yeni.isEmpty ? null : yeni);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.baslik)),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.aciklama != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  widget.aciklama!,
                  style: const TextStyle(fontSize: 18),
                ),
              ),
            if (widget.kartlar.isNotEmpty)
              DropdownButton<int>(
                value: _kartId,
                isExpanded: true,
                itemHeight: 56,
                items: [
                  for (final k in widget.kartlar)
                    DropdownMenuItem(
                      value: k.id,
                      child: Row(
                        children: [
                          RenkNoktasi(k.renk),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              k.ad,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                onChanged: (id) => setState(() => _kartId = id),
              ),
            GirisGostergesi(giris: _giris, uyari: _uyari),
            if (widget.notSorulsun)
              TextButton.icon(
                onPressed: _notYaz,
                icon: const Icon(Icons.edit_note),
                label: Text(
                  _not ?? 'Not ekle (isteğe bağlı)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            const SizedBox(height: 6),
            Expanded(child: TusTakimi(onTus: _tusBas)),
            const SizedBox(height: 8),
            FilledButton(onPressed: _tamam, child: Text(widget.onay)),
          ],
        ),
      ),
    ),
  );
}
