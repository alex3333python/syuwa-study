import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../logic/diagnosis_engine.dart';
import '../models/app_language.dart';
import '../models/lesson.dart';
import '../models/marela_codec.dart';
import '../models/question.dart';
import '../theme/app_colors.dart';
import 'demo_learners.dart';
import 'gemini_prompts.dart';
import 'teacher_gemini.dart';
import 'teacher_models.dart';

class TeacherHome extends StatefulWidget {
  final VoidCallback? onClose;
  final Future<Lesson?> Function(Lesson lesson)? onImportLesson;
  final TeacherLearnerSnapshot? deviceSnapshot;

  const TeacherHome({
    super.key,
    this.onClose,
    this.onImportLesson,
    this.deviceSnapshot,
  });

  @override
  State<TeacherHome> createState() => _TeacherHomeState();
}

class _TeacherHomeState extends State<TeacherHome> {
  static const _proxyKey = 'teacher_gemini_proxy_url';

  int _tab = 0;
  String _proxyUrl = 'http://127.0.0.1:8787';
  late List<TeacherLearnerSnapshot> _learners;
  late TeacherLearnerSnapshot _selected;
  TeacherAnalysisResult? _analysis;
  Lesson? _generated;
  Question? _converted;
  QuestionPromptMode _previewMode = QuestionPromptMode.easyJa;
  AppLanguage _previewLanguage = AppLanguage.portuguese;
  bool _reviewed = false;
  bool _busy = false;
  String? _status;
  String? _error;

  int _grade = 3;
  String _unitId = 'division';
  String _mathDifficulty = '標準';
  String _japaneseDifficulty = 'やさしい日本語';
  String _outputLanguage = 'easyJa';
  int _questionCount = 3;
  final _vocabController = TextEditingController(text: '等しく, ずつ');
  final _proxyController = TextEditingController(text: 'http://127.0.0.1:8787');
  final _apiKeyController = TextEditingController();
  late int _connectMode;
  String _targetLanguage = 'easyJa';
  Uint8List? _imageBytes;
  String _imageMime = 'image/png';

  @override
  void initState() {
    super.initState();
    _learners = [
      for (final learner in allDemoLearners)
        TeacherLearnerSnapshot.fromDemo(learner),
      if (widget.deviceSnapshot != null) widget.deviceSnapshot!,
    ];
    _selected = _learners.first;
    _proxyController.text = _proxyUrl;
    _connectMode =
        pagesCannotReachHttpProxy(Uri.base, _proxyUrl) ? 0 : 1;
    _loadProxyUrl();
  }

