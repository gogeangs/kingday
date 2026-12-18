// 시험 정답 값(test/fixtures/*.json)의 한 칸을 바꾸는 도구.
//
// 2026-12 웹을 닫으면서 정답 값은 그때 값으로 고정했다(웹 코드를 돌려 다시 뽑을 수 없음).
// 공식이나 데이터를 「일부러」 바꿔서 시험이 실패하면, 실패 메시지의 앱 값이 바란 값인지 먼저 확인하고
// 그 칸만 이 도구로 고친다. 자세한 순서는 app/README.md 「정답 값」.
//
//   cd app
//   dart run tool/fixture_set.dart test/fixtures/pui_parity.json cases.mid.power 1234.5
//   dart run tool/fixture_set.dart test/fixtures/ny_parity.json cases.firstday.steps.0.r '{"gold":100}'
//
// 길(path)은 점으로 잇고, 목록은 번호(0부터)로 씀. 값은 JSON으로 읽고, JSON이 아니면 글자로 넣음.
// 파일 모양(한 줄 / 한 칸 들여쓰기)은 그대로 둠.
import 'dart:convert';
import 'dart:io';

void main(List<String> args) {
  if (args.length != 3) {
    stderr.writeln('쓰는 법: dart run tool/fixture_set.dart <파일> <길 a.b.0.c> <값(JSON)>');
    exit(2);
  }
  final f = File(args[0]);
  final txt = f.readAsStringSync();
  final root = jsonDecode(txt);
  final keys = args[1].split('.');
  Object? v;
  try {
    v = jsonDecode(args[2]);
  } on FormatException {
    v = args[2];
  }
  dynamic cur = root;
  for (var i = 0; i < keys.length - 1; i++) {
    cur = cur is List ? cur[int.parse(keys[i])] : (cur as Map)[keys[i]];
    if (cur == null) {
      stderr.writeln('없는 길: ${keys.take(i + 1).join('.')}');
      exit(1);
    }
  }
  final last = keys.last;
  final old = cur is List ? cur[int.parse(last)] : (cur as Map)[last];
  if (cur is List) {
    cur[int.parse(last)] = v;
  } else {
    (cur as Map)[last] = v;
  }
  final pretty = txt.startsWith('{\n');
  final out = pretty ? const JsonEncoder.withIndent(' ').convert(root) : jsonEncode(root);
  f.writeAsStringSync('$out\n');
  stdout.writeln('${args[1]}: ${jsonEncode(old)} → ${jsonEncode(v)}');
}
