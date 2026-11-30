# Marela 教師向け AI（Google AI Challenge）

児童向けアプリから Gemini は呼びません。教師・支援者専用の画面と、別プロセスのプロキシだけが Gemini に接続します。

## 構成

- 児童アプリ: `lib/main.dart`
- 教師ツール: 設定 → 「教師・支援者向けAI（大人専用）」または `flutter run -t lib/teacher_main.dart`
- Gemini プロキシ: `server/`（`GEMINI_API_KEY` は環境変数のみ。リポジトリに含めない）

## 起動

```powershell
$env:GEMINI_API_KEY = "YOUR_KEY"
cd server
dart pub get
dart run bin/server.dart
```

別ターミナル:

```powershell
flutter run
```

教師ツールの接続先は `http://127.0.0.1:8787` です。

## 教材の受け渡し

1. 教師ツールで生成・変換する
2. 内容を確認する
3. JSON を書き出す、または「Marelaに取り込む」
4. 児童アプリの学びマップに追加される（教師確認済みのものだけ）

コンテストでは架空児童（Lucas / Mai / A.K.）を使ってください。

## GitHub Pages

児童向け画面と教師ツールの画面は
https://alex3333python.github.io/syuwa-study/
で開けます。

HTTPS の Pages から `http://127.0.0.1:8787` にはつながれません。次のどちらかを使います。

1. 教師ツールの「このブラウザ」に Gemini API キーを入力する（ソースにも GitHub にも保存しません）
2. ローカルの `server` を HTTPS トンネルで公開し、その URL をプロキシ欄に貼る

```powershell
cloudflared tunnel --url http://127.0.0.1:8787
```
