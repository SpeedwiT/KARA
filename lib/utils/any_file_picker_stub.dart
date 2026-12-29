import 'package:image_picker/image_picker.dart';

import 'any_file_picker.dart';

Future<PickedAnyFile?> pickAnyFileImpl() async {
  final x = await ImagePicker().pickMedia();
  if (x == null) return null;
  final bytes = await x.readAsBytes();
  return PickedAnyFile(name: x.name.isNotEmpty ? x.name : 'file.bin', bytes: bytes);
}

Future<List<PickedAnyFile>> pickMultipleVideoFilesImpl() async {
  final list = await ImagePicker().pickMultipleMedia();
  if (list.isEmpty) return const [];
  final out = <PickedAnyFile>[];
  for (final x in list) {
    final bytes = await x.readAsBytes();
    out.add(PickedAnyFile(name: x.name.isNotEmpty ? x.name : 'episode.mp4', bytes: bytes));
  }
  return out;
}
