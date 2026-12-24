import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../models/fis.dart';
import '../models/hesap.dart';
import '../models/kart.dart';
import '../models/nakit.dart';
import '../models/vardiya.dart';
import '../models/vardiya_detayi.dart';

/// Kullanıcıya olduğu gibi gösterilebilecek, kurala takılan işlem hatası.
class DefterHatasi implements Exception {
  const DefterHatasi(this.mesaj);

  final String mesaj;

  @override
  String toString() => mesaj;
}

/// Veritabanı işlemleri. Her çağrı veri diske yazıldıktan sonra tamamlanır.
class Depo {
  Depo(this.db);

  final Database db;

  // --- Kartlar ---

  Future<List<Kart>> kartlar() async =>
      (await db.query('kart', orderBy: 'sira, id')).map(Kart.satirdan).toList();

  Future<void> kartlariEkle(List<Kart> yeniler) => db.transaction((t) async {
    for (final kart in yeniler) {
      await t.insert('kart', kart.satira());
    }
  });

  Future<void> kartGuncelle(Kart kart) =>
      db.update('kart', kart.satira(), where: 'id = ?', whereArgs: [kart.id]);

  Future<void> kartlariSirala(List<int> kimlikler) => db.transaction((t) async {
    for (var i = 0; i < kimlikler.length; i++) {
      await t.update(
        'kart',
        {'sira': i},
        where: 'id = ?',
        whereArgs: [kimlikler[i]],
      );
    }
  });

