import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/l10n/l10n.dart';

String coreSessionLostMessage(
  Object? cause,
  AppLocalizations l10n, {
  String? code,
}) {
  final reason = cause == null ? '' : userFacingErrorMessage(cause, l10n);
  final message = reason.isEmpty
      ? l10n.disconnected
      : '${l10n.disconnected} ($reason)';
  return code == null ? message : '$message [$code]';
}
