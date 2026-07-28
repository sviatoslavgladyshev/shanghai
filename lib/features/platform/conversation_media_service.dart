import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../data/platform/platform_api.dart';
import 'conversation_message_helpers.dart';

class ConversationMediaService {
  ConversationMediaService({
    required this.api,
    ImagePicker? imagePicker,
    http.Client? httpClient,
  }) : _imagePicker = imagePicker ?? ImagePicker(),
       _httpClient = httpClient ?? http.Client();

  final PlatformApi api;
  final ImagePicker _imagePicker;
  final http.Client _httpClient;

  Future<PendingAttachment?> pickImage() async {
    final file = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 88,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    final mimeType = file.mimeType ?? 'image/jpeg';
    return PendingAttachment(
      bytes: bytes,
      fileName: file.name,
      mimeType: mimeType,
      messageType: 'IMAGE',
    );
  }

  Future<PendingAttachment?> pickVideo() async {
    final file = await _imagePicker.pickVideo(source: ImageSource.gallery);
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    final mimeType = file.mimeType ?? 'video/mp4';
    return PendingAttachment(
      bytes: bytes,
      fileName: file.name,
      mimeType: mimeType,
      messageType: 'VIDEO',
    );
  }

  Future<String?> startVoiceRecording(AudioRecorder recorder) async {
    if (!await recorder.hasPermission()) return null;
    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/voice-${DateTime.now().millisecondsSinceEpoch}.m4a';
    await recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: path,
    );
    return path;
  }

  Future<PendingAttachment?> stopVoiceRecording(
    AudioRecorder recorder,
    String? path,
  ) async {
    final stoppedPath = await recorder.stop() ?? path;
    if (stoppedPath == null) return null;
    final bytes = await XFile(stoppedPath).readAsBytes();
    return PendingAttachment(
      bytes: bytes,
      fileName: 'voice-${DateTime.now().millisecondsSinceEpoch}.m4a',
      mimeType: 'audio/mp4',
      messageType: 'VOICE',
    );
  }

  Future<String> uploadBytes({
    required String conversationId,
    required List<int> bytes,
    required String fileName,
    required String mimeType,
  }) async {
    final result = await api.post(
      '/conversations/$conversationId/attachments/presign',
      body: {
        'fileName': fileName,
        'mimeType': mimeType,
        'sizeBytes': bytes.length,
      },
    );
    final response = await _httpClient.put(
      Uri.parse(result['uploadUrl']),
      headers: {'content-type': mimeType},
      body: bytes,
    );
    if (response.statusCode >= 300) {
      throw StateError('Не удалось загрузить вложение.');
    }
    return result['attachmentId'].toString();
  }
}
