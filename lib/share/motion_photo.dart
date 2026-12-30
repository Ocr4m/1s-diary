import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

const int _MARKER_PREFIX = 0xFF;
const int _SOI = 0xD8;
const int _EOI = 0xD9;
const int _SOS = 0xDA;
const int _APP1 = 0xE1;
const int _STUFFED_ZERO = 0x00;
const int _RESTART_FIRST = 0xD0;
const int _RESTART_LAST = 0xD7;
const int _STANDALONE_FIRST = 0x01;
const int _SEGMENT_HEADER_BYTES = 4;
const int _MIN_FTYP_BOX_BYTES = 8;
const int _MAX_FTYP_BOX_BYTES = 64;
const String _XMP_HEADER = 'http://ns.adobe.com/xap/1.0/\u0000';
const List<int> _FTYP = <int>[0x66, 0x74, 0x79, 0x70];

final RegExp _containerItem = RegExp(r'<Container:Item\b[^>]*>');
final RegExp _itemSemantic = RegExp(r'Item:Semantic\s*=\s*"MotionPhoto"');
final RegExp _itemLength = RegExp(r'Item:Length\s*=\s*"(\d+)"');
final RegExp _microVideoOffset = RegExp(r'GCamera:MicroVideoOffset\s*=\s*"(\d+)"');

/// The byte offset where the MP4 embedded in a motion photo starts, or null for a plain photo.
///
/// Pixel files declare the video's length in their XMP (`Container:Directory`, or the older
/// `GCamera:MicroVideoOffset`); both count from the end of the file. A file without such a
/// hint is searched for an `ftyp` box after the JPEG's own end.
int? embeddedVideoStart(Uint8List jpeg) {
  final scan = _scanJpeg(jpeg);
  if (scan == null) {
    return null;
  }
  final xmp = scan.xmp;
  if (xmp != null) {
    final declared = _declaredVideoLength(xmp);
    if (declared != null) {
      // A declared length that doesn't fit the file means the file is damaged, not that
      // some other video might be in it.
      if (declared <= 0 || declared >= jpeg.length) {
        return null;
      }
      final start = jpeg.length - declared;
      if (_isFtypAt(jpeg, start)) {
        return start;
      }
    }
  }
  return _findFtyp(jpeg, scan.end);
}

/// Cuts the video embedded in the motion photo at [jpegPath] out to [videoPath]. Returns false
/// for a plain photo. The JPEG stays untouched, because it still serves as the still.
Future<bool> extractMotionVideo(String jpegPath, String videoPath) async {
  final jpeg = await File(jpegPath).readAsBytes();
  final start = embeddedVideoStart(jpeg);
  if (start == null) {
    return false;
  }
  await File(videoPath).writeAsBytes(Uint8List.sublistView(jpeg, start), flush: true);
  return true;
}

class _JpegScan {
  const _JpegScan({required this.xmp, required this.end});

  /// The XMP packet as text, or null when the file has none.
  final String? xmp;

  /// The offset just after the JPEG's EOI marker.
  final int end;
}

/// Walks the JPEG's segments to its XMP packet and its EOI marker; null when it isn't a JPEG.
_JpegScan? _scanJpeg(Uint8List bytes) {
  if (bytes.length < 4 || bytes[0] != _MARKER_PREFIX || bytes[1] != _SOI) {
    return null;
  }
  String? xmp;
  var offset = 2;
  while (offset + 1 < bytes.length) {
    if (bytes[offset] != _MARKER_PREFIX) {
      return null;
    }
    final marker = bytes[offset + 1];
    if (marker == _MARKER_PREFIX) {
      // Fill byte before a marker.
      offset++;
      continue;
    }
    if (marker == _EOI) {
      return _JpegScan(xmp: xmp, end: offset + 2);
    }
    if (marker == _SOS) {
      final end = _endOfScan(bytes, offset + 2);
      return end == null ? null : _JpegScan(xmp: xmp, end: end);
    }
    if (marker == _STUFFED_ZERO || (marker >= _RESTART_FIRST && marker <= _RESTART_LAST)) {
      offset += 2;
      continue;
    }
    if (marker < _STANDALONE_FIRST) {
      return null;
    }
    if (offset + _SEGMENT_HEADER_BYTES > bytes.length) {
      return null;
    }
    final length = (bytes[offset + 2] << 8) | bytes[offset + 3];
    final segmentEnd = offset + 2 + length;
    if (length < 2 || segmentEnd > bytes.length) {
      return null;
    }
    if (marker == _APP1 && xmp == null) {
      xmp = _xmpText(bytes, offset + _SEGMENT_HEADER_BYTES, segmentEnd);
    }
    offset = segmentEnd;
  }
  return null;
}

/// The offset after the EOI that closes the entropy-coded data starting at [from]; null when
/// the data never ends.
int? _endOfScan(Uint8List bytes, int from) {
  // Inside entropy-coded data every 0xFF is stuffed with a zero byte, so the first 0xFF 0xD9 is
  // the real end.
  for (var index = from; index + 1 < bytes.length; index++) {
    if (bytes[index] == _MARKER_PREFIX && bytes[index + 1] == _EOI) {
      return index + 2;
    }
  }
  return null;
}

String? _xmpText(Uint8List bytes, int start, int end) {
  final header = _XMP_HEADER.length;
  if (end - start < header) {
    return null;
  }
  final prefix = latin1.decode(Uint8List.sublistView(bytes, start, start + header));
  if (prefix != _XMP_HEADER) {
    return null;
  }
  return latin1.decode(Uint8List.sublistView(bytes, start + header, end));
}

int? _declaredVideoLength(String xmp) {
  for (final item in _containerItem.allMatches(xmp)) {
    final text = item.group(0)!;
    if (_itemSemantic.hasMatch(text)) {
      final length = _itemLength.firstMatch(text)?.group(1);
      if (length != null) {
        return int.tryParse(length);
      }
    }
  }
  final micro = _microVideoOffset.firstMatch(xmp)?.group(1);
  return micro == null ? null : int.tryParse(micro);
}

bool _isFtypAt(Uint8List bytes, int start) {
  if (start < 0 || start + _MIN_FTYP_BOX_BYTES > bytes.length) {
    return false;
  }
  final size = ByteData.sublistView(bytes).getUint32(start);
  if (size < _MIN_FTYP_BOX_BYTES || size > _MAX_FTYP_BOX_BYTES) {
    return false;
  }
  for (var index = 0; index < _FTYP.length; index++) {
    if (bytes[start + 4 + index] != _FTYP[index]) {
      return false;
    }
  }
  return true;
}

int? _findFtyp(Uint8List bytes, int from) {
  for (var start = from; start + _MIN_FTYP_BOX_BYTES <= bytes.length; start++) {
    if (bytes[start + 4] == _FTYP[0] && _isFtypAt(bytes, start)) {
      return start;
    }
  }
  return null;
}
