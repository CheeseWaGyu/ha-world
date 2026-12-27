# HA World

A small Mario-style world, running on a real NES game inside FCEUX, where blocks, pipes and coins control Home Assistant.
The ROM is not modified: the program is loaded into RAM through a known arbitrary code execution glitch in Super Mario Bros.

Game (FCEUX + Lua) ⇄ files ⇄ `client/bridge.py` ⇄ HTTPS + token ⇄ HA World app ⇄ Home Assistant

## 必要なもの
- Home Assistant OS
- FCEUX 2.8.1(確認したのは macOS 版)と、自分で用意した Super Mario Bros. (World) の ROM
- Python 3.8 以上
- `nice-pipes.lua`(このリポジトリには含まれません)

## 1. アプリを入れる
1. 設定 → アプリ → アプリをインストール → 右上メニュー → リポジトリ
2. このリポジトリの URL を追加し、**HA World** をインストールする。
3. Home Assistant の SSL フォルダーに証明書 (`fullchain.pem`) と秘密鍵 (`privkey.pem`) を用意する。
4. 設定タブでエンティティを登録して起動する([書き方](ha_world/DOCS.md))。
5. ログに出るトークンを控える。

## 2. 中継プログラム
    python3 client/bridge.py      # Windows: py client\bridge.py
証明書の名前と一致する HTTPS アドレス(通常 `https://homeassistant.local:8765`)とトークンを入力します。クライアントは証明書を検証します。`--setup` でやり直せます。

## 3. ゲーム
1. `nice-pipes.lua` を `client/` か、ホームの `ha-world/` に置く。
2. FCEUX で RAM Init → Fill $00 にして ROM を開き、`client/ha-world.lua` を Start。約1分で始まります。

矢印: 移動 / A: ジャンプ / B: ダッシュ / 下: 足元のブロックを使う / Select: 配置モード(B で種類、A で置く・取る)

## 開発
`src/world.s` を編集して `python3 src/build.py`(cc65 が必要)。

## クレジット
The glitch setup and first loader are Mikola Lysenko's (ratnes), as used in NICE PIPES. Not affiliated with Nintendo.
