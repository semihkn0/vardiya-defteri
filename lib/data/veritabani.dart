import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

const String veritabaniDosyasi = 'vardiya_defteri.db';

/// Şema adımları. Sıra numarası = şema sürümü: ilk eleman sürüm 1'i kurar.
///
/// Şemayı değiştirmek için listenin SONUNA yeni bir adım ekle. Yayınlanmış bir
/// adımı asla değiştirme; telefonlardaki veritabanları o adımla kurulmuştur.
const List<List<String>> semaAdimlari = [
  // Sürüm 1
  [
    '''
    CREATE TABLE kart (
      id     INTEGER PRIMARY KEY AUTOINCREMENT,
      ad     TEXT    NOT NULL CHECK (length(trim(ad)) > 0),
      renk   INTEGER NOT NULL,
      sira   INTEGER NOT NULL,
      aktif  INTEGER NOT NULL DEFAULT 1 CHECK (aktif IN (0,1))
    )''',
    '''
    CREATE TABLE vardiya (
      id                     INTEGER PRIMARY KEY AUTOINCREMENT,
      baslangic              INTEGER NOT NULL,
      bitis                  INTEGER,
      baslangic_bozuk_kurus  INTEGER NOT NULL DEFAULT 0
                             CHECK (baslangic_bozuk_kurus >= 0),
      pompa_satis_kurus      INTEGER CHECK (pompa_satis_kurus >= 0),
      sayim_yontemi          TEXT CHECK (sayim_yontemi IN ('adet','toplam')),
      sayilan_toplam_kurus   INTEGER CHECK (sayilan_toplam_kurus >= 0),
      not_metni              TEXT,
      durum                  TEXT NOT NULL DEFAULT 'acik'
                             CHECK (durum IN ('acik','kapali')),
      CHECK (durum = 'acik' OR bitis IS NOT NULL)
    )''',
    // Aynı anda tek açık vardiyayı veritabanı da garanti eder.
    '''
    CREATE UNIQUE INDEX tek_acik_vardiya ON vardiya(durum)
      WHERE durum = 'acik' ''',
    'CREATE INDEX vardiya_baslangic ON vardiya(baslangic)',
    '''
    CREATE TABLE fis (
      id           INTEGER PRIMARY KEY AUTOINCREMENT,
      vardiya_id   INTEGER NOT NULL REFERENCES vardiya(id) ON DELETE RESTRICT,
      kart_id      INTEGER NOT NULL REFERENCES kart(id) ON DELETE RESTRICT,
      tutar_kurus  INTEGER NOT NULL CHECK (tutar_kurus > 0),
      saat         INTEGER NOT NULL,
      not_metni    TEXT
    )''',
    'CREATE INDEX fis_vardiya_kart ON fis(vardiya_id, kart_id)',
    'CREATE INDEX fis_kart ON fis(kart_id)',
    '''
    CREATE TABLE nakit_teslim (
      id           INTEGER PRIMARY KEY AUTOINCREMENT,
      vardiya_id   INTEGER NOT NULL REFERENCES vardiya(id) ON DELETE RESTRICT,
      tutar_kurus  INTEGER NOT NULL CHECK (tutar_kurus > 0),
      saat         INTEGER NOT NULL,
      not_metni    TEXT
    )''',
    'CREATE INDEX teslim_vardiya ON nakit_teslim(vardiya_id)',
    '''
    CREATE TABLE nakit_sayim (
      vardiya_id   INTEGER NOT NULL REFERENCES vardiya(id) ON DELETE RESTRICT,
      tur          TEXT    NOT NULL CHECK (tur IN ('banknot','madeni')),
      deger_kurus  INTEGER NOT NULL CHECK (deger_kurus > 0),
      adet         INTEGER NOT NULL CHECK (adet >= 0),
      PRIMARY KEY (vardiya_id, tur, deger_kurus)
    )''',
  ],
  // Sürüm 2: telefona özel tercihler (tema).
  [
    '''
    CREATE TABLE ayar (
      ad     TEXT PRIMARY KEY,
      deger  TEXT NOT NULL
    )''',
  ],
  // Sürüm 3: nakit satışlar da kart fişleri gibi tek tek girilir.
  [
    '''
    CREATE TABLE nakit_giris (
      id           INTEGER PRIMARY KEY AUTOINCREMENT,
      vardiya_id   INTEGER NOT NULL REFERENCES vardiya(id) ON DELETE RESTRICT,
      tutar_kurus  INTEGER NOT NULL CHECK (tutar_kurus > 0),
      saat         INTEGER NOT NULL,
      not_metni    TEXT
    )''',
    'CREATE INDEX giris_vardiya ON nakit_giris(vardiya_id)',
  ],
];

int get semaSurumu => semaAdimlari.length;

/// [adimlar] yalnızca migration testlerinde değiştirilir. [kurulunca], dosya
/// yoktu da baştan oluşturulduysa çağrılır.
Future<Database> veritabaniAc({
  DatabaseFactory? fabrika,
  String? yol,
  List<List<String>> adimlar = semaAdimlari,
  void Function()? kurulunca,
}) async {
  final f = fabrika ?? databaseFactory;
  Future<void> uygula(Database db, int eski, int yeni) async {
    for (var surum = eski; surum < yeni; surum++) {
      for (final komut in adimlar[surum]) {
        await db.execute(komut);
      }
    }
  }

  return f.openDatabase(
    yol ?? p.join(await f.getDatabasesPath(), veritabaniDosyasi),
    options: OpenDatabaseOptions(
      version: adimlar.length,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
        // "Kaydedildi" denen kayıt, telefon o anda kapansa da diskte olsun.
        // Varsayılan değer telefondan telefona değişebiliyor.
        await db.rawQuery('PRAGMA journal_mode = TRUNCATE');
        await db.execute('PRAGMA synchronous = FULL');
      },
      onCreate: (db, surum) async {
        await uygula(db, 0, surum);
        kurulunca?.call();
      },
      onUpgrade: uygula,
      // Eski uygulama yeni veritabanını açarsa veri silinmez, açılış durur.
      onDowngrade: (db, eski, yeni) => throw StateError(
        'Veritabanı daha yeni bir uygulama sürümüne ait ($eski > $yeni).',
      ),
    ),
  );
}
