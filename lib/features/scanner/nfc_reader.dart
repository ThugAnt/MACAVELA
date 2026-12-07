import 'package:nfc_manager/nfc_manager.dart';

/// Cihazda NFC-nin vəziyyəti.
enum NfcStatus { enabled, disabled, unsupported }

/// NFC kartının bir dəfəlik oxunması.
class NfcReader {
  NfcReader._();

  static Future<NfcStatus> status() async {
    try {
      final availability = await NfcManager.instance.checkAvailability();
      return switch (availability) {
        NfcAvailability.enabled => NfcStatus.enabled,
        NfcAvailability.disabled => NfcStatus.disabled,
        NfcAvailability.unsupported => NfcStatus.unsupported,
      };
    } catch (_) {
      return NfcStatus.unsupported;
    }
  }

  /// Kartı oxuyur: terminala yaxınlaşdırılan kart tapılan kimi [onCard] çağırılır.
  static Future<void> readOnce({
    required void Function() onCard,
    required void Function(Object error) onError,
  }) async {
    try {
      await NfcManager.instance.startSession(
        pollingOptions: const <NfcPollingOption>{
          NfcPollingOption.iso14443,
          NfcPollingOption.iso15693,
        },
        onDiscovered: (_) => onCard(),
      );
    } catch (e) {
      onError(e);
    }
  }

  static Future<void> stop() async {
    try {
      await NfcManager.instance.stopSession();
    } catch (_) {
      // Sessiya artıq bağlanıb.
    }
  }
}
