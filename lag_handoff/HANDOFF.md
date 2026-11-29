# 七龍珠Z加強版 戰鬥選單卡頓（lag）交接

- 問題：必殺技選單／輔助卡片選單游標移動比原版卡。腳本 = Data/Scripts.rvdata 的 KAD_ENH 區段（第 171 區段，id 5075377）。
- 檔案：k70.rb（第 70 次修改，含效能優化）、171_70.rb（完整 KAD_ENH 原始碼）、build70.sh（建置）、
  Scripts_s70i.rvdata（最新建置，尚未實機測）、Scripts_s70i_diag5.rvdata（s70i＋輕量診斷）、diag4.rb／diag5.rb、real_perf_log.txt（實機幀時間紀錄）。
- 實機重點：閒置幀 4–5ms；事件幀（游標移動／確認）25–90ms；隨機 80–90ms 尖峰在 GC.disable 下仍存在（非 GC）；
  GC.start 約 65–75ms；原版腳本無法搭配加強版資料檔作基準線（直接出錯）。
- 使用者目前安裝的是 s70g（第四版，已實機量測過）；s70i 只通過沙盒等價測試。
- gemini/prompt.txt 為送給 Gemini 的完整提問；回覆會由 workflow 寫入 gemini/answer.txt。
