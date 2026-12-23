enum VardiyaDurumu { acik, kapali }

/// Nakit nasıl sayıldı: banknot/madeni para adetleriyle mi, doğrudan toplamla mı?
enum SayimYontemi { adet, toplam }

class Vardiya {
  const Vardiya({
    required this.id,
    required this.baslangic,
    this.bitis,
    this.baslangicBozukKurus = 0,
    this.pompaSatisKurus,
    this.sayimYontemi,
    this.sayilanToplamKurus,
    this.sayimBekliyor = false,
    this.not,
    this.durum = VardiyaDurumu.acik,
  });

  final int id;
  final DateTime baslangic;

  /// Yeniden açılan vardiyada ilk bitiş saati korunur; açık olup olmadığına
  /// [durum] ile bakılır.
  final DateTime? bitis;
  final int baslangicBozukKurus;

  /// null: pompa satışı girilmedi.
  final int? pompaSatisKurus;

  /// null: nakit henüz sayılmadı.
  final SayimYontemi? sayimYontemi;
  final int? sayilanToplamKurus;

  /// Sayımdan sonra nakit satış, teslim ya da başlangıç bozuk parası değişti;
  /// sayım yeniden onaylanmadan hesaba katılmaz.
  final bool sayimBekliyor;
  final String? not;
  final VardiyaDurumu durum;

  bool get acik => durum == VardiyaDurumu.acik;

  factory Vardiya.satirdan(Map<String, Object?> s) => Vardiya(
    id: s['id'] as int,
    baslangic: DateTime.fromMillisecondsSinceEpoch(s['baslangic'] as int),
    bitis: s['bitis'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(s['bitis'] as int),
    baslangicBozukKurus: s['baslangic_bozuk_kurus'] as int,
    pompaSatisKurus: s['pompa_satis_kurus'] as int?,
    sayimYontemi: s['sayim_yontemi'] == null
        ? null
        : SayimYontemi.values.byName(s['sayim_yontemi'] as String),
    sayilanToplamKurus: s['sayilan_toplam_kurus'] as int?,
    sayimBekliyor: s['sayim_bekliyor'] == 1,
    not: s['not_metni'] as String?,
    durum: VardiyaDurumu.values.byName(s['durum'] as String),
  );
}
