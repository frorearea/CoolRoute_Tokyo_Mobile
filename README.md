# CoolRoute Tokyo（モバイル版）

東京の高温環境下における徒歩経路を比較・提案する Android アプリです。OpenStreetMap の歩行ネットワークと、東京都の公式オープンデータ（緑地・給水スポット）、国土交通省 Project PLATEAU の建物 3D モデルを用いて、道路ごとの「モデル上の暑さ曝露指標」を計算し、3 種類の経路を地図上で比較表示します。

アプリは**完全オフライン**で動作します。ルート探索・曝露モデル・UI はすべて端末内で実行され、必要なデータはすべてアプリに同梱されています。

> **Heat Exposure Score** は経路比較のためのモデル推定指標であり、熱中症の発症確率・医学的リスク・医学的に検証された効果を示すものではありません。実際の環境・天候・体調によって状況は異なります。

## 主な機能

- **3 ルートの同時比較**
  - **Fastest Route（最短）**：歩行距離のみをコストとする
  - **Balanced Route（バランス）**：距離とモデル熱曝露をバランス（λ=1）
  - **Coolest Route（涼しさ優先）**：低モデル熱曝露をより重視（λ=3）
- **Building Shade（建物による推定日陰）**
  - 秋分日の 09:00 / 12:00 / 15:00 の 3 シナリオを切り替え、Balanced / Coolest が再計算される
- **オフライン地図**
  - 東京23区のオフラインタイル（z10–15）を同梱。ネットワーク不要で地図を表示
- **全都市レイヤー**
  - 暑さ曝露・推定日陰・給水スポット（567 箇所）を地図上にオーバーレイ表示
- **ルート詳細**
  - 各ルートの所要時間・距離・平均曝露・累積曝露・緑の多さ・給水アクセス・日陰指標を比較

## 対象範囲（東京23区）

| 項目 | 値 |
|---|---|
| Road Graph | **409,472 Node / 1,206,772 有向 Edge** |
| Building Shade | Project PLATEAU（671 source mesh、LOD2 + 完全 LOD1 フォールバック） |
| 給水スポット | **567 箇所**（東京都水道局 Tokyowater Drinking Station） |
| オフラインタイル | z10–15（約 1,600 枚） |
| Graph Schema | Browser Graph Schema `1.1.0` / Shade Schema `1.0.0` |

## 使い方

1. 地図をタップして**出発地**を選択
2. もう一度タップして**目的地**を選択
3. 最短・バランス・涼しさ優先の 3 ルートが同時に表示される
4. ルートカードのタップで強調表示を切り替え
5. 左上の「地図表示」パネルでレイヤー（暑さ曝露・推定日陰・給水スポット）を切り替え
6. 「日陰条件」で 09:00 / 12:00 / 15:00 を切り替えると、Balanced / Coolest が再計算される
7. ルートカードの「詳細」から、各ルートの指標と最短ルートとの比較を確認できる

選択位置は Tokyo23 の範囲内で、かつ最寄りの歩行道路ノードから **300m 以内**である必要があります。異なる連結成分にまたがる選択では、ルートを計算できないことを明示的に報告します。

## モデル

```text
baseHeatExposure
= 0.7 × (1 - green_score)
+ 0.3 × water_penalty

shadeAwareHeatExposure
= 0.75 × baseHeatExposure
+ 0.25 × (1 - shade_score)

Fastest:  distance
Balanced: distance × (1 + 1 × shadeAwareHeatExposure)
Coolest:  distance × (1 + 3 × shadeAwareHeatExposure)
```

Fastest は日陰を参照せず、常に距離のみで計算します。Balanced と Coolest は同一の Weighted Dijkstra を使用し、重み関数だけを切り替えることで 3 種類の経路を導出します。

## 都市規模のためのアーキテクチャ

40 万ノード・120 万エッジのグラフをモバイル端末で快適に扱うため、以下の設計を採用しています。

