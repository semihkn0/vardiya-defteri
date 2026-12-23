/// giris: müşteriden alınan nakit satış. teslim: kasaya yapılan ara teslim.
enum NakitTuru {
  giris('nakit_giris'),
  teslim('nakit_teslim');

  const NakitTuru(this.tablo);

  final String tablo;
}

class NakitKaydi {
  const NakitKaydi({
    required this.tur,
    required this.id,
    required this.vardiyaId,
    required this.tutarKurus,
    required this.saat,
    this.not,
  });

  final NakitTuru tur;
  final int id;
  final int vardiyaId;
  final int tutarKurus;
  final DateTime saat;
  final String? not;

  factory NakitKaydi.satirdan(NakitTuru tur, Map<String, Object?> s) =>
      NakitKaydi(
        tur: tur,
        id: s['id'] as int,
        vardiyaId: s['vardiya_id'] as int,
        tutarKurus: s['tutar_kurus'] as int,
        saat: DateTime.fromMillisecondsSinceEpoch(s['saat'] as int),
        not: s['not_metni'] as String?,
      );
}

enum ParaTuru { banknot, madeni }

/// Sayımda kullanılan bir banknot ya da madeni para. 5 TL iki türde de vardır,
/// bu yüzden değer tek başına ayırt edici değildir.
class ParaBirimi {
  const ParaBirimi(this.tur, this.degerKurus);

  final ParaTuru tur;
  final int degerKurus;

  String get ad =>
      degerKurus >= 100 ? '${degerKurus ~/ 100} TL' : '$degerKurus kr';

  @override
  bool operator ==(Object other) =>
      other is ParaBirimi && other.tur == tur && other.degerKurus == degerKurus;

  @override
  int get hashCode => Object.hash(tur, degerKurus);
}

const List<ParaBirimi> paraBirimleri = [
  ParaBirimi(ParaTuru.banknot, 20000),
  ParaBirimi(ParaTuru.banknot, 10000),
  ParaBirimi(ParaTuru.banknot, 5000),
  ParaBirimi(ParaTuru.banknot, 2000),
  ParaBirimi(ParaTuru.banknot, 1000),
  ParaBirimi(ParaTuru.banknot, 500),
  ParaBirimi(ParaTuru.madeni, 500),
  ParaBirimi(ParaTuru.madeni, 100),
  ParaBirimi(ParaTuru.madeni, 50),
  ParaBirimi(ParaTuru.madeni, 25),
];

class NakitSayim {
  const NakitSayim({required this.birim, required this.adet});

  final ParaBirimi birim;
  final int adet;

  int get toplamKurus => birim.degerKurus * adet;

  factory NakitSayim.satirdan(Map<String, Object?> s) => NakitSayim(
    birim: ParaBirimi(
      ParaTuru.values.byName(s['tur'] as String),
      s['deger_kurus'] as int,
    ),
    adet: s['adet'] as int,
  );
}
