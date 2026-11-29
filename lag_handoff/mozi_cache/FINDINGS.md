# 必殺技選單（ws=6）卡頓：實機逐方法計時結果（2026-11-30）

環境：實機（使用者電腦），s70i + diag8（只包 Scene_Db_Battle 的 output_* 與 Bitmap#blt/draw_text），Save3、隊伍 9 人、scombo=3126。
方法：timeGetTime（timeBeginPeriod(1)），每次游標移動的單格（>25ms）記錄各方法耗時。

## 對照（每次游標移動的單格時間，毫秒）
| 版本 | 單格總時間（中位數） | output_mozi | output_status | output_technique |
|---|---|---|---|---|
| s70i（未改） | 約 55 | 17 | 17 | 33–34 |
| s70i + output_mozi 結果快取（本資料夾） | 約 42 | 1–5 | 16 | 17–28 |

## 原因
- output_mozi（Share 區段 10）每次呼叫都重新 Bitmap.new，逐字用 draw_text／blt 合成；必殺技選單每格約 15 次呼叫，其中中文字走 draw_text（每字約 0.24ms），合計約 17ms。
- 逐字的 case 判斷（約 300 個 when）幾乎不花時間（先做過記憶化實測，output_mozi 仍為 17ms，已排除）。
- get_tec_scombo／output_tec_help：第一次進入某招式時 10–30ms，之後 1–10ms（快取已生效）。
- output_status 每格約 16ms，是原版設計（chkkeypush 時一律重畫狀態窗），尚未處理。

## 修改（只動區段 10 的 output_mozi，結果與原版逐像素相同）
以 (字串, Font.default_name/size/bold/italic) 為鍵，快取合成好的字圖，命中時回傳 clone（因為呼叫端會對 $tec_mozi 做 change_tone，不能共用同一張）。上限 400 筆，超過就全部 dispose 重來。
build_mozi_cache.rb 由 s70i 的 Scripts.rvdata 產生；Scripts_s70i_moziC.rvdata 是不含診斷的成品（s70i + 快取）。
