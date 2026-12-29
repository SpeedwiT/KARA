// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

import 'any_file_picker.dart';

Future<Uint8List?> _readWebFile(html.File file) {
  final c = Completer<Uint8List?>();
  final reader = html.FileReader();
  reader.onLoadEnd.listen((_) {
    final res = reader.result;
    if (res is ByteBuffer) {
      c.complete(Uint8List.view(res));
    } else if (res is Uint8List) {
      c.complete(res);
    } else {
      c.complete(null);
    }
  });
  reader.onError.listen((_) => c.complete(null));
  reader.readAsArrayBuffer(file);
  return c.future;
}

Future<PickedAnyFile?> pickAnyFileImpl() {
  final completer = Completer<PickedAnyFile?>();
  final input = html.FileUploadInputElement()
    ..multiple = false
    ..style.display = 'none';
  // Intentionally NO `accept` attribute so EVERY extension (.exe, .apk, .zip, .pkg, .ovpn, .sh, ...) is selectable.
  html.document.body?.append(input);

  var completed = false;
  void done(PickedAnyFile? result) {
    if (completed) return;
    completed = true;
    input.remove();
    completer.complete(result);
  }

  input.onChange.listen((_) async {
    final files = input.files;
    if (files == null || files.isEmpty) {
      done(null);
      return;
    }
    final file = files.first;
    final bytes = await _readWebFile(file);
    done(bytes == null ? null : PickedAnyFile(name: file.name, bytes: bytes));
  });

  html.window.onFocus.first.then((_) {
    Future<void>.delayed(const Duration(milliseconds: 700), () {
      if (!completed && (input.files == null || input.files!.isEmpty)) {
        done(null);
      }
    });
  });

  input.click();
  return completer.future;
}

Future<List<PickedAnyFile>> pickMultipleVideoFilesImpl() {
  final completer = Completer<List<PickedAnyFile>>();
  final input = html.FileUploadInputElement()
    ..multiple = true
    ..accept = 'video/*,.mp4,.mov,.mkv,.webm,.m4v,.avi'
    ..style.display = 'none';
  html.document.body?.append(input);

  var completed = false;
  void done(List<PickedAnyFile> result) {
    if (completed) return;
    completed = true;
    input.remove();
    completer.complete(result);
  }

  input.onChange.listen((_) async {
    final files = input.files;
    if (files == null || files.isEmpty) {
      done(const []);
      return;
    }
    final out = <PickedAnyFile>[];
    for (final file in files) {
      final bytes = await _readWebFile(file);
      if (bytes != null) {
        out.add(PickedAnyFile(name: file.name, bytes: bytes));
      }
    }
    done(out);
  });

  html.window.onFocus.first.then((_) {
    Future<void>.delayed(const Duration(milliseconds: 700), () {
      if (!completed && (input.files == null || input.files!.isEmpty)) {
        done(const []);
      }
    });
  });

  input.click();
  return completer.future;
}
