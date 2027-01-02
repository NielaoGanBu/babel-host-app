import 'package:fl_clash/core/api/core_api.dart';
import 'package:fl_clash/core/api/dto.dart';
import 'package:fl_clash/core/interface.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Reset extends ProxiesReset {
  const _Reset(this.groups);

  @override
  final ProxyGroupsDto groups;
}

void main() {
  test('proxiesOf keeps Smart identity and Core fixed selection', () {
    final data = proxiesOf(
      const _Reset(
        ProxyGroupsDto(
          order: ['Smart', 'Node'],
          groups: [
            GroupInfo(
              name: 'Smart',
              type: 'smart',
              now: 'Node',
              fixed: 'Node',
              all: ['Node'],
              testUrl: 'https://example.org/probe',
              hidden: false,
              icon: '',
              emptyFallback: 'REJECT',
            ),
          ],
          nodes: [NodeInfo(name: 'Node', type: 'ss')],
        ),
      ),
    );

    final smart = data.proxies['Smart'] as Map<String, dynamic>;
    expect(smart['type'], GroupType.URLTest.name);
    expect(smart['isSmart'], isTrue);
    expect(smart['fixed'], 'Node');
  });
}
