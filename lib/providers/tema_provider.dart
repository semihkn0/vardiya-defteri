import 'package:flutter/material.dart';

import '../data/depo.dart';

const String _temaAyari = 'tema';

/// Açık / koyu tema tercihi. Uygulama kapansa da hatırlanır.
class TemaProvider extends ChangeNotifier {
  TemaProvider(this.depo);

  final Depo depo;

  // Seçilmemişse açık: güneş altında koyu ekran okunmaz.
  ThemeMode _mod = ThemeMode.light;
  ThemeMode get mod => _mod;

  Future<void> yukle() async {
    final kayit = await depo.ayarOku(_temaAyari);
    _mod = ThemeMode.values.asNameMap()[kayit] ?? ThemeMode.light;
    notifyListeners();
  }

  Future<void> degistir(ThemeMode mod) async {
    _mod = mod;
    notifyListeners();
    await depo.ayarYaz(_temaAyari, mod.name);
  }
}
