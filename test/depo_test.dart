import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vardiya_defteri/data/depo.dart';
import 'package:vardiya_defteri/data/kurtarma.dart';
import 'package:vardiya_defteri/data/veritabani.dart';
import 'package:vardiya_defteri/models/hesap.dart';
import 'package:vardiya_defteri/models/hazir_kartlar.dart';
import 'package:vardiya_defteri/models/kart.dart';
import 'package:vardiya_defteri/models/nakit.dart';
import 'package:vardiya_defteri/models/vardiya.dart';
import 'package:vardiya_defteri/models/vardiya_detayi.dart';
import 'package:vardiya_defteri/providers/defter_provider.dart';

import 'ortak.dart';

class _OkuyamayanDepo extends Depo {
  _OkuyamayanDepo(super.db);

  bool bozuk = false;

  @override
  Future<VardiyaDetayi?> acikVardiya() =>
      bozuk ? throw StateError('okunamadı') : super.acikVardiya();
}

void main() {
  late Depo depo;
  final aksam = DateTime(2026, 12, 31, 22);

  setUp(() async {
    depo = await bellekDeposu();
    await depo.kartlariEkle(const [
      Kart(ad: 'Ziraat Bankası', renk: 1, sira: 0),
      Kart(ad: 'Paro', renk: 2, sira: 1),
    ]);
  });
  tearDown(() => depo.db.close());

  Future<int> baslat([DateTime? zaman]) =>
      depo.vardiyaBaslat(zaman: zaman ?? aksam, baslangicBozukKurus: 0);

  test('aynı anda tek vardiya açık olabilir', () async {
    await baslat();
    await expectLater(baslat(), throwsA(isA<DefterHatasi>()));
    // Uygulama kuralı atlansa bile veritabanı izin vermez.
    await expectLater(
      depo.db.insert('vardiya', {'baslangic': 1, 'durum': 'acik'}),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('gece yarısını ve yılbaşını geçen vardiya bölünmez', () async {
    final id = await baslat();
    final once = DateTime(2026, 12, 31, 23, 50);
    final sonra = DateTime(2027, 1, 1, 1, 20);
    await depo.fisEkle(vardiyaId: id, kartId: 1, tutarKurus: 50000, saat: once);
    await depo.fisEkle(
      vardiyaId: id,
      kartId: 1,
      tutarKurus: 25050,
      saat: sonra,
    );
    await depo.nakitEkle(
      NakitTuru.teslim,
      vardiyaId: id,
      tutarKurus: 10000,
      saat: sonra,
    );
    await depo.sayimToplamiKaydet(id, 5000);
    await depo.pompaSatisiKaydet(id, 90050);
    await depo.vardiyaKapat(id, DateTime(2027, 1, 1, 6));

    final aralik = await depo.ayinVardiyalari(DateTime(2026, 12));
    expect(aralik, hasLength(1));
    expect(await depo.ayinVardiyalari(DateTime(2027)), isEmpty);

    final h = vardiyaHesapla(aralik.single);
    expect(h.kart(1).adet, 2);
    expect(h.kart(1).kurus, 75050);
    expect(h.durum, SonucDurumu.tam);
    expect(aralik.single.vardiya.bitis, DateTime(2027, 1, 1, 6));
  });

  test(
    'kapalı vardiya salt okunur; yeniden açılınca ilk bitiş korunur',
    () async {
      final id = await baslat();
      final bitis = DateTime(2027, 1, 1, 6);
      await depo.vardiyaKapat(id, bitis);

      await expectLater(
        depo.fisEkle(vardiyaId: id, kartId: 1, tutarKurus: 1, saat: bitis),
        throwsA(isA<DefterHatasi>()),
      );
      await expectLater(
        depo.pompaSatisiKaydet(id, 1),
        throwsA(isA<DefterHatasi>()),
      );

      await depo.vardiyaYenidenAc(id);
      expect((await depo.detay(id))!.vardiya.acik, isTrue);
      await depo.vardiyaKapat(id, DateTime(2027, 1, 5));
      expect((await depo.detay(id))!.vardiya.bitis, bitis);
    },
  );

  test('vardiya bütün kayıtlarıyla silinir, ötekilere dokunulmaz', () async {
    Future<int> dolu() async {
      final id = await baslat();
      await depo.fisEkle(vardiyaId: id, kartId: 1, tutarKurus: 1, saat: aksam);
      for (final tur in NakitTuru.values) {
        await depo.nakitEkle(tur, vardiyaId: id, tutarKurus: 2, saat: aksam);
      }
      await depo.sayimAdediKaydet(id, paraBirimleri.first, 3);
      return id;
    }

    const tablolar = ['fis', 'nakit_giris', 'nakit_teslim', 'nakit_sayim'];
    Future<List<Object?>> kalan(int id) async => [
      await depo.db.query('vardiya', where: 'id = ?', whereArgs: [id]),
      for (final t in tablolar)
        await depo.db.query(t, where: 'vardiya_id = ?', whereArgs: [id]),
    ];

    final ilk = await dolu();
    await depo.vardiyaKapat(ilk, aksam);
    final ikinci = await dolu();
    // Açık vardiya silinemez.
    await expectLater(depo.vardiyaSil(ikinci), throwsA(isA<DefterHatasi>()));
    await depo.vardiyaKapat(ikinci, aksam);
    final once = await kalan(ilk);
    expect(once, everyElement(hasLength(1)));

    await depo.vardiyaSil(ikinci);
    expect(await kalan(ikinci), everyElement(isEmpty));
    expect(await kalan(ilk), once);
    expect(await depo.kartlar(), isNotEmpty);
  });

  test('son vardiyalar: yalnızca kapalılar, yeniden eskiye', () async {
    final idler = <int>[];
    for (var gun = 1; gun <= 4; gun++) {
      final id = await depo.vardiyaBaslat(
        zaman: DateTime(2026, 12, gun),
        baslangicBozukKurus: 0,
      );
      if (gun < 4) await depo.vardiyaKapat(id, DateTime(2026, 12, gun, 8));
      idler.add(id);
    }
    final son = await depo.sonVardiyalar(2);
    expect([for (final d in son) d.vardiya.id], [idler[2], idler[1]]);
  });

  test('başka vardiya açıkken eski vardiya yeniden açılamaz', () async {
    final eski = await baslat();
    await depo.sayimToplamiKaydet(eski, 0);
    await depo.vardiyaKapat(eski, aksam);
    final yeni = await baslat();
    await expectLater(
      depo.vardiyaYenidenAc(eski),
      throwsA(isA<DefterHatasi>()),
    );
    expect((await depo.acikVardiya())?.vardiya.id, yeni);
    expect((await depo.detay(eski))!.vardiya.acik, isFalse);
  });

  test('telefonun saati geri gitse de son fiş son girilendir', () async {
    final id = await baslat();
    for (final (kurus, saat) in [
      (100, aksam),
      (200, aksam.subtract(const Duration(days: 365))),
    ]) {
      await depo.fisEkle(
        vardiyaId: id,
        kartId: 1,
        tutarKurus: kurus,
        saat: saat,
      );
    }
    expect((await depo.acikVardiya())!.fisler.last.tutarKurus, 200);
  });

  test('kayıt yazılıp ekran tazelenemezse "kaydedilmedi" denmez', () async {
    final id = await baslat();
    final okunmaz = _OkuyamayanDepo(depo.db);
    final defter = DefterProvider(okunmaz);
    await defter.yenile();
    okunmaz.bozuk = true;
    await expectLater(
      defter.fisEkle(1, 500),
      throwsA(
        isA<DefterHatasi>().having(
          (h) => h.mesaj,
          'mesaj',
          contains('Kaydedildi'),
        ),
      ),
    );
    expect((await depo.detay(id))!.fisler, hasLength(1));
  });

  test('fişi olan kart silinemez, fişsiz kart silinir', () async {
    final id = await baslat();
    final fis = await depo.fisEkle(
      vardiyaId: id,
      kartId: 1,
      tutarKurus: 100,
      saat: aksam,
    );
    await expectLater(depo.kartSil(1), throwsA(isA<DefterHatasi>()));
    await depo.kartSil(2);
    expect((await depo.kartlar()).single.id, 1);
    await depo.fisSil(fis);
    await depo.kartSil(1);
    expect(await depo.kartlar(), isEmpty);
  });

  test('fiş tutarı, kartı ve notu düzenlenir', () async {
    final id = await baslat();
    final fis = await depo.fisEkle(
      vardiyaId: id,
      kartId: 1,
      tutarKurus: 100,
      saat: aksam,
    );
    await depo.fisGuncelle(fis, kartId: 2, tutarKurus: 250, not: '  düzeltme ');
    final yeni = (await depo.detay(id))!.fisler.single;
    expect((yeni.kartId, yeni.tutarKurus, yeni.not), (2, 250, 'düzeltme'));
    expect(yeni.saat, aksam);
  });

  test(
    'sayım adedi üzerine yazılır, yöntemler arası geçişte veri kalır',
    () async {
      final id = await baslat();
      const besBanknot = ParaBirimi(ParaTuru.banknot, 500);
      const besMadeni = ParaBirimi(ParaTuru.madeni, 500);
      await depo.sayimAdediKaydet(id, besBanknot, 3);
      await depo.sayimAdediKaydet(id, besBanknot, 4);
      await depo.sayimAdediKaydet(id, besMadeni, 1);
      expect(vardiyaHesapla((await depo.detay(id))!).sayilanNakitKurus, 2500);

      await depo.sayimToplamiKaydet(id, 99900);
      expect(vardiyaHesapla((await depo.detay(id))!).sayilanNakitKurus, 99900);
      await depo.sayimYontemiKaydet(id, SayimYontemi.adet);
      expect(vardiyaHesapla((await depo.detay(id))!).sayilanNakitKurus, 2500);
    },
  );

  group('sayımdan sonra nakit değişirse', () {
    const ikiYuz = ParaBirimi(ParaTuru.banknot, 20000);
    late int id;

    Future<VardiyaDetayi> oku() async => (await depo.detay(id))!;

    /// 5.000 TL satış ve 1.000 TL teslim; 20 × 200 TL sayılmış vardiya.
    setUp(() async {
      id = await baslat();
      for (final (tur, kurus) in [
        (NakitTuru.giris, 500000),
        (NakitTuru.teslim, 100000),
      ]) {
        await depo.nakitEkle(
          tur,
          vardiyaId: id,
          tutarKurus: kurus,
          saat: aksam,
        );
      }
      await depo.sayimAdediKaydet(id, ikiYuz, 20);
      await depo.pompaSatisiKaydet(id, 500000);
    });

    Future<void> onayIster() async {
      final detay = await oku();
      expect(detay.vardiya.sayimBekliyor, isTrue);
      expect(detay.adet(ikiYuz), 20, reason: 'adetler silinmez');
      final h = vardiyaHesapla(detay);
      expect(h.durum, SonucDurumu.nakitSayilmadi);
      expect(h.farkKurus, isNull);
    }

    /// Kapatınca eski sayım değil, girilen nakitlere göre kalan yazılır.
    Future<void> kapaninca(int kalan) async {
      await depo.vardiyaKapat(id, aksam);
      final h = vardiyaHesapla(await oku());
      expect(h.sayilanNakitKurus, kalan);
    }

    for (final tur in NakitTuru.values) {
      NakitKaydi kayit(VardiyaDetayi d) =>
          (tur == NakitTuru.giris ? d.nakitGirisleri : d.teslimler).single;

      test('${tur.name} eklenince onay ister', () async {
        await depo.nakitEkle(
          tur,
          vardiyaId: id,
          tutarKurus: 200000,
          saat: aksam,
        );
        await onayIster();
        await kapaninca(tur == NakitTuru.giris ? 600000 : 200000);
      });

      test('${tur.name} düzenlenince onay ister', () async {
        await depo.nakitGuncelle(kayit(await oku()), tutarKurus: 300000);
        await onayIster();
        await kapaninca(200000);
      });

      test('${tur.name} silinince onay ister', () async {
        await depo.nakitSil(kayit(await oku()));
        await onayIster();
        // Satış silinince teslim satıştan fazla kalır; elde eksi nakit olmaz.
        await kapaninca(tur == NakitTuru.giris ? 0 : 500000);
      });
    }

    test('başlangıç bozuk parası değişince onay ister', () async {
      await depo.baslangicBozukKaydet(id, 0);
      expect((await oku()).vardiya.sayimBekliyor, isFalse);
      await depo.baslangicBozukKaydet(id, 50000);
      await onayIster();
      await kapaninca(450000);
      expect(vardiyaHesapla(await oku()).netNakitKurus, 500000);
    });

    test('eski sürümde yapılmış geçerli sayım kapatınca değişmez', () async {
      await depo.sayimAdediKaydet(id, ikiYuz, 19);
      await kapaninca(380000);
      expect(vardiyaHesapla(await oku()).farkKurus, -20000);
    });

    test('kapatılıp yeniden açılan vardiyada da onay ister', () async {
      await depo.vardiyaKapat(id, aksam);
      await depo.vardiyaYenidenAc(id);
      expect((await oku()).vardiya.sayimBekliyor, isFalse);
      await depo.nakitEkle(
        NakitTuru.teslim,
        vardiyaId: id,
        tutarKurus: 200000,
        saat: aksam,
      );
      await onayIster();
      await depo.sayimToplamiKaydet(id, 200000);
      await depo.vardiyaKapat(id, aksam);
      expect(vardiyaHesapla(await oku()).durum, SonucDurumu.tam);
    });

    test('adet düzeltmek onay sayılmaz, onaylanınca kapanır', () async {
      await depo.nakitEkle(
        NakitTuru.teslim,
        vardiyaId: id,
        tutarKurus: 200000,
        saat: aksam,
      );
      await onayIster();
      await depo.sayimAdediKaydet(id, ikiYuz, 10);
      await depo.sayimYontemiKaydet(id, SayimYontemi.adet);
      expect((await oku()).vardiya.sayimBekliyor, isTrue);
      await depo.sayimOnayla(id);
      await depo.vardiyaKapat(id, aksam);
      expect(vardiyaHesapla(await oku()).durum, SonucDurumu.tam);
    });

    test('kart fişi, not ve pompa satışı sayımı etkilemez', () async {
      await depo.fisEkle(
        vardiyaId: id,
        kartId: 1,
        tutarKurus: 100,
        saat: aksam,
      );
      await depo.pompaSatisiKaydet(id, 500100);
      await depo.vardiyaNotuKaydet(id, 'not');
      expect((await oku()).vardiya.sayimBekliyor, isFalse);
      await depo.vardiyaKapat(id, aksam);
    });
  });

  group('dosyadaki veritabanı', () {
    late Directory klasor;
    late String yol;

    setUp(() async {
      klasor = await Directory.systemTemp.createTemp('vardiya_test');
      yol = p.join(klasor.path, 'test.db');
    });
    tearDown(() => klasor.delete(recursive: true));

    Future<Database> ac([List<List<String>> adimlar = semaAdimlari]) =>
        veritabaniAc(
          fabrika: databaseFactoryFfiNoIsolate,
          yol: yol,
          adimlar: adimlar,
        );

    test('kapanıp açılınca kayıtlar durur', () async {
      var d = Depo(await ac());
      await d.kartlariEkle(const [Kart(ad: 'Paro', renk: 1)]);
      final id = await d.vardiyaBaslat(zaman: aksam, baslangicBozukKurus: 5000);
      await d.fisEkle(
        vardiyaId: id,
        kartId: 1,
        tutarKurus: 125050,
        saat: aksam,
      );
      await d.db.close();

      d = Depo(await ac());
      expect((await d.acikVardiya())?.vardiya.id, id);
      final detay = (await d.detay(id))!;
      expect(detay.vardiya.baslangicBozukKurus, 5000);
      expect(detay.fisler.single.tutarKurus, 125050);
      await d.db.close();
    });

    test('diske tam yazma açık', () async {
      final db = await ac();
      final kip = await db.rawQuery('PRAGMA synchronous');
      expect(kip.single.values.single, 2);
      await db.close();
    });

    Future<AcilanVeritabani> guvenli() =>
        guvenliAc(fabrika: databaseFactoryFfiNoIsolate, yol: yol);

    /// Kopyası alınmış, sonra bir fiş daha girilmiş açık vardiya.
    Future<void> kopyaliDefter() async {
      final a = await guvenli();
      expect(a.kurtarilanKopya, isNull);
      final d = Depo(a.db);
      await d.kartlariEkle(const [Kart(ad: 'Paro', renk: 1)]);
      final id = await d.vardiyaBaslat(zaman: aksam, baslangicBozukKurus: 0);
      for (var i = 0; i < 200; i++) {
        await d.fisEkle(vardiyaId: id, kartId: 1, tutarKurus: 100, saat: aksam);
      }
      await kopyaAl(d.db);
      await d.fisEkle(vardiyaId: id, kartId: 1, tutarKurus: 1, saat: aksam);
      await d.db.close();
    }

    Future<int> fisSayisi(Database db) async =>
        (await Depo(db).acikVardiya())!.fisler.length;

    test('sağlam dosyada kopyaya dönülmez', () async {
      await kopyaliDefter();
      final a = await guvenli();
      expect(a.kurtarilanKopya, isNull);
      expect(await fisSayisi(a.db), 201);
      await a.db.close();
    });

    test('Android dosyayı silerse kopyadan dönülür', () async {
      await kopyaliDefter();
      File(yol).deleteSync();
      final a = await guvenli();
      expect(a.kurtarilanKopya, isNotNull);
      expect(await fisSayisi(a.db), 200);
      await a.db.close();
    });

    test('dosyanın başı ya da ortası bozulursa kopyadan dönülür', () async {
      for (final yer in [0, 4096]) {
        for (final f in Directory(p.dirname(yol)).listSync()) {
          f.deleteSync();
        }
        await kopyaliDefter();
        final dosya = File(yol).openSync(mode: FileMode.append)
          ..setPositionSync(yer)
          ..writeFromSync(List.filled(4096 * 3, 0xAB))
          ..closeSync();
        expect(dosya.path, yol);
        final a = await guvenli();
        expect(a.kurtarilanKopya, isNotNull, reason: 'yer $yer');
        expect(await fisSayisi(a.db), 200);
        expect(File('$yol.bozuk').existsSync(), isTrue);
        await a.db.close();
      }
    });

    test('eski uygulama yeni dosyayı kopyayla ezmez', () async {
      await kopyaliDefter();
      final yeni = await ac([
        ...semaAdimlari,
        ['CREATE TABLE deneme (id INTEGER)'],
      ]);
      await yeni.close();
      await expectLater(guvenli(), throwsStateError);
      expect(File('$yol.bozuk').existsSync(), isFalse);
    });

    test('sürüm 1 veritabanı kayıtlarıyla güncel sürüme geçer', () async {
      final eski = await ac(semaAdimlari.sublist(0, 1));
      await eski.insert('kart', const Kart(ad: 'Paro', renk: 1).satira());
      await eski.close();

      final d = Depo(await ac());
      expect((await d.kartlar()).single.ad, 'Paro');
      expect(await d.ayarOku('tema'), isNull);
      await d.ayarYaz('tema', 'light');
      await d.ayarYaz('tema', 'dark');
      expect(await d.ayarOku('tema'), 'dark');
      await d.db.close();
    });

    test('eski sürümde yanlış renk alan bankalar düzelir', () async {
      const mavi = 0xFF1565C0, elleSecilen = 0xFFE30613;
      var db = await ac(semaAdimlari.sublist(0, 3));
      for (final kart in const [
        Kart(ad: 'ING', renk: mavi),
        Kart(ad: 'TEB', renk: elleSecilen),
        Kart(ad: 'Pompa 3', renk: mavi),
      ]) {
        await db.insert('kart', kart.satira());
      }
      await db.close();
      db = await ac();
      expect(
        [for (final s in await db.query('kart', orderBy: 'id')) s['renk']],
        [0xFFCF4A00, elleSecilen, mavi],
      );
      // Güncellemedeki renkler listedekilerle aynı olmalı.
      final gruplar = [
        ...hazirKartGruplari['Diğer bankalar']!,
        ...hazirKartGruplari['Katılım bankaları']!,
      ];
      for (final h in gruplar) {
        final renk = '0x${h.renk!.toRadixString(16).toUpperCase()}';
        expect(
          semaAdimlari[3].where(
            (k) => k.contains("'${h.ad}'") && k.contains('renk = $renk'),
          ),
          hasLength(1),
          reason: h.ad,
        );
      }
      await db.close();
    });

    test('sürüm 4 kayıtları korunur, açık vardiyanın sayımı sorulur', () async {
      var db = await ac(semaAdimlari.sublist(0, 4));
      await db.insert('kart', const Kart(ad: 'Paro', renk: 1).satira());
      Map<String, Object?> satir(int id, String durum) => {
        'id': id,
        'baslangic': id,
        'bitis': id == 1 ? 9 : null,
        'baslangic_bozuk_kurus': 700,
        'pompa_satis_kurus': 5000,
        'sayim_yontemi': 'adet',
        'sayilan_toplam_kurus': 800,
        'not_metni': 'not $id',
        'durum': durum,
      };
      final eski = {1: satir(1, 'kapali'), 2: satir(2, 'acik')};
      for (final v in eski.values) {
        final id = v['id'];
        await db.insert('vardiya', v);
        await db.insert('fis', {
          'vardiya_id': id,
          'kart_id': 1,
          'tutar_kurus': 300,
          'saat': 5,
        });
        for (final tablo in ['nakit_giris', 'nakit_teslim']) {
          await db.insert(tablo, {
            'vardiya_id': id,
            'tutar_kurus': 400,
            'saat': 6,
          });
        }
        await db.insert('nakit_sayim', {
          'vardiya_id': id,
          'tur': 'banknot',
          'deger_kurus': 500,
          'adet': 3,
        });
      }
      const tablolar = ['kart', 'fis', 'nakit_giris', 'nakit_teslim'];
      Future<List<Object?>> oku() async => [
        for (final t in [...tablolar, 'nakit_sayim']) await db.query(t),
      ];
      final once = await oku();
      await db.close();

      db = await ac();
      expect(await oku(), once);
      for (final v in await db.query('vardiya')) {
        final acik = v['durum'] == 'acik';
        expect(v, {
          ...eski[v['id']]!,
          'sayim_bekliyor': acik ? 1 : 0,
          'diger_sayim_bekliyor': 1,
        });
      }
      final kapali = (await Depo(db).detay(1))!;
      expect(vardiyaHesapla(kapali).sayilanNakitKurus, 1500);
      await db.close();
    });

    test(
      'sürüm 5 kayıtları korunur, eski adetlere dönülünce sorulur',
      () async {
        var db = await ac(semaAdimlari.sublist(0, 5));
        final vardiya = {
          'id': 1,
          'baslangic': 1,
          'bitis': 2,
          'baslangic_bozuk_kurus': 700,
          'pompa_satis_kurus': 5000,
          'sayim_yontemi': 'toplam',
          'sayilan_toplam_kurus': 800,
          'not_metni': 'not',
          'durum': 'kapali',
          'sayim_bekliyor': 0,
        };
        final sayim = {
          'vardiya_id': 1,
          'tur': 'banknot',
          'deger_kurus': 500,
          'adet': 3,
        };
        await db.insert('vardiya', vardiya);
        await db.insert('nakit_sayim', sayim);
        await db.insert('vardiya', {'id': 2, 'baslangic': 3, 'durum': 'acik'});
        await db.close();

        db = await ac();
        final satirlar = await db.query('vardiya', orderBy: 'id');
        expect(satirlar[0], {...vardiya, 'diger_sayim_bekliyor': 1});
        expect(satirlar[1]['diger_sayim_bekliyor'], 0);
        expect(await db.query('nakit_sayim'), [sayim]);

        final depo = Depo(db);
        expect(vardiyaHesapla((await depo.detay(1))!).sayilanNakitKurus, 800);
        await depo.sayimToplamiKaydet(2, 0);
        await depo.vardiyaKapat(2, aksam);
        await depo.vardiyaYenidenAc(1);
        await depo.sayimYontemiKaydet(1, SayimYontemi.adet);
        expect((await depo.detay(1))!.vardiya.sayimBekliyor, isTrue);
        await db.close();
      },
    );

    test('sürüm yükseltme veriyi korur, düşürme reddedilir', () async {
      var db = await ac();
      await db.insert('kart', const Kart(ad: 'Paro', renk: 1).satira());
      await db.close();

      final yeniSema = [
        ...semaAdimlari,
        ['ALTER TABLE kart ADD COLUMN deneme INTEGER NOT NULL DEFAULT 7'],
      ];
      db = await ac(yeniSema);
      expect((await db.query('kart')).single, containsPair('ad', 'Paro'));
      expect((await db.query('kart')).single, containsPair('deneme', 7));
      await db.close();

      await expectLater(ac(), throwsStateError);
      db = await ac(yeniSema);
      expect(await db.query('kart'), hasLength(1));
      await db.close();
    });
  });
}
