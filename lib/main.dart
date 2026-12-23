import 'package:flutter/material.dart';

import 'speed_calc.dart';

void main() => runApp(const MyApp());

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

  // ── Tab1: B基準計算 ──
  final TextEditingController _bBaseController = TextEditingController();

  // ── Tab2: 詳細検証 ──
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

  // Tab2: カードidxの判定結果を返す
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

  // ── Tab1: B基準計算 ──

  Widget _buildBBaseTab() {
    final int? bVal = parseSpeed(_bBaseController.text);

    // B入力済みのとき各閾値を計算
    final int? aMin = bVal != null ? calc.minSpeedToGoFirst(bVal) : null;
    final int? cMax = bVal != null ? calc.neededToLoseTie(bVal) : null;
    final int? dMax = (cMax != null) ? calc.neededToLoseTie(cMax) : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildBattleTypeSelector(),
          const SizedBox(height: 12),

          // Bさん入力カード
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Bさん（基準）',
                      style: TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 14)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _bBaseController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      hintText: '素早さを入力',
                      isDense: true,
                      border: OutlineInputBorder(),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    ),
                    onChanged: (_) => onChanged(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // A / C / D の結果カード（幅600+: 横3列 / スマホ: 縦3列）
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 600;

              final resultCards = [
                _buildBBaseResultCard(
                  label: 'Aさん（Bより先）',
                  content: aMin != null
                      ? '$aMin以上で確定先攻'
                      : 'Bさんの素早さを入力してください',
                  color: aMin != null
                      ? _statusColor(OrderStatus.hint)
                      : Colors.grey.shade400,
                ),
                _buildBBaseResultCard(
                  label: 'Cさん（Bより後）',
                  content: cMax != null
                      ? '$cMax以下で確定後攻'
                      : 'Bさんの素早さを入力してください',
                  color: cMax != null
                      ? _statusColor(OrderStatus.hint)
                      : Colors.grey.shade400,
                ),
                _buildBBaseResultCard(
                  label: 'Dさん（Cより後）',
                  content: dMax != null
                      ? '$dMax以下で確定後攻'
                      : 'Bさんの素早さを入力してください',
                  color: dMax != null
                      ? _statusColor(OrderStatus.hint)
                      : Colors.grey.shade400,
                ),
              ];

              if (isWide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: resultCards.asMap().entries.map((e) {
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          left: e.key == 0 ? 0 : 4,
                          right: e.key == 2 ? 0 : 4,
                        ),
                        child: e.value,
                      ),
                    );
                  }).toList(),
                );
              }

              return Column(
                children: resultCards
                    .map((c) => Padding(
                        padding: const EdgeInsets.only(bottom: 8), child: c))
                    .toList(),
              );
            },
          ),

          const SizedBox(height: 8),
          Text(
            '行動順: A→B→C→D\n'
            'A確定先攻: actMax(B)以上 / C・D確定後攻: タイ負け計算',
            style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  Widget _buildBBaseResultCard({
    required String label,
    required String content,
    required Color color,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 14)),
            const SizedBox(height: 8),
            Text(
              content,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Tab2: 詳細検証 ──

  Widget _buildDetailTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildBattleTypeSelector(),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 600;
              final cards = List.generate(4, _buildDetailCard);

              if (isWide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: cards.asMap().entries.map((e) {
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          left: e.key == 0 ? 0 : 4,
                          right: e.key == 3 ? 0 : 4,
                        ),
                        child: e.value,
                      ),
                    );
                  }).toList(),
                );
              }

              return Column(
                children: cards
                    .map((c) => Padding(
                        padding: const EdgeInsets.only(bottom: 8), child: c))
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 8),
          Text(
            '行動順: A→B→C→D\n'
            '比較対象: A↔B, B↔A, C↔B, D↔C',
            style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailCard(int idx) {
    final result = getCardResult(idx);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${names[idx]}さん',
              style:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: controllers[idx],
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                hintText: '素早さを入力',
                isDense: true,
                border: OutlineInputBorder(),
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              ),
              onChanged: (_) => onChanged(),
            ),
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
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('DQW 素早さ計算'),
        actions: [
          TextButton(onPressed: clearAll, child: const Text('クリア')),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'シンプルモード'),
            Tab(text: '詳細モード'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildBBaseTab(),
          _buildDetailTab(),
        ],
      ),
    );
  }
}
