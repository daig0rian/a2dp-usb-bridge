# a2dp-usb-bridge

Raspberry Pi Zero W を、**Bluetooth A2DPシンク → USBオーディオ出力**の
ブリッジにするプロジェクト（おまけでネットラジオも聴ける）。
SDカードイメージを書いて電源を入れればそのまま使える。

想定する出力先は、USB入力（CM108、16bit/48kHz）を持つアンプなど、
USBオーディオデバイス全般。

## 特徴

### 書いて挿すだけで使える
SDカードにイメージを書き、設定ファイルにWi-Fiを書いて電源を入れれば使えます。
パソコンからの設定作業はいりません。スマホからは Bluetooth で
`a2dp-usb-bridge` を選ぶだけでつながります。

### 小さな Pi Zero W 1台で動く
Bluetoothの受信、ネットラジオ、画面表示を、すべて Zero W だけで動かします。
余計なソフトを挟まない軽い作りにして、いつも画面より音の処理を優先させて
いるので、非力な Zero W でも音が途切れにくくなっています。

### 音とぴったり合って動くスペアナ
画面のバーは、スピーカーから今まさに出ている音に合わせて動きます。
一般的なやり方だと表示が音より少し先に動いてしまいますが、
このプロジェクトではそのずれを補正しています。

### 音を止めない作り
画面の処理に問題が起きても音は止まりません。Bluetoothのつながり方が変わって
音が止まったときは自動でつなぎ直し、曲の続きから鳴らします。ラジオが
切れたときも、別の配信サーバーで自動でつなぎ直します。USB DACを後から
挿しても認識します。

### 安全面への配慮
SSHは初期状態で無効です。Wi-Fiやログインのパスワードは、設定に反映したあと
SDカードから自動で消えます。Bluetoothは音楽の再生と操作だけを受け付けます。

