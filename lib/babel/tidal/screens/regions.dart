import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';

final _groupTypes = {
  ...GroupTypeExtension.valueList,
  for (final type in GroupType.values) type.value,
};
bool isNodeGroup(Proxy proxy) => _groupTypes.contains(proxy.type);

bool isBuiltin(String name) =>
    const {'DIRECT', 'REJECT', 'REJECT-DROP', 'PASS'}.contains(name);

final _flag = RegExp(r'[\u{1F1E6}-\u{1F1FF}]{2}', unicode: true);
final _codes = RegExp(r'(?:^|[^A-Za-z])([A-Z]{2})(?![A-Za-z])');
const _isoCodes =
    ' AD AE AF AG AI AL AM AO AQ AR AS AT AU AW AX AZ BA BB BD BE BF BG BH BI BJ BL BM BN BO BQ BR BS BT BV BW BY BZ CA CC CD CF CG CH CI CK CL CM CN CO CR CU CV CW CX CY CZ DE DJ DK DM DO DZ EC EE EG EH ER ES ET FI FJ FK FM FO FR GA GB GD GE GF GG GH GI GL GM GN GP GQ GR GS GT GU GW GY HK HM HN HR HT HU ID IE IL IM IN IO IQ IR IS IT JE JM JO JP KE KG KH KI KM KN KP KR KW KY KZ LA LB LC LI LK LR LS LT LU LV LY MA MC MD ME MF MG MH MK ML MM MN MO MP MQ MR MS MT MU MV MW MX MY MZ NA NC NE NF NG NI NL NO NP NR NU NZ OM PA PE PF PG PH PK PL PM PN PR PS PT PW PY QA RE RO RS RU RW SA SB SC SD SE SG SH SI SJ SK SL SM SN SO SR SS ST SV SX SY SZ TC TD TF TG TH TJ TK TL TM TN TO TR TT TV TW TZ UA UG UM US UY UZ VA VC VE VG VI VN VU WF WS YE YT ZA ZM ZW ';
final _names = {
  'HK': '香港|Hong Kong',
  'MO': '澳门|澳門|Macau',
  'TW': '台湾|台灣|臺灣|台北|Taiwan|Taipei',
  'JP': '日本|东京|東京|大阪|Japan|Tokyo|Osaka',
  'US': '美国|美國|洛杉矶|硅谷|西雅图|United States|Los Angeles|Seattle|USA',
  'SG': '新加坡|狮城|Singapore',
  'KR': '韩国|韓國|首尔|首爾|Korea|Seoul',
  'GB': '英国|英國|伦敦|London|United Kingdom',
  'DE': '德国|德國|法兰克福|Germany|Frankfurt',
  'CA': '加拿大|Canada',
  'AU': '澳大利亚|澳洲|悉尼|Australia|Sydney',
  'FR': '法国|法國|巴黎|France|Paris',
  'NL': '荷兰|荷蘭|Netherlands|Amsterdam',
  'IN': '印度|India',
  'TH': '泰国|泰國|Thailand',
  'RU': '俄罗斯|俄羅斯|Russia',
  'CN': '中国|中國|上海|北京|深圳|China',
  'MY': '马来西亚|Malaysia',
  'BR': '巴西|Brazil',
  'VN': '越南|Vietnam',
  'PH': '菲律宾|Philippines',
  'TR': '土耳其|Turkey',
  'ID': '印度尼西亚|印尼|Indonesia',
};
final _aliases = {
  for (final entry in _names.entries)
    for (final term in entry.value.split('|')) term.toLowerCase(): entry.key,
};
final _places = RegExp(
  (_aliases.keys.toList()..sort((a, b) => b.length.compareTo(a.length))).join(
    '|',
  ),
  caseSensitive: false,
);
final _regionCache = Expando<String>();

String? nodeRegion(Proxy proxy) {
  final value = _regionCache[proxy] ??= _region(proxy);
  return value.isEmpty ? null : value;
}

String _region(Proxy proxy) {
  if (isBuiltin(proxy.name) || isNodeGroup(proxy)) return '';
  return regionOf(proxy.name) ?? '';
}

/// The region a node called [name] says it is in. What the exit really is
/// comes from the exit probe alone.
String? regionOf(String name) {
  final flag = _flag.stringMatch(name);
  if (flag != null) {
    final code = String.fromCharCodes(flag.runes.map((n) => n - 0x1F1E6 + 65));
    if (_isoCodes.contains(' $code ')) return code;
  }
  final place = _places.stringMatch(name);
  if (place != null) return _aliases[place.toLowerCase()]!;
  for (final match in _codes.allMatches(name)) {
    final code = match[1]!;
    if (code == 'UK') return 'GB';
    if (_isoCodes.contains(' $code ')) return code;
  }
  return null;
}

final _regionLists = Expando<List<String>>();
List<String> regionsFor(Group group) => _regionLists[group] ??= _regions(group);
List<String> _regions(Group group) {
  final codes = <String>{};
  var count = 0;
  var leaves = 0;
  for (final proxy in group.all) {
    if (isBuiltin(proxy.name) || isNodeGroup(proxy)) continue;
    leaves++;
    final code = nodeRegion(proxy);
    if (code != null) {
      count++;
      codes.add(code);
    }
  }
  return leaves >= 8 && count * 2 >= leaves ? codes.toList() : const [];
}
