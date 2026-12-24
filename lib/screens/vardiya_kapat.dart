import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/defter_provider.dart';
import '../widgets/diyaloglar.dart';
import 'vardiya_detay_ekrani.dart';

/// Açık vardiyayı kapatıp özetini açar. Özetten geri dönüş ana sayfayadır.
///
/// Onay başka yerde alındıysa [sor] false verilir.
Future<void> vardiyayiKapat(BuildContext context, {bool sor = true}) async {
  final defter = context.read<DefterProvider>();
  // Vardiya kapanınca çağıran ekran boşalır, context'i geçersiz kalır.
  final gezgin = Navigator.of(context);
  final id = defter.acik!.vardiya.id;
  if (sor) {
    final onay = await onayla(
      context,
      baslik: 'Vardiya kapatılsın mı?',
      mesaj: 'Kapattıktan sonra Geçmiş\'ten yeniden açabilirsin.',
      evet: 'Vardiyayı Kapat',
    );
    if (!onay || !context.mounted) return;
  }
  final oldu = await dene(context, defter.vardiyaKapat);
  if (!oldu || !gezgin.mounted) return;
  gezgin.pushAndRemoveUntil<void>(
    MaterialPageRoute(builder: (_) => VardiyaDetayEkrani(vardiyaId: id)),
    (yol) => yol.isFirst,
  );
}
