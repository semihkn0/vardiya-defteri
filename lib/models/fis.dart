class Fis {
  const Fis({
    required this.id,
    required this.vardiyaId,
    required this.kartId,
    required this.tutarKurus,
    required this.saat,
    this.not,
  });

  final int id;
  final int vardiyaId;
  final int kartId;
  final int tutarKurus;
  final DateTime saat;
  final String? not;

  factory Fis.satirdan(Map<String, Object?> s) => Fis(
    id: s['id'] as int,
    vardiyaId: s['vardiya_id'] as int,
    kartId: s['kart_id'] as int,
    tutarKurus: s['tutar_kurus'] as int,
    saat: DateTime.fromMillisecondsSinceEpoch(s['saat'] as int),
    not: s['not_metni'] as String?,
  );
}
