import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vardiya_defteri/data/depo.dart';
import 'package:vardiya_defteri/data/kurtarma.dart';
import 'package:vardiya_defteri/data/veritabani.dart';
import 'package:vardiya_defteri/models/hesap.dart';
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
      await expectLater(
        depo.vardiyaKapat(id, aksam),
        throwsA(isA<DefterHatasi>()),
      );
      await depo.sayimToplamiKaydet(id, 0);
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
