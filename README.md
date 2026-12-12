# a2dp-usb-bridge

Raspberry Pi Zero W を、**Bluetooth A2DPシンク → USBオーディオ出力**の
ブリッジ兼**インターネットラジオ**にするプロジェクト。
SDカードイメージを書いて電源を入れればそのまま使える。

想定する出力先は、USB入力（CM108、16bit/48kHz）を持つアンプなど、
USBオーディオデバイス全般。

## ハードウェア

- Raspberry Pi Zero W
- WaveShare 1.3inch 240×240 IPS LCD HAT（ST7789V、SPI、ジョイスティック＋キー3個）
- USBオーディオデバイス（micro USB OTGケーブルで接続。Pi Zero Wの
  データ用micro USBポート側に挿すこと。電源用ポートではない）

ピン割り当て（HAT標準）:

| 機能 | GPIO |
|---|---|
| LCD SCLK / MOSI / CS | 11 / 10 / 8 |
| LCD DC / RST / BL | 25 / 27 / 24 |
| ジョイスティック 上/下/左/右/押 | 6 / 19 / 5 / 26 / 13 |
| KEY1 / KEY2 / KEY3 | 21 / 20 / 16 |

## イメージの書き方

1. GitHub Releases（またはActionsのArtifacts）から
   `*-a2dp-usb-bridge.img.xz` をダウンロードする。
2. Raspberry Pi Imager 等でSDカードに書く。
3. 書いたSDカードのbootパーティションにある
   `a2dp-usb-bridge.conf` を編集し、Wi-FiのSSIDとパスワードを入れる。
4. Pi Zero Wに挿して電源ON。初回起動でWi-Fiとホスト名が設定される。

SSHは有効（ユーザー `pi` / パスワード `raspberry`）。公開ネットワークで
使う場合は必ずパスワードを変更すること。

### 設定ファイル（bootパーティションの a2dp-usb-bridge.conf）

```ini
[a2dp]
wifi_ssid = your-ssid
wifi_psk = your-password
hostname = a2dp-usb-bridge
bt_name = a2dp-usb-bridge
volume = 80
alsa_device = default
```

`wifi_ssid` / `wifi_psk` / `hostname` は初回起動時に反映される。
再反映したい場合は `/var/lib/a2dp-usb-bridge/firstboot-done` を消して再起動。

## 操作

| 操作 | Bluetoothモード | ラジオモード |
|---|---|---|
| KEY1 | Bluetoothモードへ | 〃 |
| KEY2 | ラジオモードへ | 〃 |
| KEY3 | 停止（AVRCPで一時停止） | 停止 |
| ジョイスティック上下 | 音量 | 局選択 |
| ジョイスティック左右 | 前/次の曲（AVRCP） | 局選択 |
| ジョイスティック押 | 再生/一時停止（AVRCP） | 一時停止/再開 |

BluetoothはPINなしでペアリングできる（NoInputNoOutput、自動承認）。
スマホから `a2dp-usb-bridge` を選ぶだけ。曲名・アーティスト名は
AVRCPで取得してLCDに表示する。

モードは排他（同時再生はしない）。Pi Zero WはWi-FiとBluetoothで
アンテナを共有しており、USB DACの取り合いも避けるため。

## 収録局

- SomaFM: Boot Liquor / Illinois Street Lounge / Groove Salad
- NHKらじる★らじる: R1東京 / R2 / FM東京
  （HLS URLは起動時にNHKの設定XMLから解決するので、URL変更に追従する）
- radiko（東京エリア想定、streamlinkが認証を処理）:
  TBSラジオ / 文化放送 / ニッポン放送 / TOKYO FM / J-WAVE

局の追加・変更は `app/radio.py` の `STATIONS` を編集。

## 仕組み

```
スマホ ──A2DP──────▶ BlueZ ──▶ BlueALSA ──▶ bluealsa-aplay ──┐
                                                              ├─▶ ALSA ─▶ USB DAC ─▶ アンプ
ネットラジオ ──▶ mpv（48kHz固定）────────────────────────────┘

app/main.py … モード管理・ボタン・LCD表示
app/bluetooth.py … ペアリングエージェント、AVRCP（曲名取得・再生制御）
app/radio.py … 局リスト、NHK/radikoのURL解決、mpv制御
```

音声経路にPulseAudio/PipeWireは挟まない（ALSA直結）のでZero Wでも軽い。
オンボード音声は無効化してあり、USB DACがALSAのカード0になる。

## イメージのビルド

GitHub Actions（`.github/workflows/build-image.yml`）が
pi-gen（armhfブランチ）＋Dockerでイメージを作る。
手動実行（workflow_dispatch）か `v*` タグのpushで起動し、
タグの場合はReleaseに `.img.xz` が添付される。

ローカルで作る場合も同じ手順: pi-genをcloneし、`image/config` と
`image/stage-a2dp` を配置、`app/*.py` と `systemd/*.service` を
`stage-a2dp/00-install/files/` 以下にコピーして `./build-docker.sh`。

## 既知の制限

- Pi Zero WはWi-FiとBluetoothがアンテナ共有。ラジオ再生中のBTや
  その逆は不安定になりうるため、モードは排他にしてある。
- Bluetoothコーデックは aptX HD / aptX / SBC。どれを使うかはスマホ側が
  決める（aptX対応のAndroidなら通常 aptX HD、iPhoneなど aptX 非対応の
  機種は SBC）。使われているコーデックは、Androidなら開発者向けオプションの
  「Bluetooth オーディオ コーデック」で確認できる。
  - AAC は非対応（Debian の BlueALSA は AAC ライブラリ fdk-aac なしで
    ビルドされているため。対応するにはソースからのビルドが必要）。
  - LDAC / LHDC / aptX Adaptive は非対応（受信側のデコーダがないため）。
  - USB DAC が 16bit/48kHz なので、aptX HD の 24bit は 16bit に丸められる。
  - aptX HD で音が途切れる場合は、Zero W の Bluetooth（4.1、Wi-Fiと
    アンテナ共有）の帯域が足りていない可能性がある。Androidの開発者向け
    オプションで aptX に切り替えて試せる。
- 出力は48kHz固定（CM108の仕様に合わせたもの）。44.1kHz素材は
  リサンプルされる。
- radikoはIPでエリア判定されるため、東京以外では局構成が変わる/
  聴けない局がある。エリアフリー（有料）には非対応。
- LCDの日本語表示はNoto Sans CJK。長い曲名は切り捨て表示。

## ライセンス

MIT