  Future<int> kartFisSayisi(int kartId) async =>
      Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM fis WHERE kart_id = ?', [
          kartId,
        ]),
      ) ??
      0;

  Future<void> kartSil(int kartId) => db.transaction((t) async {
    final fisler = await t.query(
      'fis',
      columns: ['id'],
      where: 'kart_id = ?',
      whereArgs: [kartId],
      limit: 1,
    );
    if (fisler.isNotEmpty) {
      throw const DefterHatasi('Fişi olan kart silinemez, pasife alabilirsin.');
    }
    await t.delete('kart', where: 'id = ?', whereArgs: [kartId]);
  });

  // --- Vardiya ---

  Future<int> vardiyaBaslat({
    required DateTime zaman,
    required int baslangicBozukKurus,
  }) => db.transaction((t) async {
    await _acikVardiyaOlmasin(t);
    return t.insert('vardiya', {
      'baslangic': zaman.millisecondsSinceEpoch,
      'baslangic_bozuk_kurus': baslangicBozukKurus,
      'durum': 'acik',
    });
  });

  Future<void> baslangicBozukKaydet(int vardiyaId, int kurus) =>
      db.transaction((t) async {
        final eski = await _acikVardiya(t, vardiyaId);
        if (eski['baslangic_bozuk_kurus'] == kurus) return;
        await t.update(
          'vardiya',
          {'baslangic_bozuk_kurus': kurus},
          where: 'id = ?',
          whereArgs: [vardiyaId],
        );
        await _sayimiBeklet(t, vardiyaId);
      });

  Future<void> pompaSatisiKaydet(int vardiyaId, int? kurus) =>
      _acikVardiyayiGuncelle(vardiyaId, {'pompa_satis_kurus': kurus});

  Future<void> vardiyaNotuKaydet(int vardiyaId, String? not) =>
      _acikVardiyayiGuncelle(vardiyaId, {'not_metni': _notTemizle(not)});

  /// Yeniden açılıp tekrar kapatılan vardiyada ilk bitiş saati korunur.
  ///
  /// Nakit sayılmaz: geçerli bir sayım yoksa girilenlere göre elde olması
  /// gereken nakit yazılır. Eski sürümde yapılmış geçerli sayıma dokunulmaz.
  Future<void> vardiyaKapat(int vardiyaId, DateTime zaman) =>
      db.transaction((t) async {
        final satir = await _acikVardiya(t, vardiyaId);
        if (satir['sayim_yontemi'] == null || satir['sayim_bekliyor'] == 1) {
          await _yontemeGec(t, vardiyaId, SayimYontemi.toplam);
          final beklenen = beklenenNakit(
            baslangicBozukKurus: satir['baslangic_bozuk_kurus'] as int,
            alinanKurus: await _nakitToplami(t, NakitTuru.giris, vardiyaId),
            teslimKurus: await _nakitToplami(t, NakitTuru.teslim, vardiyaId),
          );
          await t.update(
            'vardiya',
            // Elde eksi nakit olamaz; teslimler satışlardan fazlaysa 0 yazılır.
            {'sayilan_toplam_kurus': max(beklenen, 0), 'sayim_bekliyor': 0},
            where: 'id = ?',
            whereArgs: [vardiyaId],
          );
        }
        await t.update(
          'vardiya',
          {
            'durum': 'kapali',
            'bitis': satir['bitis'] ?? zaman.millisecondsSinceEpoch,
          },
          where: 'id = ?',
          whereArgs: [vardiyaId],
        );
      });

  Future<void> vardiyaYenidenAc(int vardiyaId) => db.transaction((t) async {
    await _acikVardiyaOlmasin(t);
    await t.update(
      'vardiya',
      {'durum': 'acik'},
      where: 'id = ?',
      whereArgs: [vardiyaId],
    );
  });

  /// Kapalı vardiyayı bütün kayıtlarıyla birlikte siler. Geri alınamaz.
  Future<void> vardiyaSil(int vardiyaId) => db.transaction((t) async {
    final satirlar = await t.query(
      'vardiya',
      columns: ['durum'],
      where: 'id = ?',
      whereArgs: [vardiyaId],
    );
    if (satirlar.isNotEmpty && satirlar.first['durum'] == 'acik') {
      throw const DefterHatasi('Açık vardiya silinemez. Önce kapat.');
    }
    for (final tablo in [
      'fis',
      for (final tur in NakitTuru.values) tur.tablo,
      'nakit_sayim',
    ]) {
      await t.delete(tablo, where: 'vardiya_id = ?', whereArgs: [vardiyaId]);
    }
    await t.delete('vardiya', where: 'id = ?', whereArgs: [vardiyaId]);
  });

  // --- Fişler ---

  Future<Fis> fisEkle({
    required int vardiyaId,
    required int kartId,
    required int tutarKurus,
    required DateTime saat,
    String? not,
  }) => db.transaction((t) async {
    await _acikVardiya(t, vardiyaId);
    final id = await t.insert('fis', {
      'vardiya_id': vardiyaId,
      'kart_id': kartId,
      'tutar_kurus': tutarKurus,
      'saat': saat.millisecondsSinceEpoch,
      'not_metni': _notTemizle(not),
    });
    return Fis(
      id: id,
      vardiyaId: vardiyaId,
      kartId: kartId,
      tutarKurus: tutarKurus,
      saat: saat,
      not: _notTemizle(not),
    );
  });

  Future<void> fisGuncelle(
    Fis fis, {
    required int kartId,
    required int tutarKurus,
    String? not,
  }) => db.transaction((t) async {
    await _acikVardiya(t, fis.vardiyaId);
    await t.update(
      'fis',
      {
        'kart_id': kartId,
        'tutar_kurus': tutarKurus,
        'not_metni': _notTemizle(not),
      },
      where: 'id = ?',
      whereArgs: [fis.id],
    );
  });

  Future<void> fisSil(Fis fis) => db.transaction((t) async {
    await _acikVardiya(t, fis.vardiyaId);
    await t.delete('fis', where: 'id = ?', whereArgs: [fis.id]);
  });

  // --- Nakit ---

  Future<void> nakitEkle(
    NakitTuru tur, {
    required int vardiyaId,
    required int tutarKurus,
    required DateTime saat,
    String? not,
  }) => db.transaction((t) async {
    await _acikVardiya(t, vardiyaId);
    await t.insert(tur.tablo, {
      'vardiya_id': vardiyaId,
      'tutar_kurus': tutarKurus,
      'saat': saat.millisecondsSinceEpoch,
      'not_metni': _notTemizle(not),
    });
    await _sayimiBeklet(t, vardiyaId);
  });

  Future<void> nakitGuncelle(
    NakitKaydi kayit, {
    required int tutarKurus,
    String? not,
  }) => db.transaction((t) async {
    await _acikVardiya(t, kayit.vardiyaId);
    await t.update(
      kayit.tur.tablo,
      {'tutar_kurus': tutarKurus, 'not_metni': _notTemizle(not)},
      where: 'id = ?',
      whereArgs: [kayit.id],
    );
    await _sayimiBeklet(t, kayit.vardiyaId);
  });

  Future<void> nakitSil(NakitKaydi kayit) => db.transaction((t) async {
    await _acikVardiya(t, kayit.vardiyaId);
    await t.delete(kayit.tur.tablo, where: 'id = ?', whereArgs: [kayit.id]);
    await _sayimiBeklet(t, kayit.vardiyaId);
  });

  Future<void> sayimYontemiKaydet(int vardiyaId, SayimYontemi yontem) =>
      db.transaction((t) async {
        await _acikVardiya(t, vardiyaId);
        await _yontemeGec(t, vardiyaId, yontem);
      });

  Future<void> sayimAdediKaydet(int vardiyaId, ParaBirimi birim, int adet) =>
      db.transaction((t) async {
        await _acikVardiya(t, vardiyaId);
        // UPSERT Android 11 öncesinde yok; REPLACE hepsinde çalışır.
        await t.insert('nakit_sayim', {
          'vardiya_id': vardiyaId,
          'tur': birim.tur.name,
          'deger_kurus': birim.degerKurus,
          'adet': adet,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        await _yontemeGec(t, vardiyaId, SayimYontemi.adet);
      });

  Future<void> sayimToplamiKaydet(int vardiyaId, int kurus) =>
      db.transaction((t) async {
        await _acikVardiya(t, vardiyaId);
        await _yontemeGec(t, vardiyaId, SayimYontemi.toplam);
        await t.update(
          'vardiya',
          {'sayilan_toplam_kurus': kurus, 'sayim_bekliyor': 0},
          where: 'id = ?',
          whereArgs: [vardiyaId],
        );
      });

  /// Nakit değiştikten sonra girilmiş sayımın hâlâ doğru olduğu onaylandı.
  Future<void> sayimOnayla(int vardiyaId) =>
      _acikVardiyayiGuncelle(vardiyaId, {'sayim_bekliyor': 0});

  // --- Okuma ---

  Future<VardiyaDetayi?> detay(int vardiyaId) async {
    final sonuc = await _detaylar('id = ?', [vardiyaId]);
    return sonuc.isEmpty ? null : sonuc.first;
  }

  Future<VardiyaDetayi?> acikVardiya() async {
    final sonuc = await _detaylar("durum = 'acik'", const []);
    return sonuc.isEmpty ? null : sonuc.first;
  }

  /// [ay] içinde BAŞLAYAN vardiyalar, yeniden eskiye. Gece yarısını geçen vardiya
  /// bölünmez; tümüyle başladığı aya aittir.
  Future<List<VardiyaDetayi>> ayinVardiyalari(DateTime ay) =>
      _detaylar('baslangic >= ? AND baslangic < ?', [
        DateTime(ay.year, ay.month).millisecondsSinceEpoch,
        DateTime(ay.year, ay.month + 1).millisecondsSinceEpoch,
      ]);

  /// En son başlayan [adet] kapalı vardiya, yeniden eskiye.
  Future<List<VardiyaDetayi>> sonVardiyalar(int adet) => _detaylar(
    "id IN (SELECT id FROM vardiya WHERE durum = 'kapali' "
    'ORDER BY baslangic DESC, id DESC LIMIT ?)',
    [adet],
  );

  Future<List<VardiyaDetayi>> _detaylar(
    String kosul,
    List<Object?> args,
  ) async {
    // Tek gidişte okunur; hem hızlıdır hem de bütün tablolar aynı ana aittir.
    // Kayıtlar saate göre değil giriş sırasına göre dizilir: telefonun saati
    // geri giderse "son fiş" yanlış çıkar, Geri Al başka fişi silerdi.
    final toplu = db.batch()
      ..query(
        'vardiya',
        where: kosul,
        whereArgs: args,
        orderBy: 'baslangic DESC, id DESC',
      );
    void ekle(String tablo, String sira) => toplu.query(
      tablo,
      where: 'vardiya_id IN (SELECT id FROM vardiya WHERE $kosul)',
      whereArgs: args,
      orderBy: sira,
    );
    ekle('fis', 'id');
    ekle(NakitTuru.giris.tablo, 'id');
    ekle(NakitTuru.teslim.tablo, 'id');
    ekle('nakit_sayim', 'tur, deger_kurus DESC');
    final sonuc = [
      for (final satirlar in await toplu.commit())
        (satirlar! as List).cast<Map<String, Object?>>(),
    ];

    Map<int, List<T>> grupla<T>(
      List<Map<String, Object?>> satirlar,
      T Function(Map<String, Object?>) cevir,
    ) {
      final gruplar = <int, List<T>>{};
      for (final s in satirlar) {
        (gruplar[s['vardiya_id'] as int] ??= []).add(cevir(s));
      }
      return gruplar;
    }

    final fisler = grupla(sonuc[1], Fis.satirdan);
    final girisler = grupla(
      sonuc[2],
      (s) => NakitKaydi.satirdan(NakitTuru.giris, s),
    );
    final teslimler = grupla(
      sonuc[3],
      (s) => NakitKaydi.satirdan(NakitTuru.teslim, s),
    );
    final sayimlar = grupla(sonuc[4], NakitSayim.satirdan);
    return [
      for (final v in sonuc[0].map(Vardiya.satirdan))
        VardiyaDetayi(
          vardiya: v,
          fisler: fisler[v.id] ?? const [],
          nakitGirisleri: girisler[v.id] ?? const [],
          teslimler: teslimler[v.id] ?? const [],
          sayimlar: sayimlar[v.id] ?? const [],
        ),
    ];
  }

  // --- Ayarlar ---

  Future<String?> ayarOku(String ad) async {
    final satirlar = await db.query('ayar', where: 'ad = ?', whereArgs: [ad]);
    return satirlar.isEmpty ? null : satirlar.first['deger'] as String;
  }

  Future<void> ayarYaz(String ad, String deger) => db.insert('ayar', {
    'ad': ad,
    'deger': deger,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  // --- Yardımcılar ---

  Future<void> _acikVardiyayiGuncelle(
    int vardiyaId,
    Map<String, Object?> degerler,
  ) => db.transaction((t) async {
    await _acikVardiya(t, vardiyaId);
    await t.update(
      'vardiya',
      degerler,
      where: 'id = ?',
      whereArgs: [vardiyaId],
    );
  });

  /// Nakit değişince eski sayımı yeniden onaya düşürür. Girilmiş adetler ve
  /// toplam silinmez; adet düzeltmek ya da yöntem değiştirmek onay sayılmaz.
  Future<void> _sayimiBeklet(Transaction t, int vardiyaId) => t.update(
    'vardiya',
    {'sayim_bekliyor': 1, 'diger_sayim_bekliyor': 1},
    where: 'id = ? AND sayim_yontemi IS NOT NULL',
    whereArgs: [vardiyaId],
  );

  /// Sayım yöntemini seçer. Yöntem değişiyorsa iki sayımın onay işareti de yer
  /// değiştirir; nakit değişmeden önceki adetlere dönülürse onay yine istenir.
  Future<void> _yontemeGec(
    Transaction t,
    int vardiyaId,
    SayimYontemi yontem,
  ) async {
    await t.rawUpdate(
      'UPDATE vardiya SET sayim_bekliyor = diger_sayim_bekliyor, '
      'diger_sayim_bekliyor = sayim_bekliyor '
      'WHERE id = ? AND sayim_yontemi <> ?',
      [vardiyaId, yontem.name],
    );
    await t.update(
      'vardiya',
      {'sayim_yontemi': yontem.name},
      where: 'id = ?',
      whereArgs: [vardiyaId],
    );
  }

  Future<int> _nakitToplami(Transaction t, NakitTuru tur, int vardiyaId) async {
    final satirlar = await t.query(
      tur.tablo,
      columns: ['tutar_kurus'],
      where: 'vardiya_id = ?',
      whereArgs: [vardiyaId],
    );
    return satirlar.fold<int>(0, (t, s) => t + (s['tutar_kurus']! as int));
  }

  /// Kapalı vardiyaya yazılmasını engeller.
  Future<Map<String, Object?>> _acikVardiya(
    Transaction t,
    int vardiyaId,
  ) async {
    final satirlar = await t.query(
      'vardiya',
      where: "id = ? AND durum = 'acik'",
      whereArgs: [vardiyaId],
    );
    if (satirlar.isEmpty) {
      throw const DefterHatasi('Bu vardiya kapalı. Önce yeniden açmalısın.');
    }
    return satirlar.first;
  }

  Future<void> _acikVardiyaOlmasin(Transaction t) async {
    final acik = await t.query('vardiya', where: "durum = 'acik'", limit: 1);
    if (acik.isNotEmpty) {
      throw const DefterHatasi('Zaten açık bir vardiya var. Önce onu kapat.');
    }
  }

  static String? _notTemizle(String? not) {
    final temiz = not?.trim() ?? '';
    return temiz.isEmpty ? null : temiz;
  }
}
