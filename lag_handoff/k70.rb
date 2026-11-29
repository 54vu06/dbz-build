
#==============================================================================
# ■ 第七十次：琪琪新增必殺技「殘像拳」(109)，並加入使用殘像拳的組合技（使用者 11/27 指定）
#   ・琪琪「殘像拳」：複製龜仙人「殘像拳」(225)，KI 0、基礎傷害 20、敵方全體攻擊，演出同龜仙人（用琪琪的圖）。
#     開局全解鎖（學會、熟練度），撒旦不另學（撒旦已有自己的「殘像拳」289，可頂替任何殘像拳的位置）。
#   ・組合技：
#     749「雙重殘像拳(克林＆龜仙人)」新增「克林＋琪琪(殘像拳)」列（琪琪取代龜仙人的位置，演出用琪琪的圖）。
#     744「避けられるハズだべ！(琪琪＆龜仙人)」新增「琪琪(殘像拳)＋龜仙人(殘像拳)」列（演出與名稱同 744）。
#     撒旦頂替的列由撒旦頂替機制自動產生。基礎值＝各成員實際所出必殺技的基礎傷害總和（同第五十三次）。
#==============================================================================
module KAD_ENH
  ZAN70_CHICHI = 10
  ZAN70_SKILL = 109
  ZAN70_SRC = 225
  ZAN70_LABEL = 119            # 琪琪殘像拳的出招標籤（技能編號 + 10）
  ZAN70_BASE_LABEL = 235       # 龜仙人殘像拳的出招標籤
  ZAN70_KAME = 24
  # 新增列：[組合技編號, 成員, 各成員招式]
  ZAN70_ROWS = [
    [749, [6, ZAN70_CHICHI], [63, ZAN70_SKILL]],
    [744, [ZAN70_CHICHI, ZAN70_KAME], [ZAN70_SKILL, ZAN70_SRC]]
  ]

  NEW57_SKILLS[ZAN70_SKILL] = [ZAN70_CHICHI, ZAN70_SRC, "殘像拳", 0, 20, [27]]
  MENU_SKILL_TW[ZAN70_SKILL] = "殘像拳"
  NEW57_GRANT[ZAN70_CHICHI] = ((NEW57_GRANT[ZAN70_CHICHI] || []) + [ZAN70_SKILL]).uniq
  GRANT_SKILLS[ZAN70_CHICHI] = (GRANT_SKILLS[ZAN70_CHICHI] || []) + [ZAN70_SKILL] unless (GRANT_SKILLS[ZAN70_CHICHI] || []).include?(ZAN70_SKILL)
  LEVEL_IDS.push(ZAN70_SKILL) unless LEVEL_IDS.include?(ZAN70_SKILL)
  NEW57_ANIM_SID[ZAN70_SKILL] = ZAN70_SRC
  ALL52_LABELS[ZAN70_LABEL] = true
  ALL_SCOPE54.push(ZAN70_SKILL) unless ALL_SCOPE54.include?(ZAN70_SKILL)

  class << self
    attr_accessor :zan70_pic

    # 組合技列：加在原表之後、撒旦列之前（可重複呼叫，已有的不重加）
    def add_zan70_rows
      return unless $scombo_no.is_a?(Array) and $scombo_cha.is_a?(Array) and $scombo_count.is_a?(Integer)
      added = 0
      ZAN70_ROWS.each do |no, mem, tec|
        x = nil
        have = false
        for i in 0..$scombo_count
          next unless $scombo_no[i].to_i == no
          have = true if $scombo_cha[i].is_a?(Array) and $scombo_cha[i].map { |v| v.to_i } == mem and
                         $scombo_flag_tec[i].is_a?(Array) and $scombo_flag_tec[i].map { |v| v.to_i } == tec
          x = i if x == nil and $scombo_cha[i].is_a?(Array) and !$scombo_cha[i].include?(SATAN)
        end
        next if have or x == nil
        n = mem.size
        $scombo_count += 1
        i = $scombo_count
        $scombo_no[i] = no
        $scombo_get_flag[i] = $scombo_get_flag[x]
        $scombo_new_flag[i] = $scombo_new_flag[x]
        $scombo_cha_count[i] = n
        $scombo_cha[i] = mem.dup
        $scombo_flag_tec[i] = tec.dup
        $scombo_skill_level_num[i] = Array.new(n, 0)
        $scombo_card_attack_num[i] = Array.new(n, 0)
        $scombo_card_gard_num[i] = Array.new(n, 0)
        $scombo_chk_flag[i] = $scombo_chk_flag[x]
        $scombo_chk_flag_no[i] = $scombo_chk_flag_no[x]
        $scombo_chk_flag_process[i] = $scombo_chk_flag_process[x]
        $scombo_chk_flag_value[i] = $scombo_chk_flag_value[x]
        $scombo_chk_flag_ssaiya[i] = $scombo_chk_flag_ssaiya[x] if $scombo_chk_flag_ssaiya.is_a?(Array)
        $scombo_chk_flag_ssaiya_cha[i] = $scombo_chk_flag_ssaiya_cha[x] if $scombo_chk_flag_ssaiya_cha.is_a?(Array)
        $scombo_chk_flag_ssaiya_put[i] = $scombo_chk_flag_ssaiya_put[x] if $scombo_chk_flag_ssaiya_put.is_a?(Array)
        $scombo_chk_flag_oozaru_put[i] = $scombo_chk_flag_oozaru_put[x]
        $scombo_chk_scenario_progress[i] = $scombo_chk_scenario_progress[x]
        $scombo_renban << i if $scombo_renban.is_a?(Array)
        added += 1
      end
      $scombo_renban = (0..($scombo_count + 1)).to_a if added > 0 and $scombo_renban.is_a?(Array)
      log("第七十次殘像拳組合技列已加入 " + added.to_s + " 列") if added > 0
    rescue StandardError => e
      log("第七十次殘像拳組合技列加入失敗 " + e.message.to_s) rescue nil
    end

    alias_method :kad_enh_add_satan_combos70, :add_satan_combos unless method_defined?(:kad_enh_add_satan_combos70)
    def add_satan_combos
      begin
        install57
        add_new57_rows
        add_zan70_rows
      rescue StandardError
      end
      kad_enh_add_satan_combos70
    end

    # 琪琪「殘像拳」出招：演出走龜仙人殘像拳的流程
    alias_method :kad_enh_chain_label70, :chain_label unless method_defined?(:kad_enh_chain_label70)
    def chain_label(scene, label)
      label = ZAN70_BASE_LABEL if label == ZAN70_LABEL and scene.instance_variable_get(:@kad_chain) == nil
      kad_enh_chain_label70(scene, label)
    end

    # 雙重殘像拳(749)的「克林＋琪琪」列：琪琪取代龜仙人的位置（演出把琪琪當成龜仙人，圖改畫琪琪）
    def zan70_combo_swap(scene)
      return nil unless scene.instance_variable_get(:@scombo_flag) == true
      return nil unless $partyc.is_a?(Array) and $cha_set_action.is_a?(Array)
      mem = $tmp_btl_ani_scombo_cha
      return nil unless mem.is_a?(Array) and mem.include?(ZAN70_CHICHI) and !mem.include?(ZAN70_KAME)
      no = $cha_set_action[scene.instance_variable_get(:@chanum).to_i].to_i - 10
      return nil unless no == 749
      i = $partyc.index(ZAN70_CHICHI)
      return nil if i == nil
      i
    rescue StandardError
      nil
    end
  end