  Future<void> _loadProxyUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_proxyKey);
    if (!mounted || saved == null || saved.trim().isEmpty) return;
    setState(() {
      _proxyUrl = saved.trim();
      _proxyController.text = _proxyUrl;
    });
  }

  TeacherGemini get _gemini => TeacherGemini(
        proxyUrl: _proxyUrl,
        useBrowserKey: _connectMode == 0,
        browserApiKey: _apiKeyController.text,
      );

  static const _tabs = <_TeacherTab>[
    _TeacherTab(
      index: 0,
      label: '分析',
      icon: Icons.analytics_outlined,
      selectedIcon: Icons.analytics_rounded,
    ),
    _TeacherTab(
      index: 1,
      label: '教材',
      icon: Icons.auto_fix_high_outlined,
      selectedIcon: Icons.auto_fix_high_rounded,
    ),
    _TeacherTab(
      index: 2,
      label: '変換',
      icon: Icons.translate_outlined,
      selectedIcon: Icons.translate_rounded,
    ),
    _TeacherTab(
      index: 3,
      label: 'レポート',
      icon: Icons.summarize_outlined,
      selectedIcon: Icons.summarize_rounded,
    ),
  ];

  @override
  void dispose() {
    _vocabController.dispose();
    _proxyController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: AppColors.screenBackground,
      child: Column(
        children: [
          _TeacherHeader(onClose: widget.onClose),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 720;
                final body = SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 24, 40),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 880),
                      child: _tabBody(),
                    ),
                  ),
                );
                if (compact) {
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                        child: Wrap(
                          spacing: 8,
                          children: [
                            for (final item in _tabs)
                              ChoiceChip(
                                label: Text(item.label),
                                selected: _tab == item.index,
                                onSelected: (_) =>
                                    setState(() => _tab = item.index),
                              ),
                          ],
                        ),
                      ),
                      Expanded(child: body),
                    ],
                  );
                }
                return Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _tab,
                      onDestinationSelected: (index) =>
                          setState(() => _tab = index),
                      labelType: NavigationRailLabelType.all,
                      destinations: [
                        for (final item in _tabs)
                          NavigationRailDestination(
                            icon: Icon(item.icon),
                            selectedIcon: Icon(item.selectedIcon),
                            label: Text(item.label),
                          ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: body),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabBody() {
    switch (_tab) {
      case 1:
        return _generateTab();
      case 2:
        return _convertTab();
      case 3:
        return _reportTab();
      default:
        return _analysisTab();
    }
  }

  Widget _analysisTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _banner(),
        const SizedBox(height: 16),
        _connectionCard(),
        const SizedBox(height: 12),
        _learnerCard(),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _busy ? null : _runAnalysis,
          icon: const Icon(Icons.psychology_alt_rounded),
          label: Text(_busy ? 'Geminiで分析中…' : 'Geminiで学習分析する'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          _message(_error!, isError: true),
        ],
        if (_status != null) ...[
          const SizedBox(height: 12),
          _message(_status!),
        ],
        if (_analysis != null) ...[
          const SizedBox(height: 16),
          _analysisPanels(_analysis!),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _goToGenerateFromAnalysis(),
            icon: const Icon(Icons.arrow_forward_rounded),
            label: const Text('この分析から個別教材を作る'),
          ),
        ],
      ],
    );
  }

  Widget _generateTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _banner(),
        const SizedBox(height: 16),
        _card(
          title: '個別最適化教材',
          child: Column(
            children: [
              _dropdownRow<int>(
                label: '学年',
                value: _grade,
                items: const [3, 4, 5],
                labelFor: (value) => '小学$value年',
                onChanged: (value) => setState(() => _grade = value),
              ),
              _dropdownRow<String>(
                key: ValueKey('unit-$_unitId'),
                label: '算数の単元',
                value: _unitId,
                items: diagnosticUnits.map((unit) => unit.id).toList(),
                labelFor: (value) => diagnosticUnits
                    .firstWhere((unit) => unit.id == value)
                    .label,
                onChanged: (value) => setState(() => _unitId = value),
              ),
              _dropdownRow<String>(
                label: '算数の難易度',
                value: _mathDifficulty,
                items: const ['基礎', '標準', '発展'],
                labelFor: (value) => value,
                onChanged: (value) => setState(() => _mathDifficulty = value),
              ),
              _dropdownRow<String>(
                label: '日本語の難易度',
                value: _japaneseDifficulty,
                items: const ['学校日本語', 'やさしい日本語'],
                labelFor: (value) => value,
                onChanged: (value) =>
                    setState(() => _japaneseDifficulty = value),
              ),
              _dropdownRow<String>(
                label: '使用言語',
                value: _outputLanguage,
                items: const [
                  'schoolJa',
                  'easyJa',
                  'portuguese',
                  'tagalog',
                  'vietnamese',
                ],
                labelFor: _languageLabel,
                onChanged: (value) => setState(() => _outputLanguage = value),
              ),
              _dropdownRow<int>(
                label: '問題数',
                value: _questionCount,
                items: const [1, 2, 3, 4, 5],
                labelFor: (value) => '$value問',
                onChanged: (value) => setState(() => _questionCount = value),
              ),
              TextField(
                controller: _vocabController,
                decoration: const InputDecoration(labelText: '苦手な語彙（カンマ区切り）'),
              ),
              const SizedBox(height: 8),
              const Text(
                '日本語の難易度だけを変えた場合、数値・数式・正答・数学的思考は変えません。',
                style: TextStyle(color: Color(0xFF6B7280), height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _busy ? null : _runGenerate,
          icon: const Icon(Icons.auto_awesome_rounded),
          label: Text(_busy ? '教材を生成中…' : 'Geminiで教材を生成する'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          _message(_error!, isError: true),
        ],
        if (_generated != null) ...[
          const SizedBox(height: 16),
          _generatedPreview(_generated!),
        ],
      ],
    );
  }

  Widget _convertTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _banner(),
        const SizedBox(height: 16),
        _card(
          title: '学校教材の言語変換',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '算数プリントの画像を読み取り、数学的内容は変えずに言葉だけを変換します。',
                style: TextStyle(color: Color(0xFF6B7280), height: 1.4),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pickImage,
                icon: const Icon(Icons.image_outlined),
                label: Text(_imageBytes == null ? 'プリント画像を選ぶ' : '別の画像を選ぶ'),
              ),
              if (_imageBytes != null) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    _imageBytes!,
                    height: 180,
                    fit: BoxFit.contain,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _dropdownRow<String>(
                label: '変換先',
                value: _targetLanguage,
                items: const [
                  'schoolJa',
                  'easyJa',
                  'portuguese',
                  'tagalog',
                  'vietnamese',
                ],
                labelFor: _languageLabel,
                onChanged: (value) => setState(() => _targetLanguage = value),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _busy || _imageBytes == null ? null : _runConvert,
          icon: const Icon(Icons.translate_rounded),
          label: Text(_busy ? '変換中…' : 'Geminiで言語変換する'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          _message(_error!, isError: true),
        ],
        if (_converted != null) ...[
          const SizedBox(height: 16),
          _questionPreview(_converted!),
          const SizedBox(height: 8),
          CheckboxListTile(
            value: _reviewed,
            onChanged: (value) => setState(() => _reviewed = value ?? false),
            title: const Text('内容を確認した（数値と正答は元のプリントと同じ）'),
          ),
          FilledButton.icon(
            onPressed: _reviewed
                ? () => _exportLesson(_convertedAsLesson())
                : null,
            icon: const Icon(Icons.ios_share_rounded),
            label: const Text('確認済み教材を書き出す'),
          ),
          if (widget.onImportLesson != null) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _reviewed
                  ? () => _importToChild(_convertedAsLesson())
                  : null,
              icon: const Icon(Icons.download_rounded),
              label: const Text('確認した教材をMarelaに取り込む'),
            ),
          ],
        ],
      ],
    );
  }

  Widget _reportTab() {
    final split = _selected.languageMath;
    final analysis = _analysis;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _banner(),
        const SizedBox(height: 16),
        _card(
          title: '算数と日本語の比較',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('算数のつまずき信号: ${split.mathStruggleCount}'),
              Text('日本語のつまずき信号: ${split.languageStruggleCount}'),
              const SizedBox(height: 8),
              Text(
                split.insufficientData
                    ? '記録が少ないため、ここでは断定しません。'
                    : split.languageLikelyPrimary
                    ? '日本語表現の理解が先に見えます。算数学力不足と決めつけないでください。'
                    : split.mathLikelyPrimary
                    ? '計算や単元の理解が先に見えます。言葉の支援と切り分けて確認してください。'
                    : '算数と日本語の両方に信号があります。追加問題で切り分けてください。',
                style: const TextStyle(
                  height: 1.45,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _card(
          title: 'つまずきの仮説',
          child: Text(
            analysis?.errorHypothesis ?? 'Gemini分析を実行すると、誤答原因の仮説がここに入ります。',
            style: const TextStyle(height: 1.45),
          ),
        ),
        const SizedBox(height: 12),
        _card(
          title: '推奨学習単元',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final item
                  in analysis?.recommendedLearning ??
                      _selected.diagnosis.weakUnits.map((unit) => unit.label))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('・$item'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _card(
          title: '指導上の注意点',
          child: Text(
            analysis?.teachingNotes ??
                '母語や図、具体物で数学的理解を確認してから、学校日本語の表現を戻してください。',
            style: const TextStyle(height: 1.45),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _goToGenerateFromAnalysis,
          icon: const Icon(Icons.auto_fix_high_rounded),
          label: const Text('個別教材生成へ'),
        ),
      ],
    );
  }

  Widget _banner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1F3A5F),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Text(
        '教師・教育支援者専用 / コンテスト用は架空の児童データのみ。APIキーはソースにもGitHubにも入れません。',
        style: TextStyle(
          color: Colors.white,
          height: 1.4,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _connectionCard() {
    final pagesBlocked = pagesCannotReachHttpProxy(Uri.base, _proxyUrl);
    return _card(
      title: 'Geminiへの接続',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (pagesBlocked) ...[
            const Text(
              'このページは HTTPS です。http://127.0.0.1 にはつながれません。下の「このブラウザ」でキーを入れるか、HTTPS のトンネル URL を使ってください。',
              style: TextStyle(color: Color(0xFF6B7280), height: 1.4),
            ),
            const SizedBox(height: 12),
          ],
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(
                value: 0,
                label: Text('このブラウザ'),
                icon: Icon(Icons.lock_rounded),
              ),
              ButtonSegment(
                value: 1,
                label: Text('プロキシ'),
                icon: Icon(Icons.dns_rounded),
              ),
            ],
            selected: {_connectMode},
            onSelectionChanged: (value) {
              setState(() => _connectMode = value.first);
            },
          ),
          const SizedBox(height: 12),
          if (_connectMode == 0) ...[
            TextField(
              controller: _apiKeyController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Gemini APIキー（この画面だけ・保存しません）',
                hintText: 'Google AI Studio で発行',
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'キーは児童アプリやリポジトリには入りません。GitHub Pages からでも Google の HTTPS API に直接つながります。',
              style: TextStyle(color: Color(0xFF6B7280), height: 1.4),
            ),
          ] else ...[
            TextField(
              controller: _proxyController,
              decoration: const InputDecoration(
                labelText: 'プロキシURL',
                hintText: 'https://xxxx.trycloudflare.com または http://127.0.0.1:8787',
              ),
              onSubmitted: (value) => _saveProxy(value),
              onChanged: (value) => _proxyUrl = value.trim(),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => _saveProxy(_proxyUrl),
                child: const Text('接続先を保存'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _learnerCard() {
    return _card(
      title: '対象の児童（架空データ）',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<String>(
            key: ValueKey(_selected.id),
            initialValue: _selected.id,
            items: [
              for (final learner in _learners)
                DropdownMenuItem(
                  value: learner.id,
                  child: Text(learner.displayName),
                ),
            ],
            onChanged: (id) {
              final next = _learners.where((learner) => learner.id == id);
              if (next.isEmpty) return;
              setState(() {
                _selected = next.first;
                _analysis = null;
              });
            },
          ),
          const SizedBox(height: 8),
          Text(_selected.profileNote, style: const TextStyle(height: 1.4)),
          Text(
            '${_selected.gradeLabel} / 使用言語: ${_selected.homeLanguage}',
            style: const TextStyle(color: Color(0xFF6B7280)),
          ),
        ],
      ),
    );
  }

  Widget _analysisPanels(TeacherAnalysisResult analysis) {
    return Column(
      children: [
        _card(title: '算数の理解状況', child: Text(analysis.mathUnderstanding)),
        const SizedBox(height: 10),
        _card(title: '日本語の理解状況', child: Text(analysis.japaneseUnderstanding)),
        const SizedBox(height: 10),
        _card(title: '苦手な算数の単元', child: Text(analysis.weakMathUnits.join('、'))),
        const SizedBox(height: 10),
        _card(
          title: '苦手な教科特有の日本語表現',
          child: Text(analysis.weakJapaneseExpressions.join('、')),
        ),
        const SizedBox(height: 10),
        _card(title: '誤答の原因についての仮説', child: Text(analysis.errorHypothesis)),
        const SizedBox(height: 10),
        _card(
          title: '分析の根拠',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final item in analysis.evidence) Text('・$item')],
          ),
        ),
        const SizedBox(height: 10),
        _card(
          title: '追加で確認すべき問題',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final item in analysis.followUpQuestions) Text('・$item'),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _card(
          title: '推奨される学習内容',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final item in analysis.recommendedLearning) Text('・$item'),
            ],
          ),
        ),
        if (analysis.insufficientData) ...[
          const SizedBox(height: 10),
          _message('情報が足りないため、断定していません。追加の診断を先に行ってください。'),
        ],
      ],
    );
  }

  Widget _generatedPreview(Lesson lesson) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _card(
          title: lesson.title,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(lesson.description),
              const SizedBox(height: 8),
              Text('問題数: ${lesson.questions.length}'),
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (final question in lesson.questions) ...[
          _questionPreview(question),
          const SizedBox(height: 10),
        ],
        CheckboxListTile(
          value: _reviewed,
          onChanged: (value) => setState(() => _reviewed = value ?? false),
          title: const Text('教材を確認した。この内容を児童アプリへ渡してよい。'),
        ),
        FilledButton.icon(
          onPressed: _reviewed ? () => _exportLesson(lesson) : null,
          icon: const Icon(Icons.ios_share_rounded),
          label: const Text('確認済みJSONを書き出す'),
        ),
        if (widget.onImportLesson != null) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _reviewed ? () => _importToChild(lesson) : null,
            icon: const Icon(Icons.download_rounded),
            label: const Text('確認した教材をMarelaに取り込む'),
          ),
        ],
      ],
    );
  }

  Widget _questionPreview(Question question) {
    final prompt = question.promptFor(_previewLanguage, _previewMode);
    return _card(
      title: '問題 ${question.id}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('学校日本語'),
                selected: _previewMode == QuestionPromptMode.schoolJa,
                onSelected: (_) =>
                    setState(() => _previewMode = QuestionPromptMode.schoolJa),
              ),
              ChoiceChip(
                label: const Text('やさしい日本語'),
                selected: _previewMode == QuestionPromptMode.easyJa,
                onSelected: (_) =>
                    setState(() => _previewMode = QuestionPromptMode.easyJa),
              ),
              for (final language in const [
                AppLanguage.portuguese,
                AppLanguage.tagalog,
                AppLanguage.vietnamese,
              ])
                ChoiceChip(
                  label: Text(nativePromptModeLabel(language)),
                  selected:
                      _previewMode == QuestionPromptMode.native &&
                      _previewLanguage == language,
                  onSelected: (_) => setState(() {
                    _previewMode = QuestionPromptMode.native;
                    _previewLanguage = language;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            prompt,
            style: const TextStyle(fontWeight: FontWeight.w700, height: 1.4),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < question.choices.length; i++)
            Text(
              '${i == question.correctAnswer ? '◎' : '・'} ${question.choices[i]}',
            ),
          const SizedBox(height: 8),
          Text('ヒント1: ${question.equationHint}'),
          Text('ヒント2: ${question.thinkingHint}'),
          Text('ヒント3: ${question.visualHint}'),
          Text(
            '語彙: ${question.vocabularyEntries.map((entry) => entry.term).join('、')}',
          ),
          Text('解説: ${question.explanationFor(_previewLanguage)}'),
        ],
      ),
    );
  }

  Widget _card({required String title, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _message(String text, {bool isError = false}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isError ? const Color(0xFFFFF1F2) : const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: isError ? const Color(0xFF9F1239) : const Color(0xFF065F46),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _dropdownRow<T>({
    Key? key,
    required String label,
    required T value,
    required List<T> items,
    required String Function(T value) labelFor,
    required ValueChanged<T> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DropdownButtonFormField<T>(
        key: key,
        initialValue: value,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final item in items)
            DropdownMenuItem(value: item, child: Text(labelFor(item))),
        ],
        onChanged: (next) {
          if (next == null) return;
          onChanged(next);
        },
      ),
    );
  }

  String _languageLabel(String value) {
    switch (value) {
      case 'schoolJa':
        return '学校日本語';
      case 'easyJa':
        return 'やさしい日本語';
      case 'portuguese':
        return 'ポルトガル語';
      case 'tagalog':
        return 'タガログ語';
      case 'vietnamese':
        return 'ベトナム語';
      default:
        return value;
    }
  }

  void _goToGenerateFromAnalysis() {
    setState(() {
      final analysis = _analysis;
      if (analysis != null) {
        _applyAnalysisToGenerateFields(analysis);
      }
      _tab = 1;
    });
  }

  void _applyAnalysisToGenerateFields(TeacherAnalysisResult analysis) {
    for (final unit in diagnosticUnits) {
      final matched = analysis.weakMathUnits.any((label) {
        final lower = label.toLowerCase();
        return lower.contains(unit.id) ||
            label.contains(unit.label) ||
            unit.label.contains(label);
      });
      if (matched) {
        _unitId = unit.id;
        break;
      }
    }
    if (analysis.weakJapaneseExpressions.isNotEmpty) {
      _vocabController.text = analysis.weakJapaneseExpressions
          .take(5)
          .join(', ');
    }
  }

  Future<void> _saveProxy(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_proxyKey, value.trim());
    if (!mounted) return;
    setState(() {
      _proxyUrl = value.trim();
      _status = '接続先を保存しました。';
    });
  }

  Future<void> _runAnalysis() async {
    setState(() {
      _busy = true;
      _error = null;
      _status = 'Geminiに分析を依頼しています…';
    });
    try {
      await _gemini.ready();
      final result = await _gemini.analyze(_selected);
      if (!mounted) return;
      setState(() {
        _analysis = result;
        _status = '分析が完了しました。固定文ではなく、今回のGemini応答です。';
        _busy = false;
        _applyAnalysisToGenerateFields(result);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = null;
        _error = error.toString();
      });
    }
  }

  Future<void> _runGenerate() async {
    setState(() {
      _busy = true;
      _error = null;
      _reviewed = false;
    });
    try {
      await _gemini.ready();
      final lesson = await _gemini.generate(
        MaterialGenerateRequest(
          grade: _grade,
          unitId: _unitId,
          mathDifficulty: _mathDifficulty,
          japaneseDifficulty: _japaneseDifficulty,
          outputLanguage: _outputLanguage,
          questionCount: _questionCount,
          weakVocabulary: _vocabController.text
              .split(RegExp(r'[,、]'))
              .map((item) => item.trim())
              .where((item) => item.isNotEmpty)
              .toList(),
          analysis: _analysis,
        ),
      );
      if (!mounted) return;
      setState(() {
        _generated = lesson;
        _busy = false;
        _tab = 1;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _pickImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    final file = result?.files.single;
    if (file?.bytes == null) return;
    setState(() {
      _imageBytes = file!.bytes;
      _imageMime = _mimeFor(file.extension);
      _converted = null;
      _reviewed = false;
    });
  }

  String _mimeFor(String? extension) {
    switch (extension?.toLowerCase()) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      default:
        return 'image/png';
    }
  }

  Future<void> _runConvert() async {
    final bytes = _imageBytes;
    if (bytes == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _reviewed = false;
    });
    try {
      await _gemini.ready();
      final question = await _gemini.convert(
        ConvertMaterialRequest(
          mimeType: _imageMime,
          base64Image: base64Encode(bytes),
          targetLanguage: _targetLanguage,
        ),
      );
      if (!mounted) return;
      setState(() {
        _converted = question;
        _busy = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.toString();
      });
    }
  }

  Lesson _convertedAsLesson() {
    final question = _converted!;
    return Lesson(
      id: 90000,
      levelId: 1,
      type: LessonType.practice,
      title: '変換教材（確認済み）',
      description: 'プリント画像から言語だけを変換した教材です。',
      completed: false,
      locked: false,
      stars: 0,
      maxStars: 3,
      questions: [question],
    );
  }

  Future<void> _exportLesson(Lesson lesson) async {
    final bundle = MarelaCodec.encodeBundle(
      lesson: lesson,
      reviewedByTeacher: true,
    );
    final encoded = const JsonEncoder.withIndent('  ').convert(bundle);
    await Clipboard.setData(ClipboardData(text: encoded));
    if (!mounted) return;
    setState(() => _status = '確認済みJSONをクリップボードにコピーしました。児童アプリの設定から取り込めます。');
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('確認済み教材JSONをコピーしました')));
  }

  Future<void> _importToChild(Lesson lesson) async {
    final imported = await widget.onImportLesson?.call(lesson);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          imported == null ? '取り込みに失敗しました' : '「${imported.title}」をMarelaに入れました',
        ),
      ),
    );
  }
}

class _TeacherTab {
  final int index;
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  const _TeacherTab({
    required this.index,
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });
}

class _TeacherHeader extends StatelessWidget {
  final VoidCallback? onClose;

  const _TeacherHeader({this.onClose});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Row(
        children: [
          Image.asset(
            'assets/brand/marela_icon.png',
            width: 40,
            height: 40,
            filterQuality: FilterQuality.high,
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Marela 教師ツール',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
          ),
          if (onClose != null)
            TextButton(onPressed: onClose, child: const Text('児童アプリへ戻る')),
        ],
      ),
    );
  }
}
