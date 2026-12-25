import 'dart:convert';
import 'package:hive/hive.dart';

class SyncMutation {
  final String queueId;
  final String action; // CREATE | UPDATE | DELETE
  final String collection;
  final String documentId;
  final int timestamp;
  final String payloadJson;

  SyncMutation({
    required this.queueId,
    required this.action,
    required this.collection,
    required this.documentId,
    required this.timestamp,
    required this.payloadJson,
  });

  Map<String, dynamic> get payload {
    try {
      return jsonDecode(payloadJson) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  static SyncMutation fromMap(
    String queueId,
    String action,
    String collection,
    String documentId,
    int timestamp,
    Map<String, dynamic> payload,
  ) {
    return SyncMutation(
      queueId: queueId,
      action: action,
      collection: collection,
      documentId: documentId,
      timestamp: timestamp,
      payloadJson: jsonEncode(payload),
    );
  }
}

class SyncMutationAdapter extends TypeAdapter<SyncMutation> {
  @override
  final int typeId = 1;

  @override
  SyncMutation read(BinaryReader reader) {
    return SyncMutation(
      queueId: reader.readString(),
      action: reader.readString(),
      collection: reader.readString(),
      documentId: reader.readString(),
      timestamp: reader.readInt(),
      payloadJson: reader.readString(),
    );
  }

  @override
  void write(BinaryWriter writer, SyncMutation obj) {
    writer.writeString(obj.queueId);
    writer.writeString(obj.action);
    writer.writeString(obj.collection);
    writer.writeString(obj.documentId);
    writer.writeInt(obj.timestamp);
    writer.writeString(obj.payloadJson);
  }
}
