import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vardiya_defteri/widgets/tus_takimi.dart';

void main() {
  testWidgets('tuşlar uzun basma titreşimi ister', (tester) async {
    final istekler = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (cagri) async {
        if (cagri.method == 'HapticFeedback.vibrate') {
          istekler.add(cagri.arguments);
        }
        return null;
      },
    );
    final basilan = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: TusTakimi(onTus: basilan.add)),
      ),
    );
    await tester.tap(find.text('5'));
    await tester.tap(find.text('0'));
    expect(basilan, ['5', '0']);
    // Tür verilmezse uzun basma titreşimi; türlüler Samsung M34'te titremiyor.
    expect(istekler, [null, null]);
  });
}
