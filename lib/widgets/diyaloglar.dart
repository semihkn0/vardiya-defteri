import 'package:flutter/material.dart';

import '../data/depo.dart';
import 'tema.dart';

const String notUyarisi = 'Kart numarası veya müşteri adı yazma.';

void mesajGoster(BuildContext context, String mesaj) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(mesaj)));
}

/// [islem] başarısızsa nedenini gösterir ve false döner.
Future<bool> dene(BuildContext context, Future<void> Function() islem) async {
  try {
    await islem();
    return true;
  } catch (hata, iz) {
    if (hata is! DefterHatasi) {
      debugPrint('Beklenmeyen hata: $hata\n$iz');
    }
    if (context.mounted) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.error_outline, size: 40),
          title: const Text('İşlem yapılamadı'),
          content: Text(
            hata is DefterHatasi ? hata.mesaj : 'Beklenmeyen bir sorun oldu, bu işlem kaydedilmedi. Tekrar dene.',
            style: const TextStyle(fontSize: 18),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tamam'),
            ),
          ],
        ),
      );
    }
    return false;
  }
}

Future<bool> onayla(
  BuildContext context, {
  required String baslik,
  String? mesaj,
  required String evet,
  String hayir = 'Vazgeç',
  bool tehlikeli = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(baslik),
        content: mesaj == null
            ? null
            : Text(mesaj, style: const TextStyle(fontSize: 18)),
        actionsOverflowButtonSpacing: 8,
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(hayir),
          ),
          FilledButton(
            style: tehlikeli
                ? FilledButton.styleFrom(
                    backgroundColor: tehlikeRengi,
                    foregroundColor: Colors.white,
                  )
                : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(evet),
          ),
        ],
      ),
    ) ??
    false;

/// Tek satır metin sorar. Vazgeçilirse null döner.
Future<String?> metinSor(
  BuildContext context, {
  required String baslik,
  String baslangic = '',
  String? yardim,
  int enUzun = 120,
}) => showDialog<String>(
  context: context,
  builder: (context) => _MetinDiyalogu(
    baslik: baslik,
    baslangic: baslangic,
    yardim: yardim,
    enUzun: enUzun,
  ),
);

class _MetinDiyalogu extends StatefulWidget {
  const _MetinDiyalogu({
    required this.baslik,
    required this.baslangic,
    required this.yardim,
    required this.enUzun,
  });

  final String baslik;
  final String baslangic;
  final String? yardim;
  final int enUzun;

  @override
  State<_MetinDiyalogu> createState() => _MetinDiyaloguState();
}

class _MetinDiyaloguState extends State<_MetinDiyalogu> {
  late final _denetleyici = TextEditingController(text: widget.baslangic);

  @override
  void dispose() {
    _denetleyici.dispose();
    super.dispose();
  }

  void _tamam() => Navigator.pop(context, _denetleyici.text.trim());

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.baslik),
    content: TextField(
      controller: _denetleyici,
      autofocus: true,
      maxLength: widget.enUzun,
      textCapitalization: TextCapitalization.sentences,
      style: const TextStyle(fontSize: 20),
      decoration: InputDecoration(
        helperText: widget.yardim,
        helperMaxLines: 3,
        border: const OutlineInputBorder(),
      ),
      onSubmitted: (_) => _tamam(),
    ),
    actionsOverflowButtonSpacing: 8,
    actions: [
      OutlinedButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Vazgeç'),
      ),
      FilledButton(onPressed: _tamam, child: const Text('Tamam')),
    ],
  );
}