end

module Share
  alias_method :kad_enh_scbn_zan70, :set_battle_character_name unless method_defined?(:kad_enh_scbn_zan70) or private_method_defined?(:kad_enh_scbn_zan70)
  def set_battle_character_name(cha_no, pic_mode = 0)
    sp = KAD_ENH.zan70_pic
    cha_no = sp[cha_no] if sp.is_a?(Hash) and sp[cha_no] != nil
    kad_enh_scbn_zan70(cha_no, pic_mode)
  end
end

class Scene_Db_Battle_Anime
  alias_method :kad_enh_anime_pattern_zan70, :anime_pattern unless method_defined?(:kad_enh_anime_pattern_zan70) or private_method_defined?(:kad_enh_anime_pattern_zan70)
  def anime_pattern(n, *args)
    lab_i = nil
    lab_old = nil
    pc_i = nil
    pc_j = nil
    keep_pic = KAD_ENH.zan70_pic
    begin
      # 單獨出招：出招標籤暫時換成龜仙人殘像拳，讓演出內以標籤判斷的部分（全體攻擊簡短版等）照龜仙人處理
      if @attackcourse == 0 and $cha_set_action.is_a?(Array)
        ci = @chanum.to_i
        if $cha_set_action[ci] == KAD_ENH::ZAN70_LABEL
          lab_i = ci
          lab_old = $cha_set_action[ci]
          $cha_set_action[ci] = KAD_ENH::ZAN70_BASE_LABEL
        end
      end
      i = KAD_ENH.zan70_combo_swap(self)
      if i != nil
        pc_i = i
        pc_j = $partyc.index(KAD_ENH::ZAN70_KAME)
        $partyc[i] = KAD_ENH::ZAN70_KAME
        $partyc[pc_j] = KAD_ENH::ZAN70_CHICHI if pc_j != nil
        KAD_ENH.zan70_pic = {KAD_ENH::ZAN70_KAME => KAD_ENH::ZAN70_CHICHI}
      end
    rescue StandardError
    end
    begin
      return kad_enh_anime_pattern_zan70(n, *args)
    ensure
      $cha_set_action[lab_i] = lab_old if lab_i != nil
      if pc_i != nil
        $partyc[pc_i] = KAD_ENH::ZAN70_CHICHI
        $partyc[pc_j] = KAD_ENH::ZAN70_KAME if pc_j != nil
      end
      KAD_ENH.zan70_pic = keep_pic
    end
  end
end

