import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import 'speed_calc.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // iPhone・iPad で、入力欄を1回タップしただけでキーボードが出るようにする。
  // semantics を有効にすると、入力欄の位置に本物の <input> が最初から置かれ、
  // 1回目のタップが直接そこに当たる（無効だと、タップの後で作られる）。
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    SemanticsBinding.instance.ensureSemantics();
  }
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DQW 素早さ計算',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF185FA5)),
        useMaterial3: true,
      ),
      home: const SpeedCalcPage(),
    );
  }
}

class SpeedCalcPage extends StatefulWidget {
  const SpeedCalcPage({super.key});
  @override
  State<SpeedCalcPage> createState() => _SpeedCalcPageState();
}

// 状態に応じた文字色。順番どおりなら青、乱数しだいならオレンジ、
// 逆の順番か成立しないときは赤（両タブ共通）
Color _statusColor(OrderStatus status) => switch (status) {
      OrderStatus.ok || OrderStatus.hint => Colors.blue.shade700,
      OrderStatus.uncertain => Colors.orange.shade700,
      OrderStatus.broken || OrderStatus.impossible => Colors.red.shade700,
    };

class _SpeedCalcPageState extends State<SpeedCalcPage>
    with SingleTickerProviderStateMixin {
  bool isMega = false;
  late final TabController _tabController;

  // ── シンプルモード ──
  final TextEditingController _bBaseController = TextEditingController();

  // ── 詳細モード ──
  final List<String> names = ['A', 'B', 'C', 'D'];
  final List<TextEditingController> controllers =
      List.generate(4, (_) => TextEditingController());

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _bBaseController.dispose();
    for (var c in controllers) {
      c.dispose();
    }
    super.dispose();
  }

  // バトル種別に応じた計算（通常: N=100〜115 / メガ・ギガ・魔王: N=100〜120）
  SpeedCalc get calc => SpeedCalc(isMega ? 120 : 115);

  // 詳細モード: カードidxの判定結果を返す
  CardResult? getCardResult(int idx) =>
      calc.evaluate([for (final c in controllers) parseSpeed(c.text)], idx);

  void onChanged() => setState(() {});

  void clearAll() {
    setState(() {
      _bBaseController.clear();
      for (var c in controllers) {
        c.clear();
      }
    });
  }

  // ── バトル種別セグメントボタン ──
  Widget _buildBattleTypeSelector() {
    // スマホ幅でも2行に折り返さないよう、入りきらないときは文字を縮める
    Widget label(String text) =>
        FittedBox(fit: BoxFit.scaleDown, child: Text(text, softWrap: false));

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        // 見出しをボタンの上に置き、ボタンをカードの幅いっぱいに広げる
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('バトル種別',
                style: TextStyle(fontSize: 13, color: Colors.grey)),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              showSelectedIcon: false, // 選択中は背景色で分かるので、文字の幅を優先
              segments: [
                ButtonSegment(value: false, label: label('通常 (×1.15)')),
                ButtonSegment(
                    value: true, label: label('メガ/ギガ/魔王 (×1.20)')),
              ],
              selected: {isMega},
              onSelectionChanged: (v) => setState(() {
                isMega = v.first;
              }),
            ),
          ],
        ),
      ),
    );
  }

  // ── 両タブ共通の部品 ──

  // 素早さの入力欄。数字として読めないときは、欄の下で知らせる
  Widget _buildSpeedField(TextEditingController controller) {
    final invalid =
        controller.text.trim().isNotEmpty && parseSpeed(controller.text) == null;
    return TextField(
      controller: controller,
      // phone は数字キーのキーボード。number だと、semantics が有効なとき
      // （main() を参照）に、数字用の指定が <input> に付かない
      keyboardType: TextInputType.phone,
      decoration: InputDecoration(
        hintText: '素早さを入力',
        errorText: invalid ? '1以上の整数で入力してください' : null,
        isDense: true,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      ),
      onChanged: (_) => onChanged(),
    );
  }

  // 見出しと中身を縦に並べたカード
  Widget _buildLabeledCard(String label, List<Widget> children) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label,
                style:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }

  // カードを並べる（幅600以上: 横1列 / 未満: 縦1列で幅いっぱい）
  Widget _buildCardLayout(List<Widget> cards) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 600) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [for (final card in cards) Expanded(child: card)],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: cards,
        );
      },
    );
  }

  // タブ1つ分の画面。バトル種別と画面下の注記は両タブで共通の形にする
  Widget _buildTabBody({
    required List<Widget> children,
    required String footer,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildBattleTypeSelector(),
          const SizedBox(height: 12),
          ...children,
          const SizedBox(height: 16),
          Text(
            footer,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  // ── 詳細モード ──

  Widget _buildDetailTab() {
    return _buildTabBody(
      children: [_buildCardLayout(List.generate(4, _buildDetailCard))],
      footer: '行動順: A→B→C→D（行動値が同じなら左の人が先）\n'
          'AさんはBさんと、B・C・Dさんは1つ前の人と比べた結果です。',
    );
  }

  Widget _buildDetailCard(int idx) {
    final result = getCardResult(idx);
    return _buildLabeledCard('${names[idx]}さん', [
      _buildSpeedField(controllers[idx]),
      if (result != null) ...[
        const SizedBox(height: 8),
        Text(
          result.text,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: _statusColor(result.status),
          ),
        ),
      ],
    ]);
  }

  // ── シンプルモード ──

  Widget _buildSimpleTab() {
    final int? bVal = parseSpeed(_bBaseController.text);

    // B入力済みのとき各閾値を計算
    final int? aMin = bVal != null ? calc.minSpeedToGoFirst(bVal) : null;
    final int? cMax = bVal != null ? calc.neededToLoseTie(bVal) : null;
    final int? dMax = cMax != null ? calc.neededToLoseTie(cMax) : null;

    return _buildTabBody(
      children: [
        _buildLabeledCard('Bさん（基準）', [_buildSpeedField(_bBaseController)]),
        const SizedBox(height: 12),
        _buildCardLayout([
          _buildSimpleResultCard(
              'Aさん（Bより先）', aMin == null ? null : '$aMin以上で確定先攻'),
          _buildSimpleResultCard(
              'Cさん（Bより後）', cMax == null ? null : '$cMax以下で確定後攻'),
          _buildSimpleResultCard(
              'Dさん（Cより後）', dMax == null ? null : '$dMax以下で確定後攻'),
        ]),
      ],
      footer: '行動順: A→B→C→D（行動値が同じなら左の人が先）\n'
          'Dさんの値は、Cさんの素早さが上限ちょうどのときのものです。',
    );
  }

  // content が null のときは、Bさんの入力を促す
  Widget _buildSimpleResultCard(String label, String? content) {
    return _buildLabeledCard(label, [
      Text(
        content ?? 'Bさんの素早さを入力してください',
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: content != null
              ? _statusColor(OrderStatus.hint)
              : Colors.grey.shade400,
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('DQW 素早さ計算'),
        actions: [
          TextButton(onPressed: clearAll, child: const Text('クリア')),
        ],
        // 先頭の詳細モードを、起動したときに表示する
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: '詳細モード'),
            Tab(text: 'シンプルモード'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildDetailTab(),
          _buildSimpleTab(),
        ],
      ),
    );
  }
}
