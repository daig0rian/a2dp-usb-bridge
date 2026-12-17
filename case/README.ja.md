# ケース

[English](README.md) | 日本語

pi-zero-tuner の 3D プリント用ケースです。Pi のピンヘッダに合わせて選びます。

| [Ｌ型ケース](docs/right-angle.ja.md) | [スタック型ケース](docs/stacked.ja.md) |
|---|---|
| ![Ｌ型ケースの組み立て図](images/assembly.png) | ![スタック型ケースの組み立て図](images/stack_assembly.png) |
| ピンヘッダのない **Pi Zero W** 用。Ｌ型ピンヘッダをはんだ付けする | ピンヘッダ付きの **Pi Zero WH** 用 |
| オーディオ機器のように、正面に画面とボタン、背面にケーブル | 画面を上にして平らに置く。背面にケーブル |
| 70 × 47.6 × 39.5 mm | 70 × 35 × 24 mm |
| PLA で約2時間・35 g | PLA で約1時間・19 g |

どちらもサポートなしで印刷でき、Prusa MINI と PLA・PETG で作って確かめています。Pi Zero 2 W も大きさとポートの位置が同じなので入るはずです。

## 作り方

1. テストピースを印刷して、手元の HAT とねじに合うか確かめます（[はめ合いの調整](docs/adjusting.ja.md)）。
2. ケースを印刷します（[印刷](docs/printing.ja.md)）。
3. 組み立てます（[Ｌ型ケース](docs/right-angle.ja.md)、[スタック型ケース](docs/stacked.ja.md)）。

`stl/` の STL はそのまま印刷できます。合わないところがあるときだけ、値を変えて作り直します。

## ファイル

| ファイル | 内容 |
|---|---|
| `stl/` | 印刷用 STL。印刷する向きで出力済み。`stack_*` はスタック型ケース専用で、`keys`・`joycap`・`joycap_test`・`fit_test` は両方で使う |
| `tuner_case.scad` | Ｌ型ケース（OpenSCAD） |
| `stack_case.scad` | スタック型ケース |
| `hat.scad` | 両方で共通の部分。HAT の寸法、前面パネル、キー、ジョイスティックキャップ |
| `build.sh` | すべての STL と画像を作り直す |
