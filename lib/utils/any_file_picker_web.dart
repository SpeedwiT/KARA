// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

import 'any_file_picker.dart';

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

  input.onChange.listen((_) {
    final files = input.files;
    if (files == null || files.isEmpty) {
      done(null);
      return;
    }
    final file = files.first;
    final reader = html.FileReader();
    reader.onLoadEnd.listen((_) {
      final res = reader.result;
      if (res is ByteBuffer) {
        done(PickedAnyFile(name: file.name, bytes: Uint8List.view(res)));
      } else if (res is Uint8List) {
        done(PickedAnyFile(name: file.name, bytes: res));
      } else {
        done(null);
      }
    });
    reader.onError.listen((_) => done(null));
    reader.readAsArrayBuffer(file);
  });

  // Handle user cancelling the dialog on web browsers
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
