# a2dp-usb-bridge

## イメージのビルドと受け取り

イメージは `v*` タグを push して作り、GitHub Releases から受け取る。
動作確認用のイメージも同じ。`workflow_dispatch` で作って Actions の
Artifacts から受け取る方法は、ダウンロードが遅すぎるので使わない。
