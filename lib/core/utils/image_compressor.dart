import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

class ImageCompressor {
  /// Compress/resize the image native-ly using instantiateImageCodec to save bandwidth.
  static Future<Uint8List> compressImage(File file, {int targetWidth = 800}) async {
    final Uint8List fileBytes = await file.readAsBytes();
    try {
      final ui.Codec codec = await ui.instantiateImageCodec(
        fileBytes,
        targetWidth: targetWidth,
      );
      final ui.FrameInfo frameInfo = await codec.getNextFrame();
      final ui.Image image = frameInfo.image;
      final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        return fileBytes;
      }
      return byteData.buffer.asUint8List();
    } catch (_) {
      // Return uncompressed if something goes wrong
      return fileBytes;
    }
  }
}
