import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vardiya_defteri/data/depo.dart';
import 'package:vardiya_defteri/data/veritabani.dart';

Future<Depo> bellekDeposu() async {
  sqfliteFfiInit();
  return Depo(
    await veritabaniAc(
      fabrika: databaseFactoryFfiNoIsolate,
      yol: inMemoryDatabasePath,
    ),
  );
}
