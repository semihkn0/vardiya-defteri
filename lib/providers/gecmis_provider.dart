import 'package:flutter/foundation.dart';

import '../data/depo.dart';
import '../models/hesap.dart';
import '../models/vardiya_detayi.dart';

/// Geçmiş ekranında seçili ayın vardiyaları ve özeti.
class GecmisProvider extends ChangeNotifier {
  GecmisProvider(this.depo, DateTime bugun)
    : _ay = DateTime(bugun.year, bugun.month) {
    yukle();
  }

  final Depo depo;
  DateTime _ay;
  List<VardiyaDetayi>? _detaylar;
  AylikOzet? _ozet;
  bool _kapandi = false;

  DateTime get ay => _ay;

  /// Yüklenirken null.
  List<VardiyaDetayi>? get detaylar => _detaylar;
  AylikOzet? get ozet => _ozet;

  Future<void> ayDegistir(int fark) {
    _ay = DateTime(_ay.year, _ay.month + fark);
    _detaylar = null;
    _ozet = null;
    notifyListeners();
    return yukle();
  }

  Future<void> yukle() async {
    final istenen = _ay;
    final sonuc = await depo.ayinVardiyalari(istenen);
    // Hızlı ay geçişinde geç gelen eski sonuç gösterilmesin.
    if (_kapandi || istenen != _ay) return;
    _detaylar = sonuc;
    _ozet = aylikOzetHesapla(sonuc);
    notifyListeners();
  }

  @override
  void dispose() {
    _kapandi = true;
    super.dispose();
  }
}
