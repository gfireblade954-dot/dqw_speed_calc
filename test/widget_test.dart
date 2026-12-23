// 画面のテスト。入力から表示までがつながっていることを確かめる。
import 'package:dqw_speed_calc/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('シンプルモード: Bの入力から A・C・D の閾値を表示する', (tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.text('Bさんの素早さを入力してください'), findsNWidgets(3));

    await tester.enterText(find.byType(TextField), '300');
    await tester.pump();
    expect(find.text('345以上で確定先攻'), findsOneWidget);
    expect(find.text('261以下で確定後攻'), findsOneWidget);
    expect(find.text('227以下で確定後攻'), findsOneWidget);
  });

  testWidgets('バトル種別を切り替えると計算し直す', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.enterText(find.byType(TextField), '300');
    await tester.tap(find.text('メガ/ギガ/魔王 (×1.20)'));
    await tester.pumpAndSettle();
    expect(find.text('360以上で確定先攻'), findsOneWidget);
    expect(find.text('250以下で確定後攻'), findsOneWidget);
    expect(find.text('209以下で確定後攻'), findsOneWidget);
  });

  testWidgets('クリアで入力と結果が消える', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.enterText(find.byType(TextField), '300');
    await tester.pump();
    await tester.tap(find.text('クリア'));
    await tester.pump();
    expect(find.text('300'), findsNothing);
    expect(find.text('Bさんの素早さを入力してください'), findsNWidgets(3));
  });

  testWidgets('詳細モード: 空欄の範囲を表示し、成立しないときは赤で知らせる', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('詳細モード'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField); // A・B・C・D の順
    expect(fields, findsNWidgets(4));
    await tester.enterText(fields.at(0), '400');
    await tester.enterText(fields.at(2), '290');
    await tester.pump();
    final hint = tester.widget<Text>(find.text('333〜348で確定'));
    expect(hint.style?.color, Colors.blue.shade700);

    await tester.enterText(fields.at(0), '300');
    await tester.pump();
    final ng = tester.widget<Text>(find.text('成立する値なし（333以上かつ261以下が必要）'));
    expect(ng.style?.color, Colors.red.shade700);
  });
}
