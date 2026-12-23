class Kart {
  const Kart({
    this.id,
    required this.ad,
    required this.renk,
    this.sira = 0,
    this.aktif = true,
  });

  final int? id;
  final String ad;

  /// ARGB renk değeri.
  final int renk;
  final int sira;
  final bool aktif;

  Kart kopyala({String? ad, int? renk, int? sira, bool? aktif}) => Kart(
    id: id,
    ad: ad ?? this.ad,
    renk: renk ?? this.renk,
    sira: sira ?? this.sira,
    aktif: aktif ?? this.aktif,
  );

  factory Kart.satirdan(Map<String, Object?> s) => Kart(
    id: s['id'] as int,
    ad: s['ad'] as String,
    renk: s['renk'] as int,
    sira: s['sira'] as int,
    aktif: s['aktif'] == 1,
  );

  Map<String, Object?> satira() => {
    if (id != null) 'id': id,
    'ad': ad,
    'renk': renk,
    'sira': sira,
    'aktif': aktif ? 1 : 0,
  };
}
