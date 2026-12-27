# HA World

## 設定
- `entities`: ゲームに見せるエンティティ(最大 8 個。並び順がゲーム内の番号になります)
  ```yaml
  - entity_id: light.living_room
    name: Living
  - entity_id: sensor.room_temperature
    name: Temp
  - entity_id: cover.curtain
    name: Curtain
    read_only: false
  ```
  `name` は半角英数記号 8 文字まで(ゲーム画面は日本語を表示できません)。
- `token`: 空欄なら自動生成し、起動時にログへ表示します。自分で決める場合は 16 文字以上。
- `certfile` / `keyfile`: Home Assistant の SSL フォルダーに置いた TLS 証明書と秘密鍵のファイル名。既定値は `fullchain.pem` / `privkey.pem` です。証明書はブリッジを実行する PC で信頼され、接続先ホスト名と一致する必要があります。
- `allow_doors`: false のままなら、扉・ガレージ・門・窓の cover は操作できません。

対応する種類: light, switch, fan, input_boolean, cover, scene, script, binary_sensor, sensor。
鍵(lock)と警報(alarm_control_panel)は扱えません。

## 注意
- ブリッジとの通信は TLS で暗号化されます。ブリッジには必ず証明書名と一致する HTTPS アドレスを指定し、証明書検証を無効にしないでください。ルーターでポートを外部公開しないでください。
- switch や script が扉や鍵を動かす場合、アプリはそれを判別できません。公開するものは自分で確認してください。