#==============================================================================
# ■ 第七十次（追加）：撒旦也學會琪琪版「殘像拳」(109)
#   撒旦原有的「殘像拳」(289，等同龜仙人那招) 與龜仙人的殘像拳湊不成組合技，
#   所以撒旦再多學一招琪琪版殘像拳（排在琪琪的招式後面，KI 減半、傷害＋10，同其他招式），
#   讓各種殘像拳組合技撒旦都能頂替任何一人。
#==============================================================================
module KAD_ENH
  unless SAT55_LIST.include?(ZAN70_SKILL)
    last = nil
    SAT55_LIST.each_with_index { |x, i| last = i if SAT55_OWNER[x] == ZAN70_CHICHI }
    if last != nil
      SAT55_LIST.insert(last + 1, ZAN70_SKILL)
    else
      SAT55_LIST.push(ZAN70_SKILL)
    end
    SAT55_OWNER[ZAN70_SKILL] = ZAN70_CHICHI
  end
  SAT55_ORDER.clear
  SAT55_LIST.each_with_index { |s, i| SAT55_ORDER[s] = i }
  SAT_PLUS_IDS.replace(SAT55_LIST)
  GRANT_SKILLS[SATAN] = SAT55_LIST.dup
end

#==============================================================================
# ■ 第七十次（效能）：選招選單、組合技判定的卡頓
#   原版「查組合技」（get_tec_scombo、chk_scombo_flag_num）每次都把約 15 張組合技大表（現在每張超過 3000 列）
#   用 Marshal 完整複製一遍，選單每移動一格游標就複製一次，組合技列數增加後越來越卡。
#   原版對這些複製只改最外層（整列換掉），不會改列的內容，所以改成只複製最外層（效果相同、快很多）。
#   只在這幾個方法執行期間、且只對組合技的大表生效，其他地方的 Marshal 不受影響。
#==============================================================================
module KAD_ENH
  class FastStr70 < String
    attr_accessor :obj70
  end

  class << self
    attr_accessor :fastcopy70
    def fastcopy70_target?(obj)
      return false unless obj.is_a?(Array)
      [$scombo_no, $scombo_cha, $scombo_flag_tec, $scombo_get_flag, $scombo_new_flag, $scombo_cha_count,
       $scombo_skill_level_num, $scombo_card_attack_num, $scombo_card_gard_num, $scombo_chk_flag_oozaru_put,
       $scombo_chk_flag_ssaiya, $scombo_chk_flag_ssaiya_cha, $scombo_chk_flag_ssaiya_put, $scombo_renban].each do |a|
        return true if a.equal?(obj)
      end
      false
    rescue StandardError
      false
    end

    def with_fastcopy70
      keep = @fastcopy70
      @fastcopy70 = true
      yield
    ensure
      @fastcopy70 = keep
    end
  end
end

class << Marshal
  if !(method_defined?(:kad_enh_dump70) or private_method_defined?(:kad_enh_dump70))
    alias_method :kad_enh_dump70, :dump
    alias_method :kad_enh_load70, :load
    def dump(obj, *args)
      if KAD_ENH.fastcopy70 and args.empty? and KAD_ENH.fastcopy70_target?(obj)
        s = KAD_ENH::FastStr70.new("")
        s.obj70 = obj
        return s
      end
      kad_enh_dump70(obj, *args)
    end

    def load(src, *args)
      if src.is_a?(KAD_ENH::FastStr70)
        o = src.obj70
        # 平常只有 $scombo_flag_tec 會被就地改寫（整列換成 [0,0]），其餘表格原版只讀取，直接共用省下大量配置；
        # 變數 358 為 1 的分支會改寫更多內容，該情況維持逐一複製。
        v358 = ($game_variables[358] rescue 1)
        return o if v358 != 1 and !o.equal?($scombo_flag_tec) and !o.equal?($scombo_renban)
        return o.dup
      end
      kad_enh_load70(src, *args)
    end
  end
end

class Scene_Db_Battle
  if (method_defined?(:get_tec_scombo) or private_method_defined?(:get_tec_scombo)) and !(method_defined?(:kad_enh_get_tec_scombo70) or private_method_defined?(:kad_enh_get_tec_scombo70))
    alias_method :kad_enh_get_tec_scombo70, :get_tec_scombo
    def get_tec_scombo(*args)
      KAD_ENH.with_fastcopy70 { return kad_enh_get_tec_scombo70(*args) }
    end
  end
  if (method_defined?(:chk_scombo_flag_num) or private_method_defined?(:chk_scombo_flag_num)) and !(method_defined?(:kad_enh_chk_scombo_flag_num70) or private_method_defined?(:kad_enh_chk_scombo_flag_num70))
    alias_method :kad_enh_chk_scombo_flag_num70, :chk_scombo_flag_num
    def chk_scombo_flag_num(*args)
      KAD_ENH.with_fastcopy70 { return kad_enh_chk_scombo_flag_num70(*args) }
    end
  end
end

