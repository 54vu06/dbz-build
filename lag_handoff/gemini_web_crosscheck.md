# Gemini 網頁版（Google AI Pro）回覆與交叉比對（2026-11-29）

來源：gemini.google.com 對話（API 免費額度用完，改走網頁版）。提示 = lag_handoff/prompt.txt。

## Gemini 回覆重點
- Q1：Bitmap.blt/draw_text 為原版固定開銷；kad56_all_members、組合技表擴張、啟動初始化為加強版新增。缺：去除診斷包裝的裸跑幀時間、get_scombo_flag 細分、Graphics.update 獨立耗時。
- Q2：(1) kad56_all_members 改用 arr.hash 簽章＋反查表；(2) chk_scombo_flag 內 18 次排除技能檢查改常數陣列迴圈；(3) output_tec_help 同技能快取。
- Q3：80–90ms 尖峰推測為 Overlay/DWM/hn_rg_bitmap.dll；建議實驗 A（QPC 分段計時）、B（關常駐程式＋高效能電源）、C（全螢幕 vs 視窗）、D（停用自訂 DLL）。
- Q4：指出 v358==1 時淺拷貝的風險、scombo_rows70 快取鍵 tbl.hash 為 O(N)（建議改版本號）、kad28_card_ok? 提前返回的延遲初始化差異。
- Q5：不建議全程 GC.disable；建議事件幀內暫停＋轉場 GC.start＋三道守門。

## 交叉比對結論（我的判斷）
- 不採用 Q2 的三項程式碼：(1) 以 arr.hash 比對會有雜湊碰撞而與原版 == 比較不等價，且以 Hash 反查取代 Array#index 在隊伍有重複角色時取到最後一個索引，與原版取第一個不同；實機紀錄顯示 kad56_all_members 的成本在 chk_scombo_flag_num 呼叫（約 2ms/次），不在鍵值配置或 index。(2)(3) 未附可證明等價的完整整合，收益無數據支持。
- Q4-1 為推測：實際程式碼對共享表只改最外層，沙盒 36018 例差異 0；未見內層改寫路徑。
- Q4-2 事實面正確（Ruby 1.8 的 Array#hash 依內容逐元素計算），但「省 10–25ms」沒有數據支持；改版本號鍵需所有寫表處都遞增，漏一處會讀到過期快取，風險高於收益。
- Q3 的實驗 B/C 成本最低、可區分外部因素與遊戲程式，值得先做；「5 個 vsync 週期」是推測。
- Q5 方向合理。實機紀錄 nogc=true 時物件數累積到約 2150 萬，全程 GC.disable 風險確實存在；GC 開啟時閒置幀平均 6.3ms、最大中位數 41ms，GC 對平均幀時間影響小。
- Gemini 引用「RGSS2 官方說明」描述 GDI/FreeType 實作，我無法查證，不採信。
- 最新 kad_perf_log.txt 沒有 s70i 的實測；s70i 仍須實機驗證。
