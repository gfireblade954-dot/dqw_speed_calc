/// 素早さの計算と判定。Flutter に依存しないので、画面なしでテストできる。
library;

/// 入力欄の文字列を素早さとして読む。1以上の整数でなければ null を返す。
/// 全角数字と前後の空白も受け付ける。
int? parseSpeed(String text) {
  // 全角の０〜９（U+FF10〜FF19）を半角に直す
  final half = text.trim().replaceAllMapped(
        RegExp('[０-９]'),
        (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0xFEE0),
      );
  // 符号や16進数の表記（+5、0x10）を除くため、数字だけかを先に確かめる
  final v = RegExp(r'^[0-9]+$').hasMatch(half) ? int.tryParse(half) : null;
  return (v != null && v > 0) ? v : null;
}

/// 行動順 A→B→C→D から見た、カード1枚の状態。色は画面側で決める。
enum OrderStatus {
  ok, // 必ず順番どおりになる
  hint, // 空欄のキャラに必要な値
  uncertain, // 乱数しだいで順番が変わる
  broken, // 必ず逆の順番になる
  impossible, // 条件を満たす値がない
}

/// カード1枚に表示する判定結果
class CardResult {
  const CardResult(this.status, this.text);
  final OrderStatus status;
  final String text;
}

/// 空欄のキャラが取れる素早さの範囲。条件がない側は null
class SpeedRange {
  const SpeedRange({this.min, this.max});
  final int? min;
  final int? max;
}

/// 行動順 A→B→C→D（index 0→3）についての計算。
/// 同値のときは index の小さい方が先攻になる。
class SpeedCalc {
  const SpeedCalc(this.nMax);

  /// 乱数 N の最大値（通常 115 / メガ・ギガ・魔王 120）。最小値は常に 100
  final int nMax;

  /// 乱数 N の通り数（通常 16 / メガ・ギガ・魔王 21）
  int get nCount => nMax - 99;

  /// 最大行動値 = 素早さ × nMax ÷ 100（切り捨て）
  int actMax(int spd) => spd * nMax ~/ 100;

  /// 左側（同値で勝つ側）が、右隣より確定先攻になる最低素早さ
  int minSpeedToGoFirst(int rightSpd) => actMax(rightSpd);

  /// 右側（同値で負ける側）が、左隣より確定後攻になる最大素早さ
  /// actMax(self) ≤ spd（左隣の最小行動値）が条件
  int neededToLoseTie(int spd) => ((spd + 1) * 100 - 1) ~/ nMax;

  /// 比較対象の index。A は B と、B・C・D は左隣と比べる
  int compareTarget(int idx) => idx == 0 ? 1 : idx - 1;

  /// selfIdx が cmpIdx より先攻になる確率（%）。乱数の全組み合わせを数える
  double calcWinRate(int selfSpd, int selfIdx, int cmpSpd, int cmpIdx) {
    int wins = 0;
    final total = nCount * nCount;
    for (int ns = 100; ns <= nMax; ns++) {
      for (int nc = 100; nc <= nMax; nc++) {
        final avS = selfSpd * ns ~/ 100;
        final avC = cmpSpd * nc ~/ 100;
        if (avS > avC || (avS == avC && selfIdx < cmpIdx)) wins++;
      }
    }
    return wins / total * 100;
  }

  /// 空欄の idx が、順番どおりに確定するために取れる素早さの範囲。
  /// 左右とも入力がなければ null を返す。
  SpeedRange? rangeFor(List<int?> speeds, int idx) {
    // 上限: 左で最も近い入力値から idx まで、1人ずつ後攻の上限を求める
    int? max;
    for (int i = idx - 1; i >= 0; i--) {
      final anchor = speeds[i];
      if (anchor == null) continue;
      int spd = anchor;
      for (int j = i; j < idx; j++) {
        spd = neededToLoseTie(spd);
      }
      max = spd;
      break;
    }

    // 下限: 右で最も近い入力値から idx まで、1人ずつ先攻の下限を求める
    int? min;
    for (int i = idx + 1; i < speeds.length; i++) {
      final anchor = speeds[i];
      if (anchor == null) continue;
      int spd = anchor;
      for (int j = i; j > idx; j--) {
        spd = minSpeedToGoFirst(spd);
      }
      min = spd;
      break;
    }

    if (min == null && max == null) return null;
    return SpeedRange(min: min, max: max);
  }

  /// カード idx に表示する内容を決める。表示するものがなければ null を返す。
  CardResult? evaluate(List<int?> speeds, int idx) {
    final self = speeds[idx];
    if (self == null) return _evaluateBlank(speeds, idx);

    // 比較対象が空欄のときは、空欄側のカードに条件が出るので何も表示しない
    final cmpIdx = compareTarget(idx);
    final cmp = speeds[cmpIdx];
    if (cmp == null) return null;

    // 順番どおりになる率: A は先攻率、B・C・D は後攻率
    final isLeft = idx < cmpIdx;
    final winRate = calcWinRate(self, idx, cmp, cmpIdx);
    final goalRate = isLeft ? winRate : 100 - winRate;
    final goal = isLeft ? '先攻' : '後攻';
    final reverse = isLeft ? '後攻' : '先攻';

    if (goalRate >= 100) return CardResult(OrderStatus.ok, '確定$goal');
    if (goalRate <= 0) {
      return CardResult(OrderStatus.broken, '確定$reverse（順番が逆）');
    }
    return CardResult(
      OrderStatus.uncertain,
      '${goalRate.toStringAsFixed(2)}%で$goal',
    );
  }

  /// 空欄のカード: 必要な素早さの範囲を文にする
  CardResult? _evaluateBlank(List<int?> speeds, int idx) {
    final range = rangeFor(speeds, idx);
    if (range == null) return null;
    final min = range.min;
    final max = range.max;

    if (max == null) return CardResult(OrderStatus.hint, '$min以上で確定先攻');
    if (min == null) return CardResult(OrderStatus.hint, '$max以下で確定後攻');
    if (min > max) {
      return CardResult(
        OrderStatus.impossible,
        '成立する値なし（$min以上かつ$max以下が必要）',
      );
    }
    return CardResult(
      OrderStatus.hint,
      min == max ? '$minで確定' : '$min〜$maxで確定',
    );
  }
}