class Scene_Db_Battle_Anime
  if (method_defined?(:chk_scombo_flag_num) or private_method_defined?(:chk_scombo_flag_num)) and !(method_defined?(:kad_enh_chk_scombo_flag_num70) or private_method_defined?(:kad_enh_chk_scombo_flag_num70))
    alias_method :kad_enh_chk_scombo_flag_num70, :chk_scombo_flag_num
    def chk_scombo_flag_num(*args)
      KAD_ENH.with_fastcopy70 { return kad_enh_chk_scombo_flag_num70(*args) }
    end
  end
end

#==============================================================================
# 第七十次（效能 二）：必殺技選單游標每移動一格就卡頓
#   原因：原版 chk_skill_learn(技能, 角色) 每呼叫一次，就把該角色「全部技能」重組成清單再搜尋；
#         選單重畫一次要呼叫約 450 次（算消耗 KI、組合技判定），技能多了之後就明顯卡頓。
#   做法：只在「選單重畫／組合技判定」這幾個方法執行期間，把每個角色的技能清單整理成雜湊表，
#         第一次呼叫仍執行原版（含原版的資料整理），之後同一次重畫內直接查表；
#         結果與原版完全相同（學會旗標仍每次即時讀取），離開該方法就清除快取。
#         資料有任何異常（nil、非整數）時，一律退回原版處理。
#==============================================================================
module KAD_ENH
  class << self
    attr_accessor :skmemo70, :skmemo70_depth
    def with_skmemo70
      @skmemo70_depth = 0 if @skmemo70_depth == nil
      @skmemo70 = {} if @skmemo70_depth == 0
      @skmemo70_depth += 1
      begin
        yield
      ensure
        @skmemo70_depth -= 1
        @skmemo70 = nil if @skmemo70_depth <= 0
      end
    end
  end
end

module Share
  if (method_defined?(:chk_skill_learn) or private_method_defined?(:chk_skill_learn)) and !(method_defined?(:kad_enh_chk_skill_learn70) or private_method_defined?(:kad_enh_chk_skill_learn70))
    alias_method :kad_enh_chk_skill_learn70, :chk_skill_learn
    def chk_skill_learn(skillno, cha_no = 0)
      memo = KAD_ENH.skmemo70
      if memo == nil or !cha_no.is_a?(Integer) or cha_no == 0 or !skillno.is_a?(Integer)
        return kad_enh_chk_skill_learn70(skillno, cha_no)
      end
      set = memo[cha_no]
      if set == nil
        # 第一次：執行原版（含原版對資料的整理），再建立查表用的集合
        ret = kad_enh_chk_skill_learn70(skillno, cha_no)
        begin
          ok = true
          h = {}
          ty = ($cha_typical_skill != [] ? $cha_typical_skill[cha_no] : [])
          ad = ($cha_add_skill != [] ? $cha_add_skill[cha_no] : [])
          fl = $cha_skill_get_flag[cha_no]
          ok = false if ty == nil or ad == nil or fl == nil
          if ok
            ty.each { |v| if v.is_a?(Integer) then h[v] = true else ok = false end }
            ad.each { |v| if v.is_a?(Integer) then h[v] = true else ok = false end }
          end
          memo[cha_no] = (ok ? h : false)
        rescue StandardError
          memo[cha_no] = false
        end
        return ret
      end
      return kad_enh_chk_skill_learn70(skillno, cha_no) if set == false
      fl = $cha_skill_get_flag[cha_no]
      return kad_enh_chk_skill_learn70(skillno, cha_no) if fl == nil
      if set[skillno] and fl[skillno] == 1
        return true, cha_no
      end
      return false, 0
    end
  end
end

class Scene_Db_Battle
  [:output_technique, :output_tec_help, :output_technique_detail, :get_scombo_flag].each do |m|
    nm = ("kad_enh_" + m.to_s + "_memo70").to_sym
    if (method_defined?(m) or private_method_defined?(m)) and !(method_defined?(nm) or private_method_defined?(nm))
      alias_method nm, m
      class_eval("def " + m.to_s + "(*args)\n  KAD_ENH.with_skmemo70 { return " + nm.to_s + "(*args) }\nend")
    end
  end
end

#==============================================================================
# 第七十次（效能 三）：set_skill_nil_to_zero 每呼叫一次就跑 5 個 0..706 的迴圈
#   只在「所有資料早已整理完畢、原版什麼都不會改」時直接略過；只要有任何一項不符合，
#   一律照原版執行（結果與原版相同：原版在這種情況下不改任何資料、回傳 nil）。
#==============================================================================
module KAD_ENH
  def self.skill_nil_clean70?(c)
    n = $cha_skill_count
    return false unless n.is_a?(Integer) and c.is_a?(Integer)
    return false if $cha_typical_skill == nil or $cha_typical_skill == [] or $cha_typical_skill[c] == nil
    return false if $cha_add_skill == nil or $cha_add_skill == [] or $cha_add_skill[c] == nil
    return false if $cha_add_skill_set_num == nil or $cha_add_skill_set_num[c] == nil
    return false if $skill_set_get_num == nil or $skill_set_get_num == []
    [$cha_skill_spval, $cha_skill_set_flag].each do |t|
      return false if t == nil or t == [] or t[c] == nil
      a = t[c]
      return false unless a.is_a?(Array) and a.size > n and !a.include?(nil)
    end
    return false if $cha_skill_get_flag == nil or $cha_skill_get_flag == [] or $cha_skill_get_flag[c] == nil
    [0, 1].each do |k|
      a = $skill_set_get_num[k]
      return false unless a.is_a?(Array) and a.size > n and !a.include?(nil)
    end
    true
  rescue StandardError
    false
  end
