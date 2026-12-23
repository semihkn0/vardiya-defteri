import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'veritabani.dart';

/// Veritabanı dosyasının uygulama içindeki sağlam kopyası.
///
/// Android, bozuk bulduğu veritabanı dosyasını kendiliğinden siler ve boş bir
/// dosya açar. Kopya olmasa bütün geçmiş sessizce kaybolurdu.
String kopyaYolu(String yol) => '$yol.kopya';

class AcilanVeritabani {
  const AcilanVeritabani(this.db, {this.kurtarilanKopya});

  final Database db;

  /// Dosya bozulduğu için kopyadan dönüldüyse kopyanın alındığı an.
  final DateTime? kurtarilanKopya;
}

/// Veritabanını açar; bozulmuş ya da Android tarafından silinmişse son sağlam
/// kopyaya döner. Bozulma dışındaki hatalarda (disk dolu, eski uygulama)
/// dosyaya dokunmaz, hatayı iletir.
Future<AcilanVeritabani> guvenliAc({
  DatabaseFactory? fabrika,
  String? yol,
}) async {
  final f = fabrika ?? databaseFactory;
  final dosya = yol ?? p.join(await f.getDatabasesPath(), veritabaniDosyasi);
  final kopya = File(kopyaYolu(dosya));

  var yeniKuruldu = false;
  Database? db;
  Object? sorun;
  StackTrace? iz;
  try {
    db = await veritabaniAc(
      fabrika: f,
      yol: dosya,
      kurulunca: () => yeniKuruldu = true,
    );
    if (!await _saglamMi(db)) sorun = StateError('Veritabanı dosyası bozuk.');
  } on DatabaseException catch (hata, s) {
    if (!_bozulmaMi(hata)) rethrow;
    sorun = hata;
    iz = s;
  }

  if (sorun == null && !(yeniKuruldu && kopya.existsSync())) {
    return AcilanVeritabani(db!);
  }
  await db?.close();
  if (!kopya.existsSync()) {
    Error.throwWithStackTrace(sorun!, iz ?? StackTrace.current);
  }

  final an = kopya.lastModifiedSync();
  // Bozuk dosya silinmez, kenara alınır.
  if (File(dosya).existsSync()) File(dosya).renameSync('$dosya.bozuk');
  for (final ek in ['-journal', '-wal', '-shm']) {
    final artik = File('$dosya$ek');
    if (artik.existsSync()) artik.deleteSync();
  }
  await _yaz(await kopya.readAsBytes(), dosya);
  final kurtarilan = await veritabaniAc(fabrika: f, yol: dosya);
  return AcilanVeritabani(kurtarilan, kurtarilanKopya: an);
}

/// Sağlam olduğu doğrulanan veritabanının kopyasını tazeler. Dosya bozuksa eski
/// kopyaya dokunmaz.
Future<void> kopyaAl(Database db) async {
  if (!await _saglamMi(db)) return;
  // İşlem sırasında başka yazma olmaz; dosya tutarlı bir anda okunur.
  final icerik = await db.transaction((_) => File(db.path).readAsBytes());
  await _yaz(icerik, kopyaYolu(db.path));
}

/// Yarım kalan yazma hedefi bozmasın diye önce yan dosyaya yazılır.
Future<void> _yaz(List<int> icerik, String hedef) async {
  final gecici = File('$hedef.yeni');
  await gecici.writeAsBytes(icerik, flush: true);
  await gecici.rename(hedef);
}

Future<bool> _saglamMi(Database db) async {
  try {
    final sonuc = await db.rawQuery('PRAGMA quick_check(1)');
    return sonuc.length == 1 && sonuc.first.values.first == 'ok';
  } on DatabaseException catch (hata) {
    if (_bozulmaMi(hata)) return false;
    rethrow;
  }
}

/// SQLITE_CORRUPT (11) ve SQLITE_NOTADB (26).
bool _bozulmaMi(DatabaseException hata) {
  final kod = hata.getResultCode();
  return kod != null && (kod & 0xff == 11 || kod & 0xff == 26);
}
