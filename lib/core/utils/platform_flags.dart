import 'package:flutter/foundation.dart';

const int atenoFreeUsageLimit = 10;

bool get isReviewSensitiveIos =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
