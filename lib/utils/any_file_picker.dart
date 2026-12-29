import 'dart:typed_data';

import 'any_file_picker_stub.dart'
    if (dart.library.html) 'any_file_picker_web.dart' as impl;

class PickedAnyFile {
  final String name;
  final Uint8List bytes;
  const PickedAnyFile({required this.name, required this.bytes});
}

/// Opens a native file dialog accepting EVERY file extension (`.exe`, `.apk`, `.zip`, `.rar`, `.pdf`, `.ovpn`, etc.).
Future<PickedAnyFile?> pickAnyFile() => impl.pickAnyFileImpl();

/// Opens a native multi-file dialog for selecting multiple video files at once (for series/season batch upload).
Future<List<PickedAnyFile>> pickMultipleVideoFiles() => impl.pickMultipleVideoFilesImpl();
