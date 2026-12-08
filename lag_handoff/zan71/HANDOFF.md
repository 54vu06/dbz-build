# 交接清單：FC七龍珠Z1+2+3+外傳 加強版（RPG Maker VX／RGSS2）

更新日期：2026-12-08　｜　上一輪工作階段：https://claude.ai/code/session_01PTKUZmQLQESiq69R5hKX2c

## 0. 給接手者的規則（使用者長期偏好）
- 一律使用台灣正體中文回覆，不要情緒價值；所有主張需有官方／學術／正式來源支持。
- 有需要使用者決定的事項：先問，等全部決定後才產生檔案。
- 長時間作業中途不要發進度報告；有結果或需要他決定時才回報。
- 需要操作他的電腦（實機測試）就直接操作，他不會跟你搶。
- 只產「熟練度0」版的 Scripts（第64次起）；更新檔只放有變動的檔案（通常只有 `Data\Scripts.rvdata`）。
- 可自行找 Gemini 協作（他已在 Claude 內建瀏覽器登入）。
- 實機操作時不要反覆重開同樣的視窗／軟體，沿用已開的。
- 不要出現選單、字幕、圖形、顏色異常、破圖、當機。

## 1. 專案概況
- 遊戲：`D:\Desktop\Claude專用\[FC七龍珠Z1+2+3+外傳]同人_Ver1.072_AchLee繁化魔改超級撒旦版\`
- 修改方式：在 `Data\Scripts.rvdata` 的 KAD_ENH 區段（section id 5075377，約 84 萬字元、約 70 層 alias_method）尾端附加補丁。
- 倉庫：`54vu06/dbz-build`（main），本地 `/home/claude/dbz-build`
  - `lag_handoff/mozi_cache/`：必殺技選單卡頓修正（`output_mozi` 結果快取）。含 `build_mozi_cache.rb`、`diag8a.rb`（診斷，記錄 >25ms 影格）、`Scripts_s70i_moziC.rvdata`（目前的基底）、`FINDINGS.md`。
  - `lag_handoff/zan71/`：第七十一次補丁。`k71.rb`（補丁本體）、`build71.rb`（組裝）、本檔。
- 組裝指令：`ruby build71.rb OUT.rvdata ADD.rb`（讀基底 `Scripts_s70i_moziC.rvdata`，把 ADD.rb 附加到 section 171 後輸出）。
  - 正式版：`ruby build71.rb Scripts.rvdata k71.rb`
  - 診斷版：`cat diag8a.rb k71.rb > x.rb && ruby build71.rb Scripts_diag.rvdata x.rb`

## 2. 已完成（最新交付：12/01）
1. 必殺技選單卡頓修正（`output_mozi` 快取，key 為 `[tbl.size, tbl.hash]`）。已交付、使用者測試無問題。
2. 第七十一次：
   - 新增組合技 911「雙重殘像拳(琪琪＆龜仙人)」＝琪琪殘像拳(109)＋龜仙人殘像拳(225)，敵方全體，開局解鎖，撒旦可頂替。演出沿用 749（克林＆龜仙人），把克林位置畫成琪琪（標籤 921→759，`zan71_enter/leave` 換 `$partyc`、`swap_pic`）。
   - 744「不可能躲開噠！」回到原版（只剩 104＋225 一列）：`ZAN70_ROWS.reject!` 移除第七十次加的 744 列。
   - 749 的「克林＋琪琪」列（第七十次加的）也移除，讓琪琪選殘像拳時組合技欄只出現 911。
   - 交付檔：`/mnt/user-data/outputs/update71/Data/Scripts.rvdata`（md5 `2fb5ad7750f35c25b454e0249e8ef5c8`）。
3. 實機驗證（12/01）：
   - 琪琪選殘像拳 → 組合技欄只有「雙重殘像拳(琪琪＆龜仙人)」。
   - 琪琪選超級氣功爆彈 → 仍有「不可能躲開噠！」。
   - 龜仙人選殘像拳 → 欄內列出 744／911／749。
   - 撒旦頂替：龜仙人決定殘像拳，撒旦選「殘像拳(琪琪)」→ 欄內出現 911，確定後顯示「將發動」，戰鬥正常結束、無錯誤。
   - 選招式卡頓 A/B：新舊版無差異。

## 3. 未完成／未驗證
- [ ] 撒旦頂替 911 時，戰鬥「演出畫面」沒有親眼確認（只確認到「將發動」與戰鬥正常結束）。
- [ ] 其他劇情階段（Z1、Z2、Z3、ZG、時之間）未逐一實機跑，目前只有程式層推演。
- [ ] 使用者尚未回報最新交付檔（update71）的結果。
- [ ] （既有、非本次要求）`kad56_all_members` / `chk_scombo_flag_num` 在多人已決定時約 0.1 秒停頓，A/B 證實是原本就有；狀態視窗重繪、ws=1/3 量測、偶發尖峰、F12 視窗消失也都是既有現象。若使用者要求再處理，先用 diag8a 重新量測。

## 4. 技術備忘
- 組合技表 `$scombo_*`（原 3126 列，加撒旦列後約 3131）；新組合技機制：`NEW57_COMBOS[no]=[名稱,[成員],[招式],[flags],nil]`、`COMBO_TW`、`MENU_SKILL_TW`、`LEVEL_IDS`；`add_new57_rows` 以樣板列(878)複製；招式記錄 `install57` 由樣板 878 建立（scope=2 全體）。出招標籤＝組合技編號＋10（911→921）。
- 撒旦頂替：`@satan_combo_rows[[no, members]]=被替換成員`；撒旦招式清單同名取傷害高者，殘像拳顯示為「殘像拳(琪琪)」（=109）。
- 招式：103 氣功爆彈、104 超級氣功爆彈、109 琪琪殘像拳（225 的複製）、225 龜仙人殘像拳、289 撒旦殘像拳；成員 10 琪琪、24 龜仙人、6 克林、31 撒旦。
- 戰鬥選單操作：戰鬥→手動→（游標在第一個未決定的角色）→Enter 選卡→Enter 進招式清單；決定後游標自動跳下一位；Esc 多次可重置本回合所有決定。「自動／戰鬥」選單在最左下。
- 組合技觸發後 `input_loop_run` 會等按鍵，日誌中的長 `update` 時間只是等待，不是卡頓。

## 5. 實機操作（Windows，經 computer-use）注意事項
- Game.exe 需要自己的 request_access；視窗關閉鈕約在 (898,259)。
- 快速連按 `computer_key` 會漏，改用 `computer_hold_key`（0.12–0.15 秒）；長清單用 `computer_batch` 連續下鍵後再 zoom。
- 測試前把 `Data\Scripts.rvdata` 換成診斷／待測版，測完用 `device_commit_files` 還原原版（`Scripts_orig_restore_c1.rvdata`，md5 `4fa78f08a5e90f731f11278a82817f65`）；`device_commit_files` 的輸出檔名每次要唯一。
- 存檔：Save2＝悟空／比克／琪琪／龜仙人／撒旦，適合測組合技；走地圖移動後會遇敵。

## 6. 建議接手順序
1. 向使用者確認 update71 的實測結果（若他已回報，依回報處理）。
2. 若他要求：補測撒旦頂替 911 的演出畫面，並抽跑其他劇情階段；有問題時用診斷版（diag8a）查。
3. 任何新變更都沿用 `k71.rb` 之後再加新補丁檔（第七十二次…），保持「只動 Scripts.rvdata、只產熟練度0版」。
4. 每次交付：commit 到倉庫（訊息尾端加 Co-Authored-By 與 Claude-Session 兩行）、把更新檔放 `/mnt/user-data/outputs/update<NN>/Data/Scripts.rvdata` 並送出。
