import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';

import 'data/depo.dart';
import 'data/kurtarma.dart';
import 'models/zaman.dart';
import 'providers/defter_provider.dart';
import 'providers/tema_provider.dart';
import 'screens/ana_ekran.dart';
import 'widgets/tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await _basla();
}

Future<void> _basla() async {
  try {
    final acilan = await guvenliAc();
    final depo = Depo(acilan.db);
    final defter = DefterProvider(depo);
    final tema = TemaProvider(depo);
    await Future.wait([defter.yenile(), tema.yukle()]);
    _kopyaTazeleyici?.dispose();
    // Uygulama arka plana her geçtiğinde sağlam kopya tazelenir.
    _kopyaTazeleyici = AppLifecycleListener(onHide: () => _kopyala(depo.db));
    runApp(
      VardiyaDefteriUygulamasi(
        defter: defter,
        tema: tema,
        kurtarilanKopya: acilan.kurtarilanKopya,
      ),
    );
    await _kopyala(depo.db);
  } catch (hata, iz) {
    debugPrint('Açılış hatası: $hata\n$iz');
    runApp(const _AcilisHatasi());
  }
}

AppLifecycleListener? _kopyaTazeleyici;

/// Kopya alınamaması (disk dolu gibi) uygulamayı durdurmaz; eski kopya kalır.
Future<void> _kopyala(Database db) async {
  try {
    await kopyaAl(db);
  } catch (hata) {
    debugPrint('Kopya alınamadı: $hata');
  }
}

class VardiyaDefteriUygulamasi extends StatelessWidget {
  const VardiyaDefteriUygulamasi({
    super.key,
    required this.defter,
    required this.tema,
    this.kurtarilanKopya,
  });

  final DefterProvider defter;
  final TemaProvider tema;

  /// Kayıt dosyası bozulup kopyadan dönüldüyse kopyanın tarihi.
  final DateTime? kurtarilanKopya;

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: defter),
      ChangeNotifierProvider.value(value: tema),
    ],
    child: Consumer<TemaProvider>(
      builder: (context, tema, _) => MaterialApp(
        title: 'Vardiya Defteri',
        debugShowCheckedModeBanner: false,
        theme: acikTema(),
        darkTheme: koyuTema(),
        themeMode: tema.mod,
        locale: const Locale('tr'),
        supportedLocales: const [Locale('tr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        // Yazılar zaten büyük; daha fazlası tuş takımına yer bırakmaz.
        builder: (context, ekran) => MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: ekran!,
        ),
        home: kurtarilanKopya == null
            ? const AnaEkran()
            : _KurtarmaUyarisi(kurtarilanKopya!),
      ),
    ),
  );
}

class _KurtarmaUyarisi extends StatefulWidget {
  const _KurtarmaUyarisi(this.kopyaTarihi);

  final DateTime kopyaTarihi;

  @override
  State<_KurtarmaUyarisi> createState() => _KurtarmaUyarisiState();
}

class _KurtarmaUyarisiState extends State<_KurtarmaUyarisi> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('Kayıtlar kurtarıldı'),
          content: Text(
            'Kayıt dosyası bozulmuştu. '
            '${tarihSaatBicimle(widget.kopyaTarihi)} tarihli kopyaya dönüldü. '
            'Bundan sonra girdiğin fişler eksik olabilir, kontrol et.',
            style: const TextStyle(fontSize: 18),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tamam'),
            ),
          ],
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => const AnaEkran();
}

class _AcilisHatasi extends StatelessWidget {
  const _AcilisHatasi();

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: acikTema(),
    darkTheme: koyuTema(),
    home: const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Kayıtlar açılamadı.\n\nUygulamayı SİLME, kayıtların silinir. '
                'Telefonda yer açıp tekrar dene; olmazsa telefonu yeniden '
                'başlat ya da uygulamanın en yeni sürümünü üzerine kur.',
                style: TextStyle(fontSize: 20),
              ),
              SizedBox(height: 24),
              FilledButton(onPressed: _basla, child: Text('Tekrar Dene')),
            ],
          ),
        ),
      ),
    ),
  );
}