- **コンパクトバイナリ Graph（CRGR v1）**
  - 座標は 1e7 量子化の Int32、エッジはノードインデックス参照、日陰スコアは Float32 配列として格納
  - 288MB の JSON を **34MB（gzip）** に圧縮してアプリに同梱
- **バックグラウンド読み込み**
  - gzip 解凍とグラフ解析をバックグラウンド isolate で実行し、起動時の UI ブロックを回避
- **Worker isolate でのルート探索**
  - グラフを常駐 worker isolate に保持し、3 モードの Weighted Dijkstra（バイナリヒープ）を非同期で計算
- **プリレンダリングタイル**
  - 全都市の暑さ曝露・日陰レイヤーは、120 万エッジを直接描画せず、スクリプトで PNG タイルに事前レンダリングしてオーバーレイ表示
- **指標は経路単位で計算**
  - Dijkstra はエッジのインデックス列を返し、経路に含まれる数百エッジのみをオブジェクト化して指標を計算

## データソース

| データ | 提供元 | ライセンス |
|---|---|---|
| 歩行ネットワーク | OpenStreetMap contributors | ODbL |
| 緑地 | 東京都「緑のオープンデータ（GISデータ）」 | 東京都オープンデータ |
| 給水スポット | 東京都水道局 Tokyowater Drinking Station | CC BY |
| 建物 3D モデル（日陰） | 国土交通省 Project PLATEAU | PLATEAU Site Policy / CC BY 4.0 |

アプリは**公式オープンデータのみ**を使用します。データ取得に失敗した場合は明示的に報告し、偽造データや検証できないデータで代替することはありません。

## テスト

- `flutter analyze`：No issues
- `flutter test`：**133 テスト通過**（ルーティング・状態・UI・Tokyo23 専用テストを含む）

## 既知の制限

- **グラフの連結成分**：Tokyo23 Road Graph は行政区ごとの取得と簡略化により複数の連結成分に分かれています。異なる成分間ではルートを計算できず、その旨を明示的に報告します（将来の改善項目として、道路トポロジーの再構築を検討）。
- **日陰はモデル推定**：固定日時の太陽幾何と建物形状からのオフライン投影であり、実測の日陰・気温・樹冠・天候・通行可否を示すものではありません。
- **オフラインタイルの上限**：タイルは z15 まで同梱しています（z16 以上はデータ量の制約のため）。
- 本アプリは道路データ・日陰条件・Heat Exposure Score が個人の安全を保証する、疾病を予防する、または医学的に検証された効果を示すものではありません。

## ディレクトリ構成

```text
lib/
  config/            座標・モデルパラメータ設定
  routing/           ルーティングと曝露モデル
  routing/tokyo23/   都市規模のコンパクトグラフ・Dijkstra
  state/             コントローラ（UI 抽象インターフェース + Tokyo23 実装）
  widgets/           地図とパネル UI
  screens/           ホーム・ルート詳細・アプリ説明
  main.dart          アプリエントリ
assets/
  data/              グラフ・環境 metadata・給水スポット
  tiles/             オフライン地図タイル
  tiles_heat/        暑さ曝露タイル
  tiles_shade/       日陰タイル（シナリオ別）
tools/               タイル生成スクリプト
test/                テスト（synthetic fixture のみ）
```

## ドキュメント

- [docs/METHODOLOGY.md](docs/METHODOLOGY.md)：モデルとパラメータの詳細
- [docs/DATA_SOURCES.md](docs/DATA_SOURCES.md)：データソースとライセンスの詳細
- [docs/BUILD_AND_ENVIRONMENT.md](docs/BUILD_AND_ENVIRONMENT.md)：ビルド環境と検証項目

## クレジット

- 地図データ：© OpenStreetMap contributors（ODbL）
- 建物 3D モデル：© 国土交通省 Project PLATEAU
- 緑地・給水スポット：東京都公式オープンデータ（CC BY）
