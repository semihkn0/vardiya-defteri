import 'fis.dart';
import 'nakit.dart';
import 'vardiya.dart';

/// Bir vardiya ve ona bağlı bütün kayıtlar.
class VardiyaDetayi {
  const VardiyaDetayi({
    required this.vardiya,
    this.fisler = const [],
    this.nakitGirisleri = const [],
    this.teslimler = const [],
    this.sayimlar = const [],
  });

  final Vardiya vardiya;

  /// Eskiden yeniye sıralı.
  final List<Fis> fisler;

  /// Müşterilerden alınan nakit satışlar.
  final List<NakitKaydi> nakitGirisleri;

  /// Kasaya yapılan ara teslimler.
  final List<NakitKaydi> teslimler;
  final List<NakitSayim> sayimlar;

  List<Fis> kartFisleri(int kartId) => [
    for (final f in fisler)
      if (f.kartId == kartId) f,
  ];

  int adet(ParaBirimi birim) {
    for (final s in sayimlar) {
      if (s.birim == birim) return s.adet;
    }
    return 0;
  }
}
