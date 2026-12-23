# DQW 素早さ計算

ドラクエウォークで、A→B→C→D の順に行動するための素早さを確認するツールです。

公開ページ: https://gfireblade954-dot.github.io/dqw_speed_calc/

## 機能

- 詳細モード: 4人の素早さを入力し、順番どおりになる確率を表示します。空欄のキャラには、必要な素早さの範囲を表示します。
- シンプルモード: Bさんの素早さから、A・C・D に必要な素早さをまとめて表示します。

通常バトルと、メガ/ギガ/魔王の地図を切り替えられます。

## 開発

Flutter を Puro 経由で使います。

```bash
~/.puro/bin/puro flutter analyze        # 静的解析
~/.puro/bin/puro flutter test           # テスト
~/.puro/bin/puro flutter run -d chrome  # ローカルで起動
./deploy.sh                             # ビルドして GitHub Pages に公開（push まで実行）
```

仕様は [SPEC.md](SPEC.md) にあります。