end

module Share_Sub_skill
  if (method_defined?(:set_skill_nil_to_zero) or private_method_defined?(:set_skill_nil_to_zero)) and !(method_defined?(:kad_enh_set_skill_nil_to_zero70) or private_method_defined?(:kad_enh_set_skill_nil_to_zero70))
    alias_method :kad_enh_set_skill_nil_to_zero70, :set_skill_nil_to_zero
    def set_skill_nil_to_zero(cha_no)
      return nil if KAD_ENH.skill_nil_clean70?(cha_no)
      kad_enh_set_skill_nil_to_zero70(cha_no)
    end
  end
end

#==============================================================================
# 第七十次（效能 四）：get_tec_scombo 每次都從頭掃過全部約 3100 列組合技
#   做法：與原版 get_tec_scombo 內容完全相同，只有一處不同——
#         「for x in 0..組合技列數」改成「只走含有此必殺技的那幾列（仍由小到大）」；
#         含有此必殺技的列清單，以整張表的內容雜湊值快取，表有任何變動就自動重建。
#         不含該必殺技的列，原版也是什麼都不做（index 回傳 nil），所以結果相同。
#==============================================================================
module KAD_ENH
  def self.scombo_rows70(tbl, count, action)
    full = (0..count)
    return full unless tbl.is_a?(Array) and count.is_a?(Integer) and action.is_a?(Integer)
    return [] if count < 0
    return full if count >= tbl.size
    key = [tbl.size, tbl.hash]
    c = @scrow70
    if c == nil or c[0] != key
      map = {}
      ok = true
      for x in 0...tbl.size
        r = tbl[x]
        if !r.is_a?(Array)
          ok = false
          break
        end
        r.each do |v|
          if !v.is_a?(Integer)
            ok = false
          else
            l = (map[v] ||= [])
            l.push(x) if l[-1] != x
          end
        end
        break if !ok
      end
      c = [key, (ok ? map : nil)]
      @scrow70 = c
    end
    map = c[1]
    return full if map == nil
    l = map[action]
    return [] if l == nil
    return l if l[-1] <= count
    l.select { |i| i <= count }
  end
end

