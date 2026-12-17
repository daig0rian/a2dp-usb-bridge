# pi-zero-tuner

[English](README.md) | 日本語

Raspberry Pi Zero W + Waveshare LCD HAT で作る、アンプにつなぐ90年代風のネットラジオチューナーです。スマホなしで SomaFM を聴けて、スマホの音楽も Bluetooth で流せます。

![アンプの上でネットラジオを再生する pi-zero-tuner](images/tuner.jpg)

## 特徴

- **スマホなしでネットラジオ。** SomaFM の全チャンネル（50局ほど）をボタンで切り替えて聴けます。
- **90年代の音楽プレーヤー風の画面。** 局名、曲名、スペクトラムアナライザーを表示します。
- **USB でアンプにつなぐ。** USB 入力のあるアンプに直接、または安価な USB オーディオ変換でライン入力へ。
- **Bluetooth 入力付き。** スマホの音楽も同じアンプで流せます。
- **オーディオ機器らしいケース。** 3D プリントで作れます。
- **軽量。** Pi Zero W 1台で動作します。

## 用意するもの

- Raspberry Pi Zero W
- Waveshare 1.3inch LCD HAT（240×240）
- USB オーディオ機器。USB 入力のあるアンプか、USB オーディオ変換（CM108、16bit/48kHz を想定）と 3.5mm→RCA ケーブル
- それをつなぐ micro USB OTG ケーブル
- microSD カードと micro USB の電源
- ケース（任意。[ケース](#ケース)を参照）

## 入れ方

1. [Releases](https://github.com/daig0rian/pi-zero-tuner/releases/latest) から `*-pi-zero-tuner.img.xz` をダウンロードします。
2. Raspberry Pi Imager で microSD カードに書き込みます。Imager の「OS のカスタマイズ」は使いません。
3. カードの boot パーティションにある `pi-zero-tuner.conf` を開き、`wifi_ssid` と `wifi_psk` を書きます。画面を日本語にするときは `language` を `ja` にします。
4. USB オーディオ機器を Pi の **USB** ポート（PWR IN ではない）につなぎ、カードを挿して電源を入れます。初回起動では1度だけ自動で再起動します。
5. ラジオが鳴ります。スマホの音楽を流すときは、スマホの Bluetooth 設定で `pi-zero-tuner` を選びます（PIN 不要）。

ケースに入れるとポートの表示が隠れます。ケースの端に近いほうが PWR IN、もう一方が USB です。

| ケース（背面から） | スタック型ケース |
|---|---|
| ![ケースの背面。2つの micro USB ポートにケーブルが挿さっている](images/back.jpg) | ![スタック型ケース。背面の2つの micro USB ポートにケーブルが挿さっている](images/stack.jpg) |

### 設定ファイル

boot パーティションの `pi-zero-tuner.conf` の項目です。

| 項目 | 内容 |
|---|---|
| `wifi_ssid`, `wifi_psk` | Wi-Fi のネットワーク名とパスワード |
| `password` | ユーザー `pi` のパスワード。設定すると SSH が有効になる |
| `ssh_authorized_key` | `pi` の SSH 公開鍵。設定すると SSH が有効になる |
| `hostname` | ホスト名（既定 `pi-zero-tuner`） |
| `bt_name` | スマホに表示される名前（既定 `pi-zero-tuner`） |
| `volume` | 起動時の音量、0〜100（既定 `80`） |
| `alsa_device` | ラジオの出力先の ALSA デバイス（既定 `default`） |
| `language` | 画面の言語。`en`（既定）か `ja` |
| `screen_off_after` | 停止してから画面を消すまでの時間。`30s`・`3m`・`1h`、または `never`（既定） |

- `wifi_psk` と `password` は、反映したあと設定ファイルから削除されます。
- SSH は `password` か `ssh_authorized_key` を設定するまで無効です。
- Wi-Fi を変えるときは、`wifi_ssid` と `wifi_psk` を書き直して再起動します。

## 使い方

| キー | 動作 |
|---|---|
| KEY1 | ラジオ |
| KEY2 | Bluetooth。前回つないだスマホにつなぐ |
| KEY3 | 停止 |
| KEY3 を3秒長押し | 電源を切る |

| ジョイスティック | ラジオ | Bluetooth |
|---|---|---|
| 上下 | 音量 | 音量 |
| 左右 | 前／次の局 | 前／次の曲 |
| 押す | 一時停止／再開 | 再生／一時停止 |

- 電源はそのまま抜いても SD カードは壊れません。電源を入れると、前回聴いていた局が鳴ります。
- スマホとつながるのは Bluetooth モードのときだけです。ラジオや停止に切り替えると切断し、スマホからつなぐと Bluetooth モードになります。ラジオと Bluetooth は同時には鳴りません。
- 一般的な Bluetooth スピーカーと同じく、近くにいれば誰でもペアリングして音を流せます。

## ケース

| [Ｌ型ケース](case/docs/right-angle.ja.md) | [スタック型ケース](case/docs/stacked.ja.md) |
|---|---|
| ![Ｌ型ケースの組み立て図](case/images/assembly.png) | ![スタック型ケースの組み立て図](case/images/stack_assembly.png) |
| ピンヘッダのない Pi Zero W 用。Ｌ型ピンヘッダ（秋月電子 PH-2x20RG）をはんだ付けする | ピンヘッダ付きの Pi Zero WH 用。そのまま使う |
| 正面に画面、背面にケーブル。70 × 47.6 × 39.5 mm | 画面を上にして平らに置く。70 × 35 × 24 mm |
| PLA で約2時間・35 g | PLA で約1時間・19 g |

OpenSCAD で設計しており、サポートなしで印刷できます。部品、印刷、組み立ては [case/README.ja.md](case/README.ja.md) にあります。

## 既知の制限

- Bluetooth のコーデックは aptX HD・aptX・SBC で、AAC や LDAC には対応していません。aptX HD で音が途切れるときは、Android の開発者向けオプションで aptX にします。
- 出力は 16bit/48kHz です。それ以外の音源はリサンプルされます。
- USB オーディオ機器側で変えた音量は画面に表示されません。
- `alsa_device` を `default` 以外にすると、ラジオではスペクトラムアナライザーが動きません。

## 開発

```
スマホ
  └─A2DP──► BlueZ ──► BlueALSA ──► bluealsa-aplay ──┐
                                                    ├──► ALSA ──► USB DAC ──► アンプ
  ┌──► mpv (48kHz) ─────────────────────────────────┘     │
  │                                                       └──► スペクトラムアナライザー
ネットラジオ
```

| パス | 役割 |
|---|---|
| `app/main.py` | モード管理とボタン |
| `app/ui.py`, `app/spectrum.py`, `app/lcd.py` | 画面 |
| `app/bluetooth.py` | ペアリングエージェントと AVRCP |
| `app/radio.py` | SomaFM の局リストと mpv |
| `alsa/pcm_a2dptap.c` | スペクトラムアナライザー用に音を写し取る ALSA プラグイン |
| `image/stage-tuner/00-install/files/install.sh` | インストールの手順。イメージと `deploy.sh` の両方が使う |
| `case/` | ケース |

ルートファイルシステムは読み取り専用（overlayroot）です。最後の局、ペアリング、Wi-Fi の設定はデータ用パーティション（`tunerdata`）に残します。

### 変更を実機で試す

```sh
./deploy.sh                    # 送り先は pi@pi-zero-tuner.local
./deploy.sh pi@192.168.1.20    # 送り先を指定する場合
./deploy.sh --keep             # SD カードにも書き込んで再起動する
```

`deploy.sh` は手元の作業ツリーを SSH で実機に送り、変わったところを再起動します。再生がいったん止まります。変更は次の再起動まで有効で、残すときとブート設定を変えるときは `--keep` を使います。Windows では Git Bash で実行します。

開発用の機器でパスワードの入力を省くには、一度だけ次を実行して再起動します。

```sh
echo 'pi ALL=(ALL) NOPASSWD: ALL' | sudo overlayroot-chroot tee /etc/sudoers.d/tuner-dev
```

### イメージを作る

`v*` タグを push すると、GitHub Actions が pi-gen でイメージを作り、Release に添付します。`v1.1.0-rc.1` のように `-` を含むタグは pre-release になります。イメージを作るのはリリースと、初回起動・データ用パーティション・`01-run.sh` を試すときだけで、それ以外は `deploy.sh` で試します。

## ライセンス

MIT
