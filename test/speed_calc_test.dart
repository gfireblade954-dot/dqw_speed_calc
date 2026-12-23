// 計算ロジックのテスト。期待値は Dart とは別に Python の総当たりで求めた。
import 'package:dqw_speed_calc/speed_calc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const normal = SpeedCalc(115); // 通常
  const mega = SpeedCalc(120); // メガ/ギガ/魔王

  group('parseSpeed', () {
    test('1以上の整数だけを受け付ける', () {
      expect(parseSpeed('300'), 300);
      for (final text in ['', '0', '-5', 'abc', '1.5']) {
        expect(parseSpeed(text), isNull, reason: '入力: "$text"');
      }
    });
  });

  group('閾値', () {
    test('B=300 のときの A 下限・C 上限・D 上限', () {
      List<int> thresholds(SpeedCalc c) {
        final cMax = c.neededToLoseTie(300);
        return [c.minSpeedToGoFirst(300), cMax, c.neededToLoseTie(cMax)];
      }

      expect(thresholds(normal), [345, 261, 227]);
      expect(thresholds(mega), [360, 250, 209]);
    });

    test('閾値ちょうどで確定し、1つ外すと確定しない', () {
      for (final c in [normal, mega]) {
        for (int spd = 10; spd <= 600; spd += 7) {
          final min = c.minSpeedToGoFirst(spd);
          expect(c.calcWinRate(min, 0, spd, 1), 100, reason: '下限 $spd');
          expect(c.calcWinRate(min - 1, 0, spd, 1), lessThan(100));

          final max = c.neededToLoseTie(spd);
          expect(c.calcWinRate(max, 1, spd, 0), 0, reason: '上限 $spd');
          expect(c.calcWinRate(max + 1, 1, spd, 0), greaterThan(0));
        }
      }
    });

    test('未使用の2関数も、境界で確定・不確定が切り替わる', () {
      for (final c in [normal, mega]) {
        for (int spd = 10; spd <= 600; spd += 7) {
          final lose = c.neededToLose(spd); // 左側が確定後攻
          expect(c.calcWinRate(lose, 0, spd, 1), 0);
          expect(c.calcWinRate(lose + 1, 0, spd, 1), greaterThan(0));

          final beat = c.neededToBeat(spd); // 右側が確定先攻
          expect(c.calcWinRate(beat, 1, spd, 0), 100);
          expect(c.calcWinRate(beat - 1, 1, spd, 0), lessThan(100));
        }
      }
    });
  });

  group('先攻率', () {
    test('A=300、B=290', () {
      expect(normal.calcWinRate(300, 0, 290, 1), closeTo(71.484, 0.001));
      expect(mega.calcWinRate(300, 0, 290, 1), closeTo(67.574, 0.001));
    });

    test('素早さが同じなら、左側がわずかに有利', () {
      expect(normal.calcWinRate(100, 0, 100, 1), closeTo(53.125, 0.001));
      expect(mega.calcWinRate(100, 0, 100, 1), closeTo(52.381, 0.001));
    });
  });

  group('evaluate: 空欄のカード', () {
    // 期待する状態と文言をまとめて確かめる
    void check(
      SpeedCalc c,
      List<int?> speeds,
      int idx,
      OrderStatus status,
      String text,
    ) {
      final r = c.evaluate(speeds, idx);
      expect(r?.status, status, reason: '$speeds の $idx');
      expect(r?.text, text, reason: '$speeds の $idx');
    }

    test('片側だけ入力があれば、下限か上限だけを出す', () {
      const s = [null, 300, null, null];
      check(normal, s, 0, OrderStatus.hint, '345以上で確定先攻');
      check(normal, s, 2, OrderStatus.hint, '261以下で確定後攻');
      check(normal, s, 3, OrderStatus.hint, '227以下で確定後攻');
    });

    test('両側に入力があれば、範囲を出す', () {
      check(normal, [400, null, 290, null], 1, OrderStatus.hint, '333〜348で確定');
      const s = [400, null, null, 250]; // 空欄が2人続く場合
      check(normal, s, 1, OrderStatus.hint, '330〜348で確定');
      check(normal, s, 2, OrderStatus.hint, '287〜303で確定');
    });

    test('条件を満たす値がなければ、成立しないと出す', () {
      check(normal, [300, null, 290, null], 1, OrderStatus.impossible,
          '成立する値なし（333以上かつ261以下が必要）');
      check(mega, [400, null, 290, null], 1, OrderStatus.impossible,
          '成立する値なし（348以上かつ334以下が必要）');
    });

    test('範囲が1つの値だけなら、その値を出す', () {
      // B の上限 = 下限 になる A を探して確かめる
      final min = normal.minSpeedToGoFirst(290);
      final a = [for (int i = 1; i < 1000; i++) i]
          .firstWhere((v) => normal.neededToLoseTie(v) == min);
      check(normal, [a, null, 290, null], 1, OrderStatus.hint, '$minで確定');
    });

    test('全員空欄なら何も出さない', () {
      for (int i = 0; i < 4; i++) {
        expect(normal.evaluate([null, null, null, null], i), isNull);
      }
    });

    test('範囲内の値はすべて確定し、1つ外すと確定しない', () {
      for (final c in [normal, mega]) {
        for (int a = 200; a <= 600; a += 40) {
          for (int right = 100; right <= 400; right += 30) {
            final r = c.rangeFor([a, null, right, null], 1)!;
            // 両隣に対して順番どおりに確定するか
            bool fixed(int b) =>
                c.calcWinRate(a, 0, b, 1) == 100 &&
                c.calcWinRate(b, 1, right, 2) == 100;
            for (int b = r.min!; b <= r.max!; b++) {
              expect(fixed(b), isTrue, reason: 'A=$a B=$b C=$right');
            }
            expect(fixed(r.min! - 1), isFalse);
            expect(fixed(r.max! + 1), isFalse);
          }
        }
      }
    });
  });

  group('evaluate: 入力済みのカード', () {
    test('順番どおり・乱数しだい・逆順を区別する', () {
      ({OrderStatus? status, String? text}) at(List<int?> s, int i) {
        final r = normal.evaluate(s, i);
        return (status: r?.status, text: r?.text);
      }

      const ok = [400, 290, null, null];
      expect(at(ok, 0), (status: OrderStatus.ok, text: '確定先攻'));
      expect(at(ok, 1), (status: OrderStatus.ok, text: '確定後攻'));

      const uncertain = [300, 290, null, null];
      expect(at(uncertain, 0),
          (status: OrderStatus.uncertain, text: '71.48%で先攻'));
      expect(at(uncertain, 1),
          (status: OrderStatus.uncertain, text: '71.48%で後攻'));

      // 50%未満でも向きを変えない
      const low = [290, 300, null, null];
      expect(at(low, 0), (status: OrderStatus.uncertain, text: '30.47%で先攻'));
      expect(at(low, 1), (status: OrderStatus.uncertain, text: '30.47%で後攻'));

      const broken = [200, 300, null, null];
      expect(at(broken, 0),
          (status: OrderStatus.broken, text: '確定後攻（順番が逆）'));
      expect(at(broken, 1),
          (status: OrderStatus.broken, text: '確定先攻（順番が逆）'));
    });

    test('比較対象が空欄なら何も出さない', () {
      expect(normal.evaluate([300, null, null, null], 0), isNull);
      expect(normal.evaluate([null, null, 290, null], 2), isNull);
    });
  });
}