class Scene_Db_Battle
  if (method_defined?(:kad_enh_get_tec_scombo21) or private_method_defined?(:kad_enh_get_tec_scombo21)) and !(method_defined?(:kad_orig_get_tec_scombo70) or private_method_defined?(:kad_orig_get_tec_scombo70))
    alias_method :kad_orig_get_tec_scombo70, :kad_enh_get_tec_scombo21
    def kad_enh_get_tec_scombo21(set_action, mode = 0)
    
      tmp_scombo_renban = $scombo_renban
      tmp_scombo_count = $scombo_count
      tmp_scombo_cha_count = $scombo_cha_count
      tmp_scombo_get_flag = $scombo_get_flag
      tmp_scombo_new_flag = $scombo_new_flag
      tmp_scombo_no = $scombo_no
      tmp_scombo_cha = $scombo_cha
      tmp_scombo_flag_tec = $scombo_flag_tec
      tmp_scombo_skill_level_num = $scombo_skill_level_num
      tmp_scombo_card_attack_num = $scombo_card_attack_num
      tmp_scombo_card_gard_num = $scombo_card_gard_num
      tmp_scombo_chk_flag_oozaru_put = $scombo_chk_flag_oozaru_put
    
      tmp_scombo_chk_flag_ssaiya = $scombo_chk_flag_ssaiya
      tmp_scombo_chk_flag_ssaiya_cha = $scombo_chk_flag_ssaiya_cha
      tmp_scombo_chk_flag_ssaiya_put = $scombo_chk_flag_ssaiya_put
    
      #Sコンボの並びを自分で変えるときだけ処理する
      if $game_variables[358] == 1
        #処理用に再格納
        ttmp_scombo_renban = $scombo_renban
        ttmp_scombo_count = $scombo_count
        ttmp_scombo_cha_count = $scombo_cha_count
        ttmp_scombo_get_flag = $scombo_get_flag
        ttmp_scombo_new_flag = $scombo_new_flag
        ttmp_scombo_no = $scombo_no
        ttmp_scombo_cha = $scombo_cha
        ttmp_scombo_flag_tec = $scombo_flag_tec
        ttmp_scombo_skill_level_num = $scombo_skill_level_num
        ttmp_scombo_card_attack_num = $scombo_card_attack_num
        ttmp_scombo_card_gard_num = $scombo_card_gard_num
        ttmp_scombo_chk_flag_oozaru_put = $scombo_chk_flag_oozaru_put
      
        ttmp_scombo_chk_flag_ssaiya = $scombo_chk_flag_ssaiya
        ttmp_scombo_chk_flag_ssaiya_cha = $scombo_chk_flag_ssaiya_cha
        ttmp_scombo_chk_flag_ssaiya_put = $scombo_chk_flag_ssaiya_put
      
        #Sコンボが一つもないかどうかで処理を変える
        if $player_scombo_priority[$partyc[@@battle_cha_cursor_state]] == nil
          scomsize = 0
        else
          scomsize = $player_scombo_priority[$partyc[@@battle_cha_cursor_state]].size
        end
      
        #配列系はサイズを縮める
        tmp_scombo_count = scomsize - 1
        tmp_scombo_renban = tmp_scombo_renban[0..scomsize - 1]
        tmp_scombo_cha_count = tmp_scombo_cha_count[0..scomsize - 1]
        tmp_scombo_get_flag = tmp_scombo_get_flag[0..scomsize - 1]
        tmp_scombo_new_flag = tmp_scombo_new_flag[0..scomsize - 1]
        tmp_scombo_no = tmp_scombo_no[0..scomsize - 1]
        tmp_scombo_cha = tmp_scombo_cha[0..scomsize - 1]
        tmp_scombo_flag_tec = tmp_scombo_flag_tec[0..scomsize - 1]
        tmp_scombo_skill_level_num = tmp_scombo_skill_level_num[0..scomsize - 1]
        tmp_scombo_card_attack_num = tmp_scombo_card_attack_num[0..scomsize - 1]
        tmp_scombo_card_gard_num = tmp_scombo_card_gard_num[0..scomsize - 1]
        tmp_scombo_chk_flag_oozaru_put = tmp_scombo_chk_flag_oozaru_put[0..scomsize - 1]
      
        tmp_scombo_chk_flag_ssaiya = tmp_scombo_chk_flag_ssaiya[0..scomsize - 1]
        tmp_scombo_chk_flag_ssaiya_cha = tmp_scombo_chk_flag_ssaiya_cha[0..scomsize - 1]
        tmp_scombo_chk_flag_ssaiya_put = tmp_scombo_chk_flag_ssaiya_put[0..scomsize - 1]
      
        #初期化 
        for x in 0..scomsize - 1
          tmp_scombo_renban[x] = ttmp_scombo_renban[$player_scombo_priority[$partyc[@@battle_cha_cursor_state]][x]]
          tmp_scombo_cha_count[x] = ttmp_scombo_cha_count[$player_scombo_priority[$partyc[@@battle_cha_cursor_state]][x]]
          tmp_scombo_get_flag[x] = ttmp_scombo_get_flag[$player_scombo_priority[$partyc[@@battle_cha_cursor_state]][x]]
          tmp_scombo_new_flag[x] = ttmp_scombo_new_flag[$player_scombo_priority[$partyc[@@battle_cha_cursor_state]][x]]
        
          tmp_scombo_no[x] = ttmp_scombo_no[$player_scombo_priority[$partyc[@@battle_cha_cursor_state]][x]]
          tmp_scombo_cha[x] = ttmp_scombo_cha[$player_scombo_priority[$partyc[@@battle_cha_cursor_state]][x]]
          tmp_scombo_flag_tec[x] = ttmp_scombo_flag_tec[$player_scombo_priority[$partyc[@@battle_cha_cursor_state]][x]]
          tmp_scombo_skill_level_num[x] = ttmp_scombo_skill_level_num[$player_scombo_priority[$partyc[@@battle_cha_cursor_state]][x]]
          tmp_scombo_card_attack_num[x] = ttmp_scombo_card_attack_num[$player_scombo_priority[$partyc[@@battle_cha_cursor_state]][x]]
          tmp_scombo_card_gard_num[x] = ttmp_scombo_card_gard_num[$player_scombo_priority[$partyc[@@battle_cha_cursor_state]][x]]
          tmp_scombo_chk_flag_oozaru_put[x] = ttmp_scombo_chk_flag_oozaru_put[$player_scombo_priority[$partyc[@@battle_cha_cursor_state]][x]]
        
          tmp_scombo_chk_flag_ssaiya[x] = ttmp_scombo_chk_flag_ssaiya[$player_scombo_priority[$partyc[@@battle_cha_cursor_state]][x]]
          tmp_scombo_chk_flag_ssaiya_cha[x] = ttmp_scombo_chk_flag_ssaiya_cha[$player_scombo_priority[$partyc[@@battle_cha_cursor_state]][x]]
          tmp_scombo_chk_flag_ssaiya_put[x] = ttmp_scombo_chk_flag_ssaiya_put[$player_scombo_priority[$partyc[@@battle_cha_cursor_state]][x]]
        end
        
        #p tmp_scombo_no,$player_scombo_priority[$partyc[@@battle_cha_cursor_state]]
      end
      x = 0
    
      #発動条件を満たしている or 可能性のあるSコンボ
      get_scombono = []
      #チェック結果の詳細
      get_result = []
      #Sコンボ行
      get_scomborow = []
    
      case mode
    
      when 0 #パーティー内で使用可能なもの

        #Sコンボ分ループ
        for x in KAD_ENH.scombo_rows70(tmp_scombo_flag_tec, tmp_scombo_count, set_action)
        
          chk_loop_result = tmp_scombo_flag_tec[x].index(set_action)
          #p "最初のループ",chk_loop_result,x,tmp_scombo_flag_tec[x]
          if chk_loop_result != nil
            #ヒットした
            #スパーキングコンボチェック用
            @btl_ani_scombo_cha_count = tmp_scombo_cha_count[x]
            @btl_ani_scombo_get_flag = tmp_scombo_get_flag[x]
            @btl_ani_scombo_new_flag = tmp_scombo_new_flag[x]
            @btl_ani_scombo_no = tmp_scombo_no[x]
            @btl_ani_scombo_cha = tmp_scombo_cha[x]
            @btl_ani_scombo_flag_tec = tmp_scombo_flag_tec[x]
            @btl_ani_scombo_skill_level_num = tmp_scombo_skill_level_num[x]
            @btl_ani_scombo_card_attack_num = tmp_scombo_card_attack_num[x]
            @btl_ani_scombo_card_gard_num = tmp_scombo_card_gard_num[x]
            @btl_ani_scombo_chk_flag_oozaru_put = tmp_scombo_chk_flag_oozaru_put[x]
          
            @btl_ani_scombo_chk_flag_ssaiya = tmp_scombo_chk_flag_ssaiya[x]
            @btl_ani_scombo_chk_flag_ssaiya_cha = tmp_scombo_chk_flag_ssaiya_cha[x]
            @btl_ani_scombo_chk_flag_ssaiya_put = tmp_scombo_chk_flag_ssaiya_put[x]

            #@btl_ani_scombo_tec_no = x
            #今までは並びが固定だったのでループカウントで良かったが任意のため、格納した連番をセットする
            @btl_ani_scombo_tec_no = tmp_scombo_renban[x]
          
            #超サイヤ人で重複表示されないように
            #if @btl_ani_scombo_chk_flag_ssaiya_put == 0
            #  next if $partyc.index(@btl_ani_scombo_chk_flag_ssaiya_cha) == nil
            #else
            #  next if $partyc.index(@btl_ani_scombo_chk_flag_ssaiya_cha) != nil
            #end
            
            #（第七十次：本地暫存表不再被改寫，直接共用全域表，故不再需要這行；該列只會被走訪一次） #検索に引っかからないように値を変更
            #tmp_loop_count += 1
            #p @btl_ani_scombo_cha_count,@btl_ani_scombo_get_flag,@btl_ani_scombo_new_flag,@btl_ani_scombo_no,@btl_ani_scombo_cha,@btl_ani_scombo_flag_tec,@btl_ani_scombo_skill_level_num,@btl_ani_scombo_card_attack_num,@btl_ani_scombo_card_gard_num
            #p "スパーキングコンボチェック前",chk_loop_result,x,tmp_scombo_flag_tec[x]
            chk_result = get_scombo_flag @btl_ani_scombo_no

            #p chk_result
            case chk_result
          
            when 1 #発動可能
              get_scombono << @btl_ani_scombo_no
              get_result << chk_result
              get_scomborow << tmp_scombo_renban[x]#x
            when 7 #他の見方が星などの条件を満たしていない
              get_scombono << @btl_ani_scombo_no
              get_result << chk_result
              get_scomborow << tmp_scombo_renban[x]#x
            when 8 #カード未設定
              get_scombono << @btl_ani_scombo_no
              get_result << chk_result
              get_scomborow << tmp_scombo_renban[x]#x
            when 9 #自分が星の条件を満たしていない
              get_scombono << @btl_ani_scombo_no
              get_result << chk_result
              get_scomborow << tmp_scombo_renban[x]#x
            end
          end
        
        end
      
      end
    
      #p get_scombono,get_result
      return get_scombono,get_result,get_scomborow
    end
  end
