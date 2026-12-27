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
- `allow_doors`: false のままなら、扉・ガレージ・門・窓の cover は操作できません。

対応する種類: light, switch, fan, input_boolean, cover, scene, script, binary_sensor, sensor。
鍵(lock)と警報(alarm_control_panel)は扱えません。

## 注意
- 通信は暗号化していない HTTP です。家の LAN 内だけで使い、ルーターでポートを外部公開しないでください。
- switch や script が扉や鍵を動かす場合、アプリはそれを判別できません。公開するものは自分で確認してください。
