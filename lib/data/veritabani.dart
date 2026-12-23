import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

const String veritabaniDosyasi = 'vardiya_defteri.db';

/// Sürüm 4'ten önce bankalara sırayla dağıtılan renkler. Değiştirme.
const String _eskiOtomatikRenkler =
    '0xFF1565C0, 0xFF6A1B9A, 0xFF00838F, 0xFFC2185B, 0xFF5D4037, '
    '0xFF546E7A, 0xFF1A237E, 0xFF212121, 0xFF7E57C2, 0xFF0277BD';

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
  // Sürüm 4: ilk sürümde rastgele renk alan bankalar kendi rengine geçer. Elle
  // seçilmiş banka renklerine dokunulmaz.
  [
    "UPDATE kart SET renk = 0xFF006BB1 WHERE ad = 'DenizBank' "
        'AND renk IN ($_eskiOtomatikRenkler)',
    "UPDATE kart SET renk = 0xFF0A5FD0 WHERE ad = 'Fibabanka' "
        'AND renk IN ($_eskiOtomatikRenkler)',
    "UPDATE kart SET renk = 0xFFCF4A00 WHERE ad = 'ING' "
        'AND renk IN ($_eskiOtomatikRenkler)',
    "UPDATE kart SET renk = 0xFF870052 WHERE ad = 'QNB' "
        'AND renk IN ($_eskiOtomatikRenkler)',
    "UPDATE kart SET renk = 0xFF007A3D WHERE ad = 'Şekerbank' "
        'AND renk IN ($_eskiOtomatikRenkler)',
    "UPDATE kart SET renk = 0xFF077D54 WHERE ad = 'TEB' "
        'AND renk IN ($_eskiOtomatikRenkler)',
    "UPDATE kart SET renk = 0xFFB85C00 WHERE ad = 'Albaraka Türk' "
        'AND renk IN ($_eskiOtomatikRenkler)',
    "UPDATE kart SET renk = 0xFF0B6B50 WHERE ad = 'Kuveyt Türk' "
        'AND renk IN ($_eskiOtomatikRenkler)',
    "UPDATE kart SET renk = 0xFF007F76 WHERE ad = 'Türkiye Finans' "
        'AND renk IN ($_eskiOtomatikRenkler)',
    "UPDATE kart SET renk = 0xFF25477B WHERE ad = 'Vakıf Katılım' "
        'AND renk IN ($_eskiOtomatikRenkler)',
    "UPDATE kart SET renk = 0xFFD32030 WHERE ad = 'Ziraat Katılım' "
        'AND renk IN ($_eskiOtomatikRenkler)',
  ],
  // Sürüm 5: sayımdan sonra nakit değiştiyse sayım yeniden onaylanır. Eski
  // sürüm bunu izlemediği için açık vardiyadaki sayım da bir kez sorulur.
  [
    '''
    ALTER TABLE vardiya ADD COLUMN sayim_bekliyor INTEGER NOT NULL DEFAULT 0
      CHECK (sayim_bekliyor IN (0,1))''',
    '''
    UPDATE vardiya SET sayim_bekliyor = 1
      WHERE durum = 'acik' AND sayim_yontemi IS NOT NULL''',
  ],
  // Sürüm 6: adetle ve toplamla sayımın onayı ayrı izlenir. Önceki sürümler
  // seçili olmayan sayımın eskiyip eskimediğini bilmediği için, ona dönülürse
  // bir kez sorulur.
  [
    '''
    ALTER TABLE vardiya ADD COLUMN diger_sayim_bekliyor INTEGER NOT NULL
      DEFAULT 0 CHECK (diger_sayim_bekliyor IN (0,1))''',
    '''
    UPDATE vardiya SET diger_sayim_bekliyor = 1
      WHERE sayim_yontemi IS NOT NULL''',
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