end

#==============================================================================
# 第七十次（效能 五）：每位角色選完招式後，狀態列要重新檢查所有已選角色的組合技
#   （第五十五次的「全體組合技顯示」），已選的人越多，chk_scombo_flag_num 被呼叫越多次，
#   而每次都從頭反覆掃約 3100 列 → 越後面選招的角色越卡。
#   做法：chk_scombo_flag_num 的最底層改為與原版相同的流程，只是「找下一個含有此必殺技的列」
#   改成直接走候選列清單（由小到大，與原版找到的順序完全相同）；
#   遇到不尋常的資料（必殺技為 0、表有缺列等）一律退回原版。
#==============================================================================
class Scene_Db_Battle
  if (method_defined?(:kad_enh_chk_scombo_flag_num28c) or private_method_defined?(:kad_enh_chk_scombo_flag_num28c)) and !(method_defined?(:kad_orig_chk_scombo_flag_num70) or private_method_defined?(:kad_orig_chk_scombo_flag_num70))
    alias_method :kad_orig_chk_scombo_flag_num70, :kad_enh_chk_scombo_flag_num28c
    def kad_enh_chk_scombo_flag_num28c(set_action)
      if !set_action.is_a?(Integer) or set_action == 0
        return kad_orig_chk_scombo_flag_num70(set_action)
      end
      #$cha_set_action[@chanum] - 10
      chk_result = false
      @scombo_flag = false #フラグ初期化
      #@combo_num = 0 #Sコンボの使用No
      tmp_scombo_count = $scombo_count
      tmp_scombo_cha_count = $scombo_cha_count
      tmp_scombo_get_flag = $scombo_get_flag
      tmp_scombo_new_flag = $scombo_new_flag
      tmp_scombo_no = $scombo_no
      tmp_scombo_cha = $scombo_cha
      tmp_scombo_flag_tec = $scombo_flag_tec
      tmp_scombo_skill_level_num = $scombo_skill_level_num
      tmp_scombo_card_attack_num = $scombo_card_attack_num
      tmp_scombo_card_gard_num = $scombo_card_gard_num
      tmp_scombo_chk_flag_oozaru_put = $scombo_chk_flag_oozaru_put
      #Sコンボ配列内に対象技があるかチェック
      #なければループ抜ける
      #あれば
      rows = KAD_ENH.scombo_rows70(tmp_scombo_flag_tec, tmp_scombo_count, set_action)
      if rows.is_a?(Range)
        return kad_orig_chk_scombo_flag_num70(set_action)
      end
      for x in rows
        @btl_ani_scombo_cha_count = tmp_scombo_cha_count[x]
        @btl_ani_scombo_get_flag = tmp_scombo_get_flag[x]
        @btl_ani_scombo_new_flag = tmp_scombo_new_flag[x]
        @btl_ani_scombo_no = tmp_scombo_no[x]
        @btl_ani_scombo_cha = tmp_scombo_cha[x]
        @btl_ani_scombo_flag_tec = tmp_scombo_flag_tec[x]
        @btl_ani_scombo_skill_level_num = tmp_scombo_skill_level_num[x]
        @btl_ani_scombo_card_attack_num = tmp_scombo_card_attack_num[x]
        @btl_ani_scombo_card_gard_num = tmp_scombo_card_gard_num[x]
        @btl_ani_scombo_chk_flag_oozaru_put = tmp_scombo_chk_flag_oozaru_put[x]
        @btl_ani_scombo_tec_no = x
        #（第七十次：本地暫存表不再被改寫，直接共用全域表，故不再需要這行；該列只會被走訪一次）
        if $game_switches[@btl_ani_scombo_get_flag] == true
          chk_result = chk_scombo_flag @btl_ani_scombo_no
        end
        break if chk_result == true || x >= tmp_scombo_count
      end
      if chk_result == true
        @scombo_flag = true
      end
    end
  end
