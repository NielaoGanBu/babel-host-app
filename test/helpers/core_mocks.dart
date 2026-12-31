import 'package:fl_clash/core/core.dart';
import 'package:mocktail/mocktail.dart';

class MockCoreApi extends Mock implements CoreApi {}

final class DecodedProxiesReset extends ProxiesReset {
  @override
  final ProxyGroupsDto groups;
  const DecodedProxiesReset(this.groups);
}
