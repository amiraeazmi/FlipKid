// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:async';
import 'dart:typed_data';

void playAudioUrl(String url) {
  final audio = html.AudioElement();
  audio.src = url;
  audio.load();
  audio.play();
}

html.MediaRecorder? _mediaRecorder;
List<html.Blob> _recordedChunks = [];
Completer<Uint8List?>? _recordingCompleter;

// Detect best supported format
String _getSupportedMimeType() {
  final types = [
    'audio/mp4',
    'audio/aac',
    'audio/webm;codecs=opus',
    'audio/webm',
    'audio/ogg',
  ];
  for (final type in types) {
    if (html.MediaRecorder.isTypeSupported(type)) {
      return type;
    }
  }
  return ''; // let browser decide
}

String _mimeType = '';

Future<void> startWebRecording() async {
  _recordedChunks = [];
  _recordingCompleter = Completer<Uint8List?>();
  _mimeType = _getSupportedMimeType();

  final stream = await html.window.navigator.mediaDevices!
      .getUserMedia({'audio': true});

  final options = _mimeType.isNotEmpty ? {'mimeType': _mimeType} : {};
  _mediaRecorder = html.MediaRecorder(stream, options);

  _mediaRecorder!.addEventListener('dataavailable', (event) {
    final blobEvent = event as html.BlobEvent;
    if (blobEvent.data != null && blobEvent.data!.size > 0) {
      _recordedChunks.add(blobEvent.data!);
    }
  });

  _mediaRecorder!.addEventListener('stop', (_) async {
    if (_recordedChunks.isEmpty) {
      _recordingCompleter?.complete(null);
      return;
    }
    final blob = html.Blob(_recordedChunks, _mimeType.isNotEmpty ? _mimeType : 'audio/mp4');
    final url = html.Url.createObjectUrl(blob);
    final bytes = await fetchBlobBytes(url);
    html.Url.revokeObjectUrl(url);
    _recordingCompleter?.complete(bytes);
  });

  _mediaRecorder!.start();
}

Future<Uint8List?> stopWebRecording() async {
  if (_mediaRecorder == null) return null;
  _mediaRecorder!.stop();
  _mediaRecorder!.stream?.getTracks().forEach((t) => t.stop());
  final result = await _recordingCompleter?.future;
  _mediaRecorder = null;
  _recordedChunks = [];
  _recordingCompleter = null;
  return result;
}

String getRecordingExtension() {
  if (_mimeType.contains('mp4') || _mimeType.contains('aac')) return 'mp4';
  if (_mimeType.contains('ogg')) return 'ogg';
  return 'mp4'; // default fallback
}

Future<Uint8List?> fetchBlobBytes(String url) async {
  try {
    final request = await html.HttpRequest.request(url, responseType: 'arraybuffer');
    final buffer = request.response;
    if (buffer == null) return null;
    return Uint8List.view(buffer as ByteBuffer);
  } catch (e) {
    return null;
  }
}