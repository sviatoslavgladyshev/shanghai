import 'package:share_plus/share_plus.dart';

import 'design_service.dart';

enum DesignShareStatus { shared, notSynced, unavailable }

class DesignShareResult {
  final DesignShareStatus status;

  const DesignShareResult._(this.status);

  static const shared = DesignShareResult._(DesignShareStatus.shared);
  static const notSynced = DesignShareResult._(DesignShareStatus.notSynced);
  static const unavailable = DesignShareResult._(DesignShareStatus.unavailable);
}

class DesignShareService {
  DesignShareService._();

  static Future<DesignShareResult> shareDesign({
    required String? designId,
    required String subject,
  }) async {
    final trimmedDesignId = designId?.trim() ?? '';
    if (trimmedDesignId.isEmpty) {
      return DesignShareResult.notSynced;
    }

    final sharePayload = await DesignService.createShareLink(trimmedDesignId);
    final shareUrl = sharePayload?['shareUrl']?.trim();
    if (shareUrl == null || shareUrl.isEmpty) {
      return DesignShareResult.unavailable;
    }

    final appUrl = sharePayload?['appUrl']?.trim();
    final message = appUrl == null || appUrl.isEmpty
        ? 'Take a look at my Ateno room design: $shareUrl'
        : 'Take a look at my Ateno room design: $shareUrl\n\nOpen in Ateno app: $appUrl';

    await SharePlus.instance.share(
      ShareParams(text: message, subject: subject),
    );
    return DesignShareResult.shared;
  }
}
