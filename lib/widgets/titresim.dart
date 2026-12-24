import 'package:flutter/services.dart';

/// Tuşta, kayıtta ve uyarıda kısa titreşim.
///
/// Android'in uzun basma titreşimi kullanılır: Samsung M34 `selectionClick`,
/// `mediumImpact` ve `heavyImpact` türlerini "desteklenmiyor" diye yok sayıyor,
/// yalnız bunu titretiyor. Titreşim izni gerektirmez.
void titret() => HapticFeedback.vibrate();