end

#==============================================================================
# 第七十次（效能 六）：選招預告（第二十八次）對「含此必殺技的每一列」都做完整的卡片／條件檢查，
#   但只要該列有任一成員不在隊伍、或沒有參加這回合攻擊，原版 chk_scombo_flag 一定回傳 false。
#   這種列直接回傳 false（仍照原版把該列資料設進 @btl_ani_scombo_*，副作用不變）。
#   全體組合技（ZENDAN）有自己的判定，不套用此捷徑；資料不尋常時一律走原做法。
#==============================================================================
class Scene_Db_Battle
  if (method_defined?(:kad28_card_ok?) or private_method_defined?(:kad28_card_ok?)) and !(method_defined?(:kad_orig_card_ok70) or private_method_defined?(:kad_orig_card_ok70))
    alias_method :kad_orig_card_ok70, :kad28_card_ok?
    def kad28_card_ok?(x)
      mem = $scombo_cha[x]
      no = $scombo_no[x]
      if mem.is_a?(Array) and $partyc.is_a?(Array) and $cardset_cha_no.is_a?(Array) and no.to_i != KAD_ENH::ZENDAN
        bad = false
        mem.each do |c|
          j = $partyc.index(c)
          if j == nil or $cardset_cha_no.index(j) == nil
            bad = true
            break
          end
        end
        if bad
          @btl_ani_scombo_cha_count = $scombo_cha_count[x]
          @btl_ani_scombo_get_flag = $scombo_get_flag[x]
          @btl_ani_scombo_new_flag = $scombo_new_flag[x]
          @btl_ani_scombo_no = $scombo_no[x]
          @btl_ani_scombo_cha = $scombo_cha[x]
          @btl_ani_scombo_flag_tec = $scombo_flag_tec[x]
          @btl_ani_scombo_skill_level_num = $scombo_skill_level_num[x]
          @btl_ani_scombo_card_attack_num = $scombo_card_attack_num[x]
          @btl_ani_scombo_card_gard_num = $scombo_card_gard_num[x]
          @btl_ani_scombo_chk_flag_oozaru_put = $scombo_chk_flag_oozaru_put[x]
          @btl_ani_scombo_tec_no = x
          return false
        end
      end
      kad_orig_card_ok70(x)
    end
  end
end
