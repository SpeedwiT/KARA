import 'package:image_picker/image_picker.dart';

import 'any_file_picker.dart';

Future<PickedAnyFile?> pickAnyFileImpl() async {
  final x = await ImagePicker().pickMedia();
  if (x == null) return null;
  final bytes = await x.readAsBytes();
  return PickedAnyFile(name: x.name.isNotEmpty ? x.name : 'file.bin', bytes: bytes);
}
