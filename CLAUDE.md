# a2dp-usb-bridge

## 変更を実機で試す

`./deploy.sh` でSSH経由で実機に入れて試す（README「変更を実機で試す」）。
再生が止まるので、実行する前に使用中でないかを確かめる。
ブート設定の変更は、そのあと再起動して試す。

イメージを作るのは、リリースするときと、イメージでしか確かめられない
変更（初回起動、`01-run.sh`）のときだけ。

インストールの手順は `image/stage-a2dp/00-install/files/install.sh` に
だけ書く。イメージ作成と `deploy.sh` が同じものを使う。

## イメージのビルドと受け取り

イメージは `v*` タグを push して作り、GitHub Releases から受け取る。
動作確認用のイメージも同じ。`workflow_dispatch` で作って Actions の
Artifacts から受け取る方法は、ダウンロードが遅すぎるので使わない。