### ケースも自分で作れる
3Dプリント用のケースの設計データ一式が入っています（→ [ケース](#ケース)）。
寸法は数値を変えるだけで調整できます。

### 世界のネットラジオが聴ける
SomaFM（広告なしのネットラジオ）の全チャンネル、50局ほどをボタンひとつで
切り替えて聴けます。新しい局が増えても自動で並びます（→ [収録局](#収録局)）。

詳しい仕組みは[仕組み](#仕組み)、できないことは[既知の制限](#既知の制限)を
見てください。

## ハードウェア

- Raspberry Pi Zero W
- WaveShare 1.3inch 240×240 IPS LCD HAT（ST7789V、SPI、ジョイスティック＋キー3個）
- USBオーディオデバイス（micro USB OTGケーブルで接続。Pi Zero Wの
  データ用micro USBポート側に挿すこと。電源用ポートではない）
- ケース（任意）: 3Dプリント用の専用ケースがある（→ [ケース](#ケース)）

ピン割り当て（HAT標準）:

| 機能 | GPIO |
|---|---|
| LCD SCLK / MOSI / CS | 11 / 10 / 8 |
| LCD DC / RST / BL | 25 / 27 / 24 |
| ジョイスティック 上/下/左/右/押 | 6 / 19 / 5 / 26 / 13 |
| KEY1 / KEY2 / KEY3 | 21 / 20 / 16 |

## ケース

![ケースの組み立て図](case/images/assembly.png)

Pi Zero W と LCD HAT をまとめて収める3Dプリント用のケースを `case/` に
置いてある（OpenSCAD で設計。寸法はパラメータで変えられる）。

- オーディオ機器のように、正面に液晶とボタン、背面にケーブルが来る形
  （幅 70 × 奥行き 47.6 × 高さ 39.5 mm）。Pi Zero に 2×20 のオスＬ型
  ピンヘッダ（秋月電子 PH-2x20RG）を付けて HAT を直角に挿し、HAT を前面に立て、Pi をその後ろに
  寝かせる。HAT の向きは重ねて挿したときと同じなので、表示もボタンも
  そのまま使える。
- トレイ（底と背面）とカバー（前面・天面・左右）の2分割。HAT は前面
  パネルの裏の柱に内側から小ねじ4本で留めるので、ボタンを押す力は
  前面パネルが受ける。Pi はトレイに小ねじ4本で留め、トレイごと後ろから
  差し込むと Pi が HAT に挿さる。トレイは背面から皿ねじ4本で留める
  （ねじはどれも 2 mm × 8 mm の木ねじ）。底には市販のゴム足を貼る。
- 前面に液晶窓、ジョイスティックとキー3個のボタン。背面に micro USB
  2つ（USB DAC 用と電源用）、右側面に microSD のスロット。mini-HDMI は
  閉じてある（パラメータで開けられる）。
- 印刷するのはトレイ、カバー、キー×3、ジョイスティックキャップ、
  ねじのスペーサー×8（ほかに位置確認用のフィットテスト板と、
  はめ合いやねじの下穴を合わせるためのテスト片）。STL は `case/stl/` に印刷する向きで置いてあり、サポートは不要。
- Prusa MINI（Input Shaper、0.4 mm ノズル、0.20mm SPEED）で PLA なら
  1台分で約2時間5分・約35 g。室内なら PLA、車内など暑くなる場所なら PETG。
- Ｌ型ヘッダで HAT がどこに来るかは、ヘッダの図面と推定値からの計算。
  ヘッダを付けて HAT を挿したら
  ノギスで2か所測って値を合わせ、まずフィットテスト板（15分）で位置を
  確かめること。

印刷設定、組み立て手順、合わないときの調整、寸法の出典は
[case/README.md](case/README.md) にまとめてある。

## イメージの書き方

1. GitHub Releases（またはActionsのArtifacts）から
   `*-a2dp-usb-bridge.img.xz` をダウンロードする。
2. Raspberry Pi Imager 等でSDカードに書く。
3. 書いたSDカードのbootパーティションにある
   `a2dp-usb-bridge.conf` を編集し、Wi-FiのSSIDとパスワードを入れる。
   SSHを使うなら `password`（または `ssh_authorized_key`）も入れる。
4. Pi Zero Wに挿して電源ON。初回起動でWi-Fiとホスト名が設定される。

### SSH

SSHは**初期状態では無効**。設定ファイルで次のどちらかを設定すると、
その起動から有効になる。

- `password` … ユーザー `pi` のパスワードを変更し、SSHでのパスワード
  ログインを許可する。
- `ssh_authorized_key` … 公開鍵を登録する。パスワードを変えていない
  場合は鍵でのログインだけを許可する（初期パスワード `raspberry` では
  SSHに入れない）。

どちらも設定しなければSSHは無効のまま（本体はSSHなしでも使える）。

### 設定ファイル（bootパーティションの a2dp-usb-bridge.conf）

```ini
[a2dp]
wifi_ssid = your-ssid
wifi_psk = your-password
password = login-password
ssh_authorized_key = ssh-ed25519 AAAA... you@pc
hostname = a2dp-usb-bridge
bt_name = a2dp-usb-bridge
volume = 80
alsa_device = default
```

- `wifi_ssid` / `wifi_psk` / `hostname` は初回起動時に反映される。
  Wi-Fiを変えたいときは `wifi_ssid` と `wifi_psk` を書き直して再起動すれば
  再設定される（パスワードなしのWi-Fiの場合は
  `/var/lib/a2dp-usb-bridge/firstboot-done` を消して再起動）。
- `password` / `ssh_authorized_key` は起動のたびに確認して反映する。
- **`wifi_psk` と `password` は、反映したあと設定ファイルから自動で消える**
  （SDカードに平文で残さないため）。Wi-Fiのパスワードは
  NetworkManager が root だけが読める場所に保存している。
- Windowsのメモ帳で編集した改行（CRLF）でも読める。

## 操作

| 操作 | Bluetoothモード | ラジオモード |
|---|---|---|
| KEY1 | Bluetoothモードへ | 〃 |
| KEY2 | ラジオモードへ（スマホ側はAVRCPで一時停止） | 〃 |
| KEY3 | 停止（AVRCPで一時停止） | 停止 |
| ジョイスティック上下 | 音量（長押しで連続） | 音量（長押しで連続） |
| ジョイスティック左右 | 前/次の曲（AVRCP） | 前/次の局 |
| ジョイスティック押 | 再生/一時停止（AVRCP） | 一時停止/再開 |

BluetoothはPINなしでペアリングできる（NoInputNoOutput、自動承認）。
スマホから `a2dp-usb-bridge` を選ぶだけ。受け付けるのは音声関係の
サービス（A2DP / AVRCP）だけで、それ以外の接続要求は拒否する。
近くにいれば誰でもペアリングして音を流せる点は、一般的なBluetooth
スピーカーと同じ。曲名・アーティスト名は
AVRCPで取得してLCDに表示する。

モードは排他（同時再生はしない）。Pi Zero WはWi-FiとBluetoothで
アンテナを共有しており、USB DACの取り合いも避けるため。

### 画面

90年代の音楽プレーヤー風の画面に、再生中の音のスペクトラムアナライザーを
表示する。

- 上段: 再生状態と経過時間。右側はラジオならビットレートとサンプリング
  周波数、Bluetoothなら接続中の機器名。接続中・再接続待ちなどの状態も
  ここに出る。
- 中段: スペクトラムアナライザー。音量設定に関係なく、音に合わせて動く。
- 下段: 局名、または「アーティスト - 曲名」。長いときは横に流れる。
  音量を変えた直後は音量を表示する。
- いちばん下: 音量、いまのモード（BT / RADIO）、操作ボタン。
  ジョイスティックやKEY3を押すと、対応するボタンが画面でも押される。

## 収録局

[SomaFM](https://somafm.com/)（サンフランシスコの広告なしのネットラジオ）の
全チャンネル（2026年12月時点で51局）。起動時に SomaFM から最新の
チャンネル一覧を取ってくるので、新しい局や季節限定の局も自動で並ぶ。
一覧が取れないときは `app/radio.py` の `STATIONS` にある一覧を使う。

音は 128kbps の MP3。つながらないときは、次の配信サーバーに切り替えて
つなぎ直す。

## 仕組み

```
スマホ ──A2DP──────▶ BlueZ ──▶ BlueALSA ──▶ bluealsa-aplay ──┐
                                                              ├─▶ ALSA ─▶ USB DAC ─▶ アンプ
ネットラジオ ──▶ mpv（48kHz固定）────────────────────────────┘    │
                                                                   └─▶ スペクトラムアナライザー

app/main.py … モード管理・ボタン
app/ui.py … 画面の描画
app/spectrum.py … スペクトラムアナライザーの計算
app/lcd.py … LCDへの転送
alsa/pcm_a2dptap.c … 再生中の音を表示用に控えるALSAプラグイン（音はそのまま通す）
app/bluetooth.py … ペアリングエージェント、AVRCP（曲名取得・再生制御）
app/radio.py … 局リスト（SomaFMから取得）、mpv制御
```

音声経路にPulseAudio/PipeWireは挟まない（ALSA直結）のでZero Wでも軽い。
オンボード音声は無効化してあり、USB DACがALSAのカード0になる。

## 変更を実機で試す

イメージを作り直さなくても、動いている実機にSSHで変更を入れられる。
先に[SSH](#ssh)を有効にしておく。

```sh
./deploy.sh                    # 既定の送り先: pi@a2dp-usb-bridge.local
./deploy.sh pi@192.168.1.20    # 送り先を指定する場合
```

手元のファイルを（コミット前の変更も含めて）送り、変わったものだけを
入れ替えて、関係するサービスを再起動する。再生は止まる。
WindowsではGit Bashで実行する。

実行のたびに `pi` のパスワードを聞かれる。省くには、実機で一度だけ
次を実行する。`pi` でログインできる人は誰でも管理者の操作が
できるようになるので、開発に使う機器だけにする。

```sh
echo 'pi ALL=(ALL) NOPASSWD: ALL' | sudo tee /etc/sudoers.d/a2dp-dev
```

元に戻すときは `sudo rm /etc/sudoers.d/a2dp-dev`。

## イメージのビルド

GitHub Actions（`.github/workflows/build-image.yml`）が
pi-gen（32bit版の `master` ブランチ）＋Dockerでイメージを作る。
手動実行（workflow_dispatch）か `v*` タグのpushで起動し、
タグの場合はReleaseに `.img.xz` が添付される。

ローカルで作る場合も同じ手順: pi-genをcloneし、`image/config` と
`image/stage-a2dp` を配置、`app/*.py`、`alsa/*.c`、`systemd/*.service` を
`stage-a2dp/00-install/files/` 以下の同じ名前のフォルダーにコピーして
`./build-docker.sh`。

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
  - 接続したままコーデックを切り替えると、音が20秒ほど止まることがある。
    自動でつなぎ直し、再生中だった曲は続きから鳴る。
- 出力は48kHz固定（CM108の仕様に合わせたもの）。44.1kHz素材は
  リサンプルされる。
- LCDの文字は GNU Unifont。絵文字は表示できない。
- `alsa_device` を `default` 以外にすると、ラジオではスペクトラム
  アナライザーが動かない（音は出る）。

## ライセンス

MIT
