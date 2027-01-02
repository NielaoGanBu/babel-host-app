import 'package:fl_clash/core/api/dto.dart';
import 'package:fl_clash/core/api/mapping.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('trackerOf preserves the Core route and failed dial details', () {
    final tracker = trackerOf(
      const ConnectionInfo(
        id: 7,
        start: 1234,
        network: 'tcp',
        sourceIp: '192.0.2.2',
        sourcePort: 4242,
        destinationIp: '198.51.100.4',
        destinationPort: 443,
        inboundType: 'tun',
        chains: ['Exit B', 'Exit A'],
        providerChains: ['backup', 'primary'],
        rule: 'MATCH',
        rulePayload: 'Exit',
        upload: 3,
        download: 5,
        failure: ConnectionFailureDto(
          kind: 'dial',
          message: 'connection refused',
        ),
      ),
    );

    expect(tracker.chains, ['Exit B', 'Exit A']);
    expect(tracker.providerChains, ['backup', 'primary']);
    expect(
      tracker.failure,
      const ConnectionFailure(kind: 'dial', message: 'connection refused'),
    );
    expect(tracker.isFailed, isTrue);
  });
}
