
#==============================================================================
# ■ 加強版修正（卡片／共有值鎖定）
#==============================================================================
module KAD_ENH
  ITEM_HOLD = 99         # 卡片(道具)持有上限與鎖定數量
  CARD_LOCK = false      # true：卡片數量鎖定（用了不減、一直補滿）；false：開局補滿一次，之後隨使用、獲得增減
  LEVEL_MIN = 0        # 必殺技／組合技熟練度（使用次數）至少補到的值
  CHEAT_MENU = true      # true：地圖上按 F5 開啟遊戲內修改選單；false：沒有修改選單
  VAR_MAX   = 99999999   # 共有經驗值(305)、CAP(25) 鎖定值
  ZP_MAX    = 9999999    # 各角色 ZP 鎖定值
  LOCK_VARS = [25, 305]
  CARD_VARS = [224, 225, 226, 227]

  # 有修改選單的版本：卡片、共有經驗值／CAP、ZP 一律維持原版數值（不自動補滿、不鎖定），
  # 由玩家在選單裡自行設定或鎖定。
  def self.fill_items
    return if menu_on?
    return if $game_party == nil or $data_items == nil
    items = $game_party.instance_variable_get(:@items)
    return if items == nil
    unless CARD_LOCK
      # 不鎖定版：每個隊伍資料（含存檔讀入的）只補滿一次，標記存在 $game_party 內、隨存檔保存
      return if $game_party.instance_variable_get(:@kad_card_init) == true
      $game_party.instance_variable_set(:@kad_card_init, true)
    end
    for i in 1...$data_items.size
      it = $data_items[i]
      next if it == nil or it.name == ""
      items[i] = ITEM_HOLD if items[i] != ITEM_HOLD
    end
  end

  def self.fill_zp
    return if menu_on?
    return if $zp == nil or !$zp.is_a?(Array)
    for i in 3..32
      $zp[i] = ZP_MAX if $zp[i] == nil or $zp[i] < ZP_MAX
    end
  end

  # 新遊戲初始化（Scene_Title）會逐一讀取 $runzp，ZP 被鎖定填滿後 $runzp 不可為 nil
  def self.fill_runzp
    $runzp = [] unless $runzp.is_a?(Array)
    if $data_actors != nil
      for i in 1...$data_actors.size
        $runzp[i] = 0 if $runzp[i] == nil
      end
    end
  end

  def self.enforce
    begin; fill_items; rescue StandardError; end
    begin; fill_zp; rescue StandardError; end
    begin; fill_runzp; rescue StandardError; end
  end
end

# 診斷用：記錄第一關關鍵開關 41（拉帝茲出現／石頭消失）與變數 42（隊長）被改動的時間點，寫入 kad_party_log.txt
class Game_Switches
  alias_method :kad_enh_sw_aset, :[]= if method_defined?(:[]=) and !method_defined?(:kad_enh_sw_aset)
  def []=(switch_id, value)
    begin
      if switch_id == 41 and self[41] != value
        KAD_ENH.log("開關41 " + self[41].inspect + " -> " + value.inspect + " " + KAD_ENH.where_am_i + " 來源=" + caller[0..2].inspect)
      end
    rescue StandardError
    end
    kad_enh_sw_aset(switch_id, value)
  end
end

class Game_Variables
  alias_method :kad_enh_aset, :[]= unless method_defined?(:kad_enh_aset) or private_method_defined?(:kad_enh_aset)
  def []=(variable_id, value)
    begin
      if variable_id == 42 and self[42] != value
        KAD_ENH.log("變數42(隊長) " + self[42].inspect + " -> " + value.inspect + " 隊伍=" + $partyc.inspect + " 來源=" + caller[0..2].inspect)
      end
    rescue StandardError
    end
    if value.is_a?(Integer) and !KAD_ENH.menu_on?
      if KAD_ENH::LOCK_VARS.include?(variable_id)
        value = KAD_ENH::VAR_MAX
      elsif KAD_ENH::CARD_VARS.include?(variable_id)
        value = KAD_ENH::ITEM_HOLD if value != KAD_ENH::ITEM_HOLD
      end
    end
    kad_enh_aset(variable_id, value)
  end
end

class Game_Party
  alias_method :kad_enh_gain_item, :gain_item unless method_defined?(:kad_enh_gain_item) or private_method_defined?(:kad_enh_gain_item)
  def gain_item(item, n, include_equip = false)
    return if item.is_a?(RPG::Item) and n < 0 and KAD_ENH::CARD_LOCK and !KAD_ENH.menu_on?
    kad_enh_gain_item(item, n, include_equip)
    # 原版寫死上限 99，這裡立刻壓回鎖定數量（否則要等下一個畫面更新才修正）
    if item.is_a?(RPG::Item) and @items != nil and @items[item.id] != nil and @items[item.id] > KAD_ENH::ITEM_HOLD
      @items[item.id] = KAD_ENH::ITEM_HOLD
    end
  end
  if (method_defined?(:consume_item) or private_method_defined?(:consume_item)) and !(method_defined?(:kad_enh_consume_item) or private_method_defined?(:kad_enh_consume_item))
    alias_method :kad_enh_consume_item, :consume_item
  end
  def consume_item(item)
    return if KAD_ENH::CARD_LOCK and !KAD_ENH.menu_on?
    kad_enh_consume_item(item) if respond_to?(:kad_enh_consume_item, true)
  end
end

# 競技場會把整個隊伍資料換成「競技場專用卡片」的副本：不鎖定版要讓副本也視為已補滿，避免被補成 99 張
module Share_Sub_battle_arena
  if method_defined?(:main_btl_arena_cardchange) and !method_defined?(:kad_enh_arena_cc)
    alias_method :kad_enh_arena_cc, :main_btl_arena_cardchange
    def main_btl_arena_cardchange(*args)
      r = kad_enh_arena_cc(*args)
      begin
        $game_party.instance_variable_set(:@kad_card_init, true) if $game_party != nil and !KAD_ENH::CARD_LOCK
      rescue StandardError
      end
      r
    end
  end
end

module Share
  def set_max_item_card
    chg_card_rank
  end
  def get_havemax_card(item_id)
    return KAD_ENH::ITEM_HOLD unless KAD_ENH.menu_on?
    # 有修改選單：玩家設定的持有上限；沒設定時依原版（卡片等級 S／A／B／C 對應變數 224～227）
    m = KAD_ENH.menu_card_cap
    return m if m != nil
    begin
      es = $data_items[item_id].element_set
      v = nil
      v = $game_variables[224] if es.index(5)
      v = $game_variables[225] if v == nil and es.index(6)
      v = $game_variables[226] if v == nil and es.index(7)
      v = $game_variables[227] if v == nil and es.index(8)
      v = 1 if v == nil
      return v
    rescue StandardError
      return KAD_ENH::ITEM_HOLD
    end
  end
end

module Graphics
  class << self
    alias_method :kad_enh_update, :update unless method_defined?(:kad_enh_update) or private_method_defined?(:kad_enh_update)
    def update
      KAD_ENH.enforce
      kad_enh_update
    end
  end
end

#==============================================================================
# ■ 加強版修正（隊員名單常駐：悟飯、琪琪、龜仙人、巴達克）
#==============================================================================
module KAD_ENH
  class << self
    attr_accessor :scenario_defined
  end
  ROSTER_EXTRA = [10, 24, 16, 23, 22, 21, 25, 27, 28, 29, 30, 15]
  # 變身對（超賽型態）：原版候用名單同時列出一般與超賽兩個編號，編隊畫面依超賽旗標只顯示其中一位。
  # 若只留一般型態，旗標為真時該角色會從候用名單消失，所以兩個編號都要保留。
  ROSTER_ALT = {32 => 16, 26 => 25}
  def self.roster_all
    ROSTER_EXTRA + [32, 26]
  end
  ROSTER_SWITCHES = [68, 502, 109]
end

module Share
  alias_method :kad_enh_get_sinario_full_party, :get_sinario_full_party unless method_defined?(:kad_enh_get_sinario_full_party) or private_method_defined?(:kad_enh_get_sinario_full_party)
  def get_sinario_full_party
    kad_enh_get_sinario_full_party
    $full_party_menber = [] if $full_party_menber == nil
    KAD_ENH.scenario_defined = ($full_party_menber.size > 0)
    KAD_ENH.orig_full = $full_party_menber.dup   # 原版（劇情定義）的全員名單，供經驗值共享判斷
    for c in KAD_ENH.roster_all
      $full_party_menber.push(c) unless $full_party_menber.include?(c)
    end
  end
end

class Scene_Db_Member_change
  alias_method :kad_enh_create_party_picture, :create_party_picture unless method_defined?(:kad_enh_create_party_picture) or private_method_defined?(:kad_enh_create_party_picture)
  def create_party_picture
    saved = {}
    begin
      for i in KAD_ENH::ROSTER_SWITCHES
        saved[i] = $game_switches[i]
        $game_switches[i] = true
      end
      kad_enh_create_party_picture
    ensure
      saved.each { |i, v| $game_switches[i] = v }
    end
  end
end

#==============================================================================
# ■ 加強版修正（隊伍上限 9 人保護）
#   劇情事件會用 $partyc << 角色 讓角色加入，若玩家已用滿 9 人，
#   戰鬥畫面會因超過 9 人而當機。這裡在加入第 10 人之前，
#   先把「常駐名單額外加入的角色」（琪琪、龜仙人、巴達克）移出隊伍。
#==============================================================================
module KAD_ENH
  # limit 人以上時，依序移出：琪琪、龜仙人、巴達克（筋斗雲編入者）；
  # 若隊伍中沒有這三位，則移出隊伍最後一位，確保劇情角色能加入
  def self.make_room(limit = 9)
    return if $partyc == nil
    begin
      remember_party
    rescue StandardError
    end
    while $partyc.size >= limit and $partyc.size > 1
      idx = nil
      for c in roster_all.reverse
        i = $partyc.index(c)
        if i != nil
          idx = i
          break
        end
      end
      idx = $partyc.size - 1 if idx == nil
      $partyc.delete_at(idx)
      $chadead.delete_at(idx) if $chadead != nil
    end
  end

  # 只在地圖／更換隊員畫面處理隊伍。
  # 戰鬥演出（如比克分身）會暫時把 $partyc 設成重複的角色，不可干涉。
  def self.party_scene_ok?
    s = $scene
    return true if s == nil
    n = s.class.to_s
    return (n == "Scene_Map" or n == "Scene_Db_Member_change")
  end

  # 同一個人的不同型態（16 巴達克／32 超賽巴達克、25 未來悟飯／26 超賽未來悟飯）視為同一人
  def self.canon(c)
    r = ROSTER_ALT[c]
    r == nil ? c : r
  end

  # 隊伍 arr 中是否已有與 c 同一人的角色，回傳位置（沒有則 nil）
  def self.same_index(arr, c)
    k = canon(c)
    for i in 0...arr.size
      return i if canon(arr[i]) == k
    end
    nil
  end

  # 劇情讓「已在隊伍中的角色」再次加入時，保持隊伍不變（移除重複者）
  def self.dedupe_party
    return if $partyc == nil
    # 戰鬥演出（如比克分身 [4,4,4,4]）是刻意的重複，整隊同一角色時不處理
    return if $partyc.uniq.size <= 1
    seen = []
    i = 0
    while i < $partyc.size
      c = canon($partyc[i])
      if seen.include?(c)
        log("移除重複角色 " + c.to_s + " 位置=" + i.to_s + " " + where_am_i)
        $partyc.delete_at(i)
        if $chadead != nil and $chadead.size > $partyc.size
          $chadead.delete_at(i)
        end
      else
        seen.push(c)
        i += 1
      end
    end
    if $chadead != nil
      while $chadead.size > $partyc.size
        $chadead.pop
      end
    end
  end

  class << self
    alias_method :kad_enh_enforce_base, :enforce unless method_defined?(:kad_enh_enforce_base) or private_method_defined?(:kad_enh_enforce_base)
    def enforce
      kad_enh_enforce_base
      begin
        if $partyc != nil and party_scene_ok? and @last_party != $partyc
          log("隊伍變化 " + (@last_party == nil ? "nil" : @last_party.inspect) + " -> " + $partyc.inspect + " " + where_am_i)
          @last_party = $partyc.dup
        end
        if party_scene_ok?
          make_room(10) if $partyc != nil and $partyc.size > 9
        end
      rescue StandardError
      end
    end
  end
end


module KAD_ENH
  LOG_FILE = "kad_party_log.txt"
  def self.log(msg)
    begin
      f = File.open(LOG_FILE, "a")
      f.write(Time.now.strftime("%H:%M:%S") + " " + msg + "\n")
      f.close
    rescue StandardError
    end
  end
  def self.where_am_i
    w = ""
    begin
      w += "scene=" + $scene.class.to_s
      if $game_map != nil
        w += " map=" + $game_map.map_id.to_s
        itp = $game_map.interpreter
        if itp != nil
          w += " event=" + itp.instance_variable_get(:@event_id).to_s
          lst = itp.instance_variable_get(:@list)
          idx = itp.instance_variable_get(:@index)
          if lst != nil
            w += " 指令=" + idx.to_s
            for k in 0...lst.size
              if lst[k].code == 108
                w += " 頁名=" + lst[k].parameters[0].to_s
                break
              end
              break if k > 3
            end
          end
        end
      end
    rescue StandardError
    end
    w
  end
end

class Array
  alias_method :kad_enh_lshift, :<< unless method_defined?(:kad_enh_lshift) or private_method_defined?(:kad_enh_lshift)
  alias_method :kad_enh_push, :push unless method_defined?(:kad_enh_push) or private_method_defined?(:kad_enh_push)
  alias_method :kad_enh_unshift, :unshift unless method_defined?(:kad_enh_unshift) or private_method_defined?(:kad_enh_unshift)

  def <<(obj)
    if $partyc != nil and $partyc.equal?(self) and KAD_ENH.party_scene_ok?
      before = self.dup
      rejoin = (KAD_ENH.same_index(before, obj) != nil)
      if size >= 9 and !rejoin
        KAD_ENH.make_room
      end
      # 同一人已在隊伍中：不再重複加入（單人隊伍也一樣）
      kad_enh_lshift(obj) unless rejoin
      KAD_ENH.dedupe_party if rejoin
      KAD_ENH.log("加入 " + obj.to_s + " 前=" + before.inspect + " 後=" + self.inspect + " " + KAD_ENH.where_am_i + " 來源=" + caller[0..2].inspect)
    else
      kad_enh_lshift(obj)
      if $chadead != nil and $chadead.equal?(self) and $partyc != nil and KAD_ENH.party_scene_ok?
        pop while size > $partyc.size
      end
    end
    self
  end

  # $partyc.push(角色)：與 << 相同處理（原版劇情有 $partyc.push(25)）
  def push(*objs)
    if $partyc != nil and $partyc.equal?(self) and KAD_ENH.party_scene_ok?
      for o in objs
        self << o
      end
    else
      kad_enh_push(*objs)
      if $chadead != nil and $chadead.equal?(self) and $partyc != nil and KAD_ENH.party_scene_ok?
        pop while size > $partyc.size
      end
    end
    self
  end

  # $partyc.unshift(角色)：角色已在隊伍時，把舊位置移除再放到最前面
  # （原版劇情有 unshift(3/5/16/17)）。同時移除 $chadead 的對應位置，
  # 讓劇情隨後的 $chadead.unshift(false) 仍與隊伍一一對應。
  def unshift(*objs)
    if $partyc != nil and $partyc.equal?(self) and KAD_ENH.party_scene_ok?
      before = self.dup
      for o in objs.reverse
        aligned = ($chadead != nil and $chadead.size == size)
        idx = KAD_ENH.same_index(self, o)
        if idx != nil
          delete_at(idx)
          $chadead.delete_at(idx) if aligned and $chadead.size > idx
        elsif size >= 9
          KAD_ENH.make_room
        end
        kad_enh_unshift(o)
      end
      KAD_ENH.log("最前加入 " + objs.inspect + " 前=" + before.inspect + " 後=" + self.inspect + " " + KAD_ENH.where_am_i)
    else
      kad_enh_unshift(*objs)
    end
    self
  end
end

class Scene_Db_Member_change
  alias_method :kad_enh_mc_start, :start unless method_defined?(:kad_enh_mc_start) or private_method_defined?(:kad_enh_mc_start)
  def start
    begin
      KAD_ENH.dedupe_party
    rescue StandardError
    end
    kad_enh_mc_start
  end

  alias_method :kad_enh_mc_update_member_picture, :update_member_picture unless method_defined?(:kad_enh_mc_update_member_picture) or private_method_defined?(:kad_enh_mc_update_member_picture)
  def update_member_picture
    if @member_list != nil
      seen = []
      for i in 0...@member_list.size
        c = @member_list[i]
        next if c == nil or c == 0
        c = KAD_ENH.canon(c)
        if seen.include?(c)
          @member_list[i] = 0
        else
          seen.push(c)
        end
      end
      @member_list.push(0) while @member_list.size < 9
    end
    kad_enh_mc_update_member_picture
  end
end

#==============================================================================
# ■ 加強版修正（錯誤追蹤與防呆）
#==============================================================================
class Scene_Base
  alias_method :kad_enh_scene_main, :main unless method_defined?(:kad_enh_scene_main) or private_method_defined?(:kad_enh_scene_main)
  def main
    begin
      kad_enh_scene_main
    rescue Exception => e
      begin
        n = e.class.to_s
        if n !~ /Reset|SystemExit/
          KAD_ENH.log("錯誤 " + n + ": " + e.message.to_s + " scene=" + self.class.to_s + " 隊伍=" + $partyc.inspect + " 死亡旗標=" + $chadead.inspect + " 追蹤=" + e.backtrace[0..10].inspect)
        end
      rescue StandardError
      end
      # 第三十二次：錯誤視窗直接顯示原始出錯位置（原本只會顯示本行）
      e2 = nil
      if e.is_a?(StandardError) and !e.instance_variable_get(:@kad_wrapped)
        begin
          loc = (e.backtrace.is_a?(Array) ? e.backtrace[0..2].join(" ← ") : "")
          e2 = e.class.new(e.message.to_s + "\n原始位置：" + loc)
          e2.instance_variable_set(:@kad_wrapped, true)
          e2.set_backtrace(e.backtrace) if e.backtrace
        rescue StandardError
          e2 = nil
        end
      end
      raise e2 if e2 != nil
      raise e
    end
  end
end

module Share_Sub_skill
  alias_method :kad_enh_set_skill_nil_to_zero, :set_skill_nil_to_zero unless method_defined?(:kad_enh_set_skill_nil_to_zero) or private_method_defined?(:kad_enh_set_skill_nil_to_zero)
  def set_skill_nil_to_zero(cha_no)
    if cha_no == nil
      KAD_ENH.log("set_skill_nil_to_zero 收到 nil 角色 隊伍=" + $partyc.inspect + " 來源=" + caller[0..4].inspect)
      return
    end
    kad_enh_set_skill_nil_to_zero(cha_no)
  end

  alias_method :kad_enh_get_battle_skill, :get_battle_skill unless method_defined?(:kad_enh_get_battle_skill) or private_method_defined?(:kad_enh_get_battle_skill)
  def get_battle_skill(cha_no, card_no, random_skill_run = 0, run_mpower = 0)
    if cha_no == nil
      KAD_ENH.log("get_battle_skill 收到 nil 角色 隊伍=" + $partyc.inspect + " 來源=" + caller[0..4].inspect)
      return false
    end
    kad_enh_get_battle_skill(cha_no, card_no, random_skill_run, run_mpower)
  end

  alias_method :kad_enh_get_mp_cost, :get_mp_cost unless method_defined?(:kad_enh_get_mp_cost) or private_method_defined?(:kad_enh_get_mp_cost)
  def get_mp_cost(cha_no, tec_no, random_skill_run = 0)
    if cha_no == nil
      KAD_ENH.log("get_mp_cost 收到 nil 角色 隊伍=" + $partyc.inspect + " 來源=" + caller[0..4].inspect)
      return 0
    end
    kad_enh_get_mp_cost(cha_no, tec_no, random_skill_run)
  end

  alias_method :kad_enh_get_skill_sente, :get_skill_sente unless method_defined?(:kad_enh_get_skill_sente) or private_method_defined?(:kad_enh_get_skill_sente)
  def get_skill_sente(cha_no)
    if cha_no == nil
      KAD_ENH.log("get_skill_sente 收到 nil 角色 來源=" + caller[0..4].inspect)
      return false
    end
    kad_enh_get_skill_sente(cha_no)
  end

  alias_method :kad_enh_get_skill_kiup, :get_skill_kiup unless method_defined?(:kad_enh_get_skill_kiup) or private_method_defined?(:kad_enh_get_skill_kiup)
  def get_skill_kiup(cha_no)
    if cha_no == nil
      KAD_ENH.log("get_skill_kiup 收到 nil 角色 來源=" + caller[0..4].inspect)
      return false
    end
    kad_enh_get_skill_kiup(cha_no)
  end
end

#==============================================================================
# ■ 加強版修正（圖片缺檔保護）
#   戰鬥圖片檔名 = 系列前綴（Z1_／Z2_…）+ 「戦闘_」+ 角色名。
#   16號、17號等後期角色在 Z1／Z2 系列沒有圖片，找不到時改用其他系列的同名圖片。
#==============================================================================
module KAD_ENH
  PIC_PREFIXES = ["Z3_", "ZG_", "Z2_", "Z1_", "ZSSD_", "ZD_", "DB2_", "DB3_"]
  @pic_resolved = {}
  def self.pic_resolved
    @pic_resolved
  end

  def self.pic_has_prefix?(filename)
    for p in PIC_PREFIXES
      return true if filename[0, p.size] == p
    end
    false
  end

  # 找不到圖片時，依序嘗試的替代檔名
  def self.pic_candidates(filename)
    pre = nil
    for p in PIC_PREFIXES
      if filename[0, p.size] == p
        pre = p
        break
      end
    end
    return [] if pre == nil
    stem = filename[pre.size..-1]
    stems = [stem]
    # 必殺技圖片缺檔 -> 改用普通戰鬥圖片
    if stem.include?("戦闘_必殺技_敵_")
      stems.push(stem.sub("戦闘_必殺技_敵_", "戦闘_敵_"))
    elsif stem.include?("戦闘_必殺技_")
      stems.push(stem.sub("戦闘_必殺技_", "戦闘_"))
    end
    # 敵方圖片：前期敵人缺檔 -> 後期「(改)」版，或相反
    more = []
    for st in stems
      if st.include?("戦闘_敵_") or st.include?("戦闘_必殺技_敵_")
        kai = "(改)"
        if st[-kai.size, kai.size] == kai
          more.push(st[0, st.size - kai.size])
        else
          more.push(st + kai)
        end
      end
    end
    stems += more
    # 色違い（例：「…(緑)」「…_赤」）缺檔 -> 改用原色版
    base = []
    for st in stems
      cur = st
      3.times do
        s2 = cur.sub(/\([^()]*\)\z/, "")
        s2 = cur.sub(/_(緑|赤|青|黄|桃|紫)\z/, "") if s2 == cur
        break if s2 == cur or s2 == ""
        base.push(s2) unless base.include?(s2)
        cur = s2
      end
    end
    stems += base
    # 我方圖片：缺檔 -> 改用同名角色的敵方版圖片（例如 17 號）
    extra = []
    for st in stems
      if st.include?("戦闘_") and !st.include?("戦闘_敵_") and !st.include?("必殺技")
        extra.push(st.sub("戦闘_", "戦闘_敵_"))
      end
    end
    stems += extra
    list = []
    for st in stems
      for p in PIC_PREFIXES
        n = p + st
        list.push(n) unless n == filename or list.include?(n)
      end
    end
    # 補做的圖片（檔名前面加「加強版_」）優先於其他系列的近似圖
    full = ["加強版_" + filename]
    for n in list
      full.push("加強版_" + n)
      full.push(n)
    end
    full
  end
end

class << Cache
  alias_method :kad_enh_picture, :picture unless method_defined?(:kad_enh_picture) or private_method_defined?(:kad_enh_picture)
  def picture(filename)
    r = KAD_ENH.pic_resolved
    if filename.is_a?(String) and r[filename] != nil
      return kad_enh_picture(r[filename]) if r[filename].is_a?(String)
      return r[filename]
    end
    begin
      return kad_enh_picture(filename)
    rescue StandardError => e
      raise e unless filename.is_a?(String)
      raise e unless e.message.to_s.include?("No such file")
      raise e unless KAD_ENH.pic_has_prefix?(filename)
      for n in KAD_ENH.pic_candidates(filename)
        begin
          bmp = kad_enh_picture(n)
          r[filename] = n
          KAD_ENH.log("圖片缺檔改用 " + filename + " -> " + n)
          return bmp
        rescue StandardError
        end
      end
      # 全部找不到：用透明圖避免當機（該角色該畫面不顯示）
      blank = Bitmap.new(384, 2000)
      r[filename] = blank
      KAD_ENH.log("圖片缺檔且無替代，改用透明圖 " + filename)
      return blank
    end
  end
end

#==============================================================================
# ■ 加強版修正（合成卡片配方全解鎖）
#==============================================================================
module KAD_ENH
  def self.unlock_card_recipes
    return unless $get_card_compo_recipe.is_a?(Array) and $card_compo_get_cha.is_a?(Array)
    for i in 0...$card_compo_get_cha.size
      next if $card_compo_get_cha[i] == nil
      $get_card_compo_recipe[i] = true if $get_card_compo_recipe[i] != true
    end
  end

  class << self
    alias_method :kad_enh_enforce_recipe, :enforce unless method_defined?(:kad_enh_enforce_recipe) or private_method_defined?(:kad_enh_enforce_recipe)
    def enforce
      kad_enh_enforce_recipe
      @recipe_tick = (@recipe_tick == nil ? 0 : @recipe_tick) + 1
      if @recipe_tick >= 60
        @recipe_tick = 0
        begin
          unlock_card_recipes
        rescue StandardError
        end
      end
    end
  end
end

class Scene_Db_card_compo_recipe
  alias_method :kad_enh_create_recipe_list, :create_get_card_compo_recipe_list unless method_defined?(:kad_enh_create_recipe_list) or private_method_defined?(:kad_enh_create_recipe_list)
  def create_get_card_compo_recipe_list
    begin
      KAD_ENH.unlock_card_recipes
    rescue StandardError
    end
    kad_enh_create_recipe_list
  end
end

#==============================================================================
# ■ 加強版修正（戰鬥演出防當機）
#   戰鬥動畫發生任何例外時，不再強制關閉遊戲，而是比照「按 B 略過演出」處理，
#   傷害與勝敗照常計算。缺少的音效檔也略過。
#==============================================================================
module KAD_ENH
  def self.safe_p(*args)
    log("戰鬥演出錯誤 " + args.join(" | "))
  end
end

class Scene_Db_Battle_Anime
  alias_method :kad_enh_battle_start, :battle_start unless method_defined?(:kad_enh_battle_start) or private_method_defined?(:kad_enh_battle_start)
  def battle_start
    begin
      kad_enh_battle_start
    rescue StandardError => e
      KAD_ENH.log("戰鬥演出略過 " + e.class.to_s + ": " + e.message.to_s + " 追蹤=" + e.backtrace[0, 4].inspect)
      begin
        chr_battle_anime_end
      rescue StandardError
      end
    end
  end
end

module Audio
  class << self
    [:se_play, :bgm_play, :me_play, :bgs_play].each do |m|
      next unless Audio.respond_to?(m)
      alias_method("kad_enh_" + m.to_s, m) unless method_defined?("kad_enh_" + m.to_s)
      define_method(m) do |*args|
        begin
          send("kad_enh_" + m.to_s, *args)
        rescue StandardError => e
          raise e unless e.message.to_s.include?("No such file")
          KAD_ENH.log("音效缺檔略過 " + args[0].to_s)
          nil
        end
      end
    end
  end
end

#==============================================================================
# ■ 加強版修正（筋斗雲編入角色的流派卡）
#   隊伍中有琪琪／龜仙人（龜）、巴達克（惑）、16號／17號（造）時，
#   我方卡片可抽到該流派，機率與其他可出現的流派相同。敵方卡片不受影響。
#==============================================================================
module KAD_ENH
  # 隊伍中「筋斗雲編入角色」所屬的流派編號（職業編號 - 1）
  SUPER_CLASS_ID = 9   # 職業 9＝「超」（超悟空 14、超悟飯 18、超貝吉塔 19、超特南克斯 20、超未來悟飯 26、超巴達克 32）
  def self.party_schools
    list = []
    begin
      if $partyc != nil
        for c in roster_all
          if $partyc.include?(c)
            base = (ROSTER_ALT[c] == nil ? c : ROSTER_ALT[c])
            next if $game_actors[base] == nil
            s = $game_actors[base].class_id - 1
            list.push(s) unless list.include?(s)
          end
        end
      end
      # 隊伍中有超級賽亞人型態（職業「超」）的角色時，加入「超」流派
      if $partyc != nil
        for c in $partyc
          next if c == nil or $game_actors[c] == nil
          if $game_actors[c].class_id == SUPER_CLASS_ID
            list.push(SUPER_CLASS_ID - 1) unless list.include?(SUPER_CLASS_ID - 1)
            break
          end
        end
      end
    rescue StandardError
      list = []
    end
    list
  end

  def self.card_range(n)
    r = $cardi_max
    if n == 0
      for s in party_schools
        r = s + 1 if s + 1 > r
      end
    end
    r
  end

  # 抽流派：在「原版本章節的流派範圍 0...$cardi_max」之外，只加入隊伍中筋斗雲編入角色的流派，
  # 每個流派機率相同（不會把範圍中間沒人使用的流派一起放進來）
  def self.pick_card_i(n)
    m = $cardi_max
    m = 1 unless m.is_a?(Integer) and m > 0
    pool = []
    for i in 0...m
      pool.push(i)
    end
    if n == 0
      for s in party_schools
        pool.push(s) unless pool.include?(s)
      end
    end
    pool[rand(pool.size)]
  end

  def self.adjust_noncardi(noncardi, n)
    return noncardi if n != 0 or noncardi == nil
    ps = party_schools
    return noncardi if ps.empty?
    noncardi - ps
  end
end

#==============================================================================
# ■ 加強版修正（筋斗雲編隊：劇情主要角色不會從名單消失）
#   原版在「未定義全員名單」的章節，會把所有不在名單內的角色從編隊候選中刪除，
#   加上筋斗雲額外角色後，悟空、比克等原本的隊員就會消失。
#   這裡保證：目前在隊伍中的角色，以及曾經在隊伍中出現過的角色，一律留在候選名單。
#==============================================================================
module KAD_ENH
  KNOWN_VAR = 4900

  def self.known_ids
    ids = []
    begin
      m = $game_variables[KNOWN_VAR]
      m = 0 unless m.is_a?(Integer)
      for i in 3..32
        ids.push(i) if (m >> i) & 1 == 1
      end
    rescue StandardError
    end
    ids
  end

  def self.remember_party
    return if $partyc == nil or $game_variables == nil
    m = $game_variables[KNOWN_VAR]
    m = 0 unless m.is_a?(Integer)
    old = m
    for c in $partyc
      m |= (1 << c) if c.is_a?(Integer) and c >= 3 and c <= 32
    end
    $game_variables[KNOWN_VAR] = m if m != old
  end

  class << self
    alias_method :kad_enh_enforce_known, :enforce unless method_defined?(:kad_enh_enforce_known) or private_method_defined?(:kad_enh_enforce_known)
    def enforce
      kad_enh_enforce_known
      @known_tick = (@known_tick == nil ? 0 : @known_tick) + 1
      if @known_tick >= 30
        @known_tick = 0
        begin
          remember_party if party_scene_ok? and $scene != nil
        rescue StandardError
        end
      end
    end
  end
end

module Share
  alias_method :kad_enh_update_party_del_list, :update_party_del_list unless method_defined?(:kad_enh_update_party_del_list) or private_method_defined?(:kad_enh_update_party_del_list)
  def update_party_del_list
    kad_enh_update_party_del_list
    begin
      KAD_ENH.remember_party
      keep = ($partyc == nil ? [] : $partyc.dup)
      keep += KAD_ENH.known_ids unless KAD_ENH.scenario_defined
      keep += KAD_ENH.roster_all
      $party_del_list = $party_del_list - keep
    rescue StandardError
    end
  end
end

#==============================================================================
# ■ 加強版修正（必殺技／組合技演出：找不到對應動畫時改用其他系列的動畫）
#   Z1 的演出程式只有 104 種招式有動畫，其餘招式會一直空轉到按取消為止。
#   現在依「該系列有沒有這個招式的動畫」，改用 Z2／Z3 的動畫。
#==============================================================================
module KAD_ENH
  ANIM_LABELS = [
    {11 => true, 12 => true, 13 => true, 14 => true, 15 => true, 16 => true, 17 => true, 28 => true, 41 => true, 42 => true, 43 => true, 44 => true, 45 => true, 46 => true, 47 => true, 48 => true, 49 => true, 50 => true, 56 => true, 57 => true, 61 => true, 71 => true, 72 => true, 73 => true, 74 => true, 81 => true, 82 => true, 83 => true, 91 => true, 92 => true, 93 => true, 94 => true, 101 => true, 102 => true, 103 => true, 111 => true, 112 => true, 113 => true, 114 => true, 169 => true, 170 => true, 171 => true, 173 => true, 174 => true, 235 => true, 236 => true, 238 => true, 239 => true, 311 => true, 312 => true, 313 => true, 314 => true, 315 => true, 316 => true, 317 => true, 318 => true, 319 => true, 320 => true, 321 => true, 322 => true, 323 => true, 324 => true, 325 => true, 326 => true, 328 => true, 329 => true, 330 => true, 331 => true, 332 => true, 333 => true, 334 => true, 335 => true, 336 => true, 338 => true, 339 => true, 340 => true, 383 => true, 394 => true, 469 => true, 472 => true, 473 => true, 474 => true, 475 => true, 595 => true, 596 => true, 597 => true, 598 => true, 599 => true, 600 => true, 711 => true, 714 => true, 715 => true, 716 => true, 717 => true, 718 => true, 719 => true, 720 => true, 721 => true, 740 => true, 749 => true, 758 => true, 761 => true, 762 => true, 829 => true},
    {11 => true, 12 => true, 13 => true, 15 => true, 16 => true, 17 => true, 28 => true, 29 => true, 30 => true, 36 => true, 41 => true, 43 => true, 44 => true, 45 => true, 46 => true, 56 => true, 57 => true, 62 => true, 71 => true, 72 => true, 73 => true, 74 => true, 81 => true, 82 => true, 83 => true, 91 => true, 92 => true, 93 => true, 94 => true, 101 => true, 102 => true, 103 => true, 111 => true, 112 => true, 113 => true, 114 => true, 131 => true, 133 => true, 134 => true, 151 => true, 152 => true, 153 => true, 154 => true, 155 => true, 157 => true, 158 => true, 159 => true, 161 => true, 162 => true, 179 => true, 180 => true, 235 => true, 236 => true, 238 => true, 239 => true, 256 => true, 257 => true, 258 => true, 259 => true, 261 => true, 265 => true, 266 => true, 267 => true, 269 => true, 272 => true, 275 => true, 276 => true, 277 => true, 278 => true, 280 => true, 283 => true, 284 => true, 285 => true, 286 => true, 288 => true, 341 => true, 342 => true, 343 => true, 344 => true, 345 => true, 346 => true, 347 => true, 348 => true, 349 => true, 350 => true, 351 => true, 352 => true, 353 => true, 354 => true, 355 => true, 356 => true, 357 => true, 359 => true, 360 => true, 361 => true, 362 => true, 363 => true, 364 => true, 365 => true, 366 => true, 367 => true, 368 => true, 369 => true, 370 => true, 371 => true, 372 => true, 373 => true, 374 => true, 375 => true, 376 => true, 377 => true, 378 => true, 379 => true, 380 => true, 381 => true, 382 => true, 384 => true, 385 => true, 386 => true, 387 => true, 388 => true, 389 => true, 390 => true, 391 => true, 392 => true, 393 => true, 476 => true, 477 => true, 478 => true, 479 => true, 634 => true, 635 => true, 636 => true, 637 => true, 639 => true, 640 => true, 642 => true, 643 => true, 644 => true, 646 => true, 647 => true, 649 => true, 650 => true, 654 => true, 655 => true, 656 => true, 657 => true, 658 => true, 660 => true, 661 => true, 663 => true, 664 => true, 665 => true, 667 => true, 668 => true, 670 => true, 671 => true, 704 => true, 705 => true, 711 => true, 713 => true, 714 => true, 715 => true, 716 => true, 717 => true, 718 => true, 719 => true, 720 => true, 721 => true, 723 => true, 724 => true, 732 => true, 735 => true, 740 => true, 742 => true, 743 => true, 744 => true, 745 => true, 746 => true, 747 => true, 749 => true, 752 => true, 758 => true, 761 => true, 762 => true, 766 => true, 767 => true, 768 => true, 769 => true, 775 => true, 776 => true, 777 => true, 778 => true, 814 => true, 815 => true, 816 => true, 819 => true, 829 => true, 886 => true},
    {11 => true, 12 => true, 13 => true, 15 => true, 16 => true, 17 => true, 28 => true, 29 => true, 36 => true, 37 => true, 39 => true, 41 => true, 42 => true, 43 => true, 44 => true, 45 => true, 46 => true, 49 => true, 50 => true, 56 => true, 57 => true, 58 => true, 62 => true, 63 => true, 64 => true, 69 => true, 71 => true, 72 => true, 73 => true, 74 => true, 75 => true, 81 => true, 82 => true, 83 => true, 84 => true, 85 => true, 91 => true, 92 => true, 93 => true, 94 => true, 95 => true, 101 => true, 102 => true, 103 => true, 104 => true, 105 => true, 111 => true, 112 => true, 113 => true, 114 => true, 117 => true, 131 => true, 133 => true, 134 => true, 135 => true, 140 => true, 143 => true, 151 => true, 152 => true, 153 => true, 154 => true, 155 => true, 156 => true, 157 => true, 158 => true, 159 => true, 161 => true, 162 => true, 165 => true, 168 => true, 181 => true, 182 => true, 183 => true, 184 => true, 186 => true, 187 => true, 188 => true, 191 => true, 195 => true, 201 => true, 202 => true, 203 => true, 204 => true, 208 => true, 211 => true, 212 => true, 213 => true, 218 => true, 221 => true, 222 => true, 223 => true, 224 => true, 225 => true, 227 => true, 235 => true, 236 => true, 238 => true, 239 => true, 240 => true, 246 => true, 247 => true, 248 => true, 250 => true, 251 => true, 252 => true, 255 => true, 256 => true, 257 => true, 258 => true, 259 => true, 260 => true, 261 => true, 265 => true, 266 => true, 267 => true, 269 => true, 270 => true, 272 => true, 275 => true, 276 => true, 277 => true, 278 => true, 279 => true, 280 => true, 283 => true, 284 => true, 285 => true, 286 => true, 287 => true, 288 => true, 298 => true, 311 => true, 312 => true, 313 => true, 314 => true, 317 => true, 318 => true, 319 => true, 331 => true, 332 => true, 333 => true, 334 => true, 335 => true, 336 => true, 337 => true, 338 => true, 339 => true, 340 => true, 342 => true, 343 => true, 344 => true, 345 => true, 346 => true, 347 => true, 348 => true, 349 => true, 350 => true, 353 => true, 354 => true, 355 => true, 356 => true, 357 => true, 359 => true, 360 => true, 361 => true, 362 => true, 363 => true, 364 => true, 365 => true, 366 => true, 367 => true, 380 => true, 381 => true, 382 => true, 384 => true, 385 => true, 386 => true, 387 => true, 388 => true, 389 => true, 390 => true, 391 => true, 392 => true, 393 => true, 395 => true, 396 => true, 397 => true, 398 => true, 399 => true, 400 => true, 401 => true, 402 => true, 403 => true, 404 => true, 405 => true, 406 => true, 407 => true, 408 => true, 409 => true, 410 => true, 411 => true, 412 => true, 413 => true, 414 => true, 415 => true, 416 => true, 417 => true, 418 => true, 419 => true, 420 => true, 421 => true, 422 => true, 423 => true, 424 => true, 425 => true, 426 => true, 427 => true, 429 => true, 430 => true, 431 => true, 432 => true, 433 => true, 434 => true, 435 => true, 438 => true, 439 => true, 440 => true, 441 => true, 442 => true, 443 => true, 444 => true, 445 => true, 446 => true, 447 => true, 448 => true, 449 => true, 450 => true, 451 => true, 452 => true, 453 => true, 454 => true, 455 => true, 456 => true, 457 => true, 458 => true, 460 => true, 461 => true, 462 => true, 463 => true, 464 => true, 465 => true, 466 => true, 469 => true, 471 => true, 472 => true, 473 => true, 474 => true, 475 => true, 480 => true, 481 => true, 482 => true, 483 => true, 484 => true, 485 => true, 486 => true, 487 => true, 488 => true, 489 => true, 490 => true, 491 => true, 492 => true, 493 => true, 494 => true, 495 => true, 496 => true, 497 => true, 498 => true, 499 => true, 502 => true, 503 => true, 504 => true, 505 => true, 506 => true, 507 => true, 508 => true, 509 => true, 510 => true, 511 => true, 512 => true, 513 => true, 514 => true, 515 => true, 516 => true, 518 => true, 519 => true, 520 => true, 521 => true, 522 => true, 524 => true, 525 => true, 526 => true, 527 => true, 528 => true, 529 => true, 531 => true, 532 => true, 533 => true, 534 => true, 536 => true, 537 => true, 538 => true, 539 => true, 540 => true, 541 => true, 542 => true, 543 => true, 545 => true, 546 => true, 547 => true, 548 => true, 549 => true, 550 => true, 552 => true, 553 => true, 554 => true, 555 => true, 556 => true, 557 => true, 558 => true, 559 => true, 560 => true, 561 => true, 562 => true, 563 => true, 564 => true, 565 => true, 566 => true, 567 => true, 568 => true, 569 => true, 570 => true, 571 => true, 572 => true, 573 => true, 574 => true, 575 => true, 576 => true, 577 => true, 578 => true, 579 => true, 580 => true, 581 => true, 582 => true, 583 => true, 584 => true, 585 => true, 586 => true, 587 => true, 588 => true, 589 => true, 590 => true, 591 => true, 592 => true, 593 => true, 594 => true, 596 => true, 597 => true, 598 => true, 599 => true, 600 => true, 601 => true, 602 => true, 603 => true, 604 => true, 605 => true, 606 => true, 607 => true, 608 => true, 609 => true, 610 => true, 611 => true, 612 => true, 613 => true, 614 => true, 615 => true, 616 => true, 617 => true, 618 => true, 619 => true, 620 => true, 621 => true, 622 => true, 623 => true, 624 => true, 625 => true, 626 => true, 627 => true, 628 => true, 629 => true, 630 => true, 631 => true, 632 => true, 633 => true, 634 => true, 635 => true, 636 => true, 637 => true, 639 => true, 642 => true, 643 => true, 644 => true, 646 => true, 647 => true, 649 => true, 650 => true, 652 => true, 653 => true, 654 => true, 655 => true, 656 => true, 657 => true, 658 => true, 660 => true, 661 => true, 663 => true, 664 => true, 665 => true, 667 => true, 668 => true, 670 => true, 671 => true, 672 => true, 673 => true, 674 => true, 675 => true, 677 => true, 678 => true, 679 => true, 681 => true, 682 => true, 685 => true, 686 => true, 687 => true, 688 => true, 689 => true, 690 => true, 691 => true, 692 => true, 693 => true, 695 => true, 696 => true, 697 => true, 698 => true, 699 => true, 700 => true, 702 => true, 703 => true, 704 => true, 705 => true, 711 => true, 713 => true, 714 => true, 715 => true, 716 => true, 717 => true, 718 => true, 719 => true, 720 => true, 721 => true, 722 => true, 723 => true, 724 => true, 726 => true, 728 => true, 729 => true, 730 => true, 732 => true, 733 => true, 735 => true, 736 => true, 737 => true, 738 => true, 739 => true, 740 => true, 742 => true, 743 => true, 744 => true, 745 => true, 746 => true, 747 => true, 748 => true, 749 => true, 750 => true, 751 => true, 752 => true, 753 => true, 754 => true, 755 => true, 756 => true, 757 => true, 758 => true, 759 => true, 760 => true, 761 => true, 762 => true, 764 => true, 765 => true, 766 => true, 767 => true, 768 => true, 769 => true, 770 => true, 771 => true, 772 => true, 773 => true, 774 => true, 775 => true, 776 => true, 777 => true, 778 => true, 779 => true, 780 => true, 781 => true, 782 => true, 783 => true, 784 => true, 785 => true, 786 => true, 787 => true, 788 => true, 789 => true, 790 => true, 791 => true, 792 => true, 793 => true, 794 => true, 795 => true, 796 => true, 797 => true, 798 => true, 799 => true, 800 => true, 801 => true, 802 => true, 803 => true, 804 => true, 805 => true, 806 => true, 807 => true, 808 => true, 809 => true, 810 => true, 811 => true, 812 => true, 813 => true, 814 => true, 815 => true, 816 => true, 817 => true, 818 => true, 819 => true, 820 => true, 821 => true, 822 => true, 823 => true, 824 => true, 825 => true, 828 => true, 829 => true, 830 => true, 831 => true, 832 => true, 833 => true, 834 => true, 835 => true, 837 => true, 838 => true, 839 => true, 840 => true, 841 => true, 842 => true, 843 => true, 844 => true, 845 => true, 846 => true, 847 => true, 849 => true, 850 => true, 851 => true, 852 => true, 853 => true, 854 => true, 855 => true, 856 => true, 857 => true, 858 => true, 859 => true, 860 => true, 861 => true, 862 => true, 863 => true, 864 => true, 865 => true, 866 => true, 867 => true, 868 => true, 869 => true, 870 => true, 871 => true, 872 => true, 873 => true, 874 => true, 875 => true, 876 => true, 877 => true, 878 => true, 879 => true, 880 => true, 881 => true, 882 => true, 883 => true, 884 => true, 885 => true, 886 => true, 887 => true, 889 => true}
  ]
  # Z1 的演出程式裡，下列招式的分支是空的（原作未實作），不可算「有動畫」
  [13, 14, 42, 47, 48, 49, 50].each { |k| ANIM_LABELS[0].delete(k) }
  GENERIC_ANIM = 12

  def self.anim_known?(label)
    for s in ANIM_LABELS
      return true if s[label]
    end
    false
  end

  def self.anim_label(label)
    return label unless label.is_a?(Integer) and label >= 11
    return label if anim_known?(label)
    GENERIC_ANIM
  end

  def self.anim_progress(p, label)
    p = 0 unless p.is_a?(Integer)
    p = 2 if p > 2
    p = 0 if p < 0
    return p if ANIM_LABELS[p][label]
    for q in (p + 1)..2
      return q if ANIM_LABELS[q][label]
    end
    for q in 0...p
      return q if ANIM_LABELS[q][label]
    end
    p
  end
end

#==============================================================================
# ■ 加強版修正（開局全解鎖：必殺技、組合技、固有／追加技能、熟練度 999）
#   取代原本寫在 Save 內的數值。遊戲資料載入完成、進入地圖後，每個新遊戲／讀檔補一次。
#==============================================================================
module KAD_ENH
  GRANT_SKILLS = {3 => [1, 2, 5, 6, 7, 18, 19, 29, 251], 4 => [31, 32, 33, 34, 35, 36, 39, 40, 41], 5 => [31, 46, 47, 48, 52, 59, 51], 6 => [61, 62, 63, 64, 65], 7 => [71, 72, 73, 74, 75], 8 => [81, 82, 83, 84, 85], 9 => [91, 92, 93, 94, 95], 10 => [101, 102, 103, 104, 107], 12 => [121, 123, 124, 125, 133, 251], 14 => [1, 2, 5, 6, 7, 26, 27, 18, 19, 251], 15 => [141, 142, 143, 144, 145, 146], 16 => [147, 148, 149, 151, 152, 158, 159, 160, 161, 163, 251], 17 => [171, 172, 173, 174, 176, 177, 178, 181, 185, 251], 18 => [31, 46, 47, 48, 52, 53, 54, 59, 251], 19 => [121, 123, 124, 125, 130, 251], 20 => [171, 172, 173, 174, 176, 177, 178, 181, 251], 21 => [191, 192, 193, 194, 198], 22 => [201, 202, 203, 208], 23 => [211, 212, 213, 214, 215, 216], 24 => [225, 226, 228, 229, 230], 25 => [236, 237, 238, 240, 241, 245, 251], 26 => [236, 237, 238, 240, 241, 242, 251], 27 => [246, 247, 248, 249, 250, 251], 28 => [255, 256, 257, 259, 260, 262], 29 => [265, 266, 267, 268, 269, 270], 30 => [273, 274, 275, 276, 277, 278], 32 => [147, 148, 149, 151, 152, 155, 159, 160, 161, 163, 251]}
  TYPICAL_SLOTS = {3 => [94, 154, 106], 4 => [35, 106, 34], 5 => [172, 94, 106], 6 => [106, 124, 34], 7 => [106, 112, 34], 8 => [106, 166, 34], 9 => [106, 136, 34], 10 => [202, 190, 34], 12 => [429, 94, 130], 14 => [100, 154, 106], 15 => [12, 124, 34], 16 => [8, 100, 154], 17 => [344, 94, 106], 18 => [172, 100, 106], 19 => [429, 100, 130], 20 => [344, 94, 106], 21 => [425, 130, 0], 22 => [425, 130, 0], 23 => [427, 425, 154], 24 => [695, 106, 136], 25 => [362, 94, 106], 26 => [362, 100, 106], 27 => [100, 88, 154], 28 => [100, 88, 130], 29 => [100, 88, 154], 30 => [100, 88, 154], 32 => [8, 100, 154]}
  LEVEL_IDS = [1, 2, 5, 6, 7, 18, 19, 26, 27, 29, 31, 32, 33, 34, 35, 36, 39, 40, 41, 46, 47, 48, 51, 52, 53, 54, 59, 61, 62, 63, 64, 65, 71, 72, 73, 74, 75, 81, 82, 83, 84, 85, 91, 92, 93, 94, 95, 101, 102, 103, 104, 107, 121, 123, 124, 125, 130, 133, 141, 142, 143, 144, 145, 146, 147, 148, 149, 151, 152, 155, 158, 159, 160, 161, 163, 171, 172, 173, 174, 176, 177, 178, 181, 185, 191, 192, 193, 194, 198, 201, 202, 203, 208, 211, 212, 213, 214, 215, 216, 225, 226, 228, 229, 230, 236, 237, 238, 240, 241, 242, 245, 246, 247, 248, 249, 250, 251, 255, 256, 257, 259, 260, 262, 265, 266, 267, 268, 269, 270, 273, 274, 275, 276, 277, 278, 701, 703, 704, 705, 706, 707, 708, 709, 710, 711, 712, 713, 714, 716, 718, 719, 720, 721, 722, 723, 725, 726, 727, 728, 729, 730, 732, 733, 734, 735, 736, 737, 738, 739, 740, 741, 742, 743, 744, 745, 746, 747, 748, 749, 750, 751, 752, 754, 755, 756, 757, 758, 759, 760, 761, 762, 763, 764, 765, 766, 767, 768, 769, 770, 771, 772, 773, 774, 775, 776, 777, 778, 779, 780, 781, 782, 783, 784, 785, 786, 787, 788, 789, 790, 791, 792, 793, 794, 795, 796, 797, 798, 799, 800, 801, 802, 803, 804, 805, 806, 807, 808, 809, 810, 811, 812, 813, 814, 815, 816, 817, 818, 819, 820, 821, 822, 823, 824, 825, 826, 827, 828, 829, 830, 831, 832, 833, 834, 835, 836, 837, 838, 839, 840, 841, 842, 843, 844, 845, 846, 847, 848, 849, 850, 851, 852, 853, 854, 855, 856, 857, 858, 859, 860, 861, 862, 863, 864, 865, 866, 867, 868, 869, 870, 871, 872, 873, 874, 875, 876, 877, 878, 879]
  UNLOCK_SWITCHES = [203, 205, 207, 209, 211, 213, 215, 217, 221, 223, 225, 227, 229, 231, 233, 235, 237, 239, 241, 243, 245, 247, 249, 251, 253, 255, 257, 259, 261, 263, 265, 267, 269, 271, 273, 275, 277, 279, 281, 283, 285, 287, 289, 291, 293, 299, 301, 303, 305, 307, 309, 311, 313, 315, 317, 319, 321, 323, 325, 327, 329, 331, 333, 335, 337, 339, 341, 343, 345, 347, 349, 351, 353, 355, 357, 603, 605, 607, 609, 611, 613, 615, 617, 619, 621, 623, 625, 627, 629, 631, 633, 635, 702, 902, 904, 906, 908, 910, 912, 914, 916, 918, 920, 922, 924, 926, 928, 930, 932, 934, 936, 938, 940, 942, 944, 946, 948, 950, 952, 954, 956, 958, 960, 962, 964, 966, 968, 970, 972, 974, 976, 978, 980, 982, 984, 986, 988, 990, 992, 994, 996, 998, 1000, 1002, 1004, 1006, 1008, 1010, 1012, 1014, 1016, 1018, 1020, 1022, 1024, 1026, 1028, 1030, 1032, 1034, 1036, 1038, 1040, 1042, 1044, 1046, 1048, 1050, 1052, 1054, 1056, 1058, 1060, 1062, 1064, 1066, 1068, 1070, 1072, 1074, 1076, 1078, 1080, 1082, 1084, 1086, 1088, 1090, 1092, 1094]
  ACTOR_RANGE = (3..32)

  def self.grant_ready?
    return false if $game_actors == nil or $game_switches == nil or $data_actors == nil
    return false unless $cha_skill_level.is_a?(Array) and $cha_skill_spval.is_a?(Array)
    return false unless $cha_skill_set_flag.is_a?(Array) and $cha_skill_get_flag.is_a?(Array)
    return false unless $cha_typical_skill.is_a?(Array) and $cha_add_skill.is_a?(Array)
    return false unless $skill_set_get_num.is_a?(Array) and $cha_add_skill_set_num.is_a?(Array)
    return false unless $cha_upgrade_skill_no.is_a?(Array) and $cha_upgrade_skill_no.size > 0
    true
  end

  def self.grant_all
    n = $cha_upgrade_skill_no.size
    # 1. 必殺技、組合技的開關
    begin
      for s in UNLOCK_SWITCHES
        $game_switches[s] = true if $game_switches[s] != true
      end
    rescue StandardError
      log("開局解鎖失敗：開關")
    end
    # 2. 各角色學會所有必殺技
    begin
      GRANT_SKILLS.each do |a, list|
        next if $data_actors[a] == nil
        actor = $game_actors[a]
        next if actor == nil
        for id in list
          actor.learn_skill(id) if $data_skills[id] != nil
        end
      end
    rescue StandardError
      log("開局解鎖失敗：必殺技")
    end
    # 3. 必殺技、組合技使用次數（熟練度）999
    begin
      top = LEVEL_IDS.max
      while $cha_skill_level.size <= top
        $cha_skill_level.push(nil)
      end
      for id in LEVEL_IDS
        cur = $cha_skill_level[id]
        $cha_skill_level[id] = LEVEL_MIN if cur == nil or cur < LEVEL_MIN
      end
    rescue StandardError
      log("開局解鎖失敗：熟練度")
    end
    # 4. 固有技能（最高等級）、追加技能欄位、SP、旗標
    begin
      for a in ACTOR_RANGE
        next if $data_actors[a] == nil
        typ = $cha_typical_skill[a]
        typ = [0, 0, 0] unless typ.is_a?(Array)
        # 固有技能不在讀檔時改寫（預設組合只在第一次套用，見「固有／追加技能預設」）
        $cha_typical_skill[a] = typ
        add = $cha_add_skill[a]
        add = [0] unless add.is_a?(Array)
        add.push(0) while add.size < 3
        $cha_add_skill[a] = add
        $cha_add_skill_set_num[a] = 3
        $cha_skill_spval[a] = Array.new(n, 99999)
        sf = $cha_skill_set_flag[a]
        sf = [] unless sf.is_a?(Array)
        sf = sf[0, n] if sf.size > n
        sf.push(0) while sf.size < n
        for x in typ
          sf[x] = 1 if x.is_a?(Integer) and x >= 0 and x < n
        end
        sf[0] = 1
        $cha_skill_set_flag[a] = sf
        $cha_skill_get_flag[a] = Array.new(n, 1)
      end
      for k in 0...$skill_set_get_num.size
        r = $skill_set_get_num[k]
        r = [] unless r.is_a?(Array)
        r = r[0, n] if r.size > n
        r.push(0) while r.size < n
        for i in 0...n
          r[i] = 1 if r[i] == nil or r[i] < 1
        end
        $skill_set_get_num[k] = r
      end
    rescue StandardError
      log("開局解鎖失敗：固有／追加技能")
    end
    log("開局全解鎖完成")
  end

  class << self
    alias_method :kad_enh_enforce_grant, :enforce unless method_defined?(:kad_enh_enforce_grant) or private_method_defined?(:kad_enh_enforce_grant)
    def enforce
      kad_enh_enforce_grant
      begin
        if $game_actors != nil and @grant_key != $game_actors.object_id and $scene != nil and $scene.class.to_s == "Scene_Map"
          if grant_ready?
            @grant_key = $game_actors.object_id
            grant_all
          end
        end
      rescue StandardError
      end
      begin
        @guard_tick = 0 if @guard_tick == nil
        # 只在地圖畫面補學技能（劇情事件遺忘技能都發生在地圖）；戰鬥、小遊戲、各選單場景一律不動
        if $scene != nil and $scene.class.to_s == "Scene_Map"
          @guard_tick += 1
        end
        if @guard_tick >= 10
          @guard_tick = 0
          regrant_skills
        end
      rescue StandardError
      end
    end

    # 共通事件「必殺技設定」會依劇情進度讓角色遺忘技能（例如巴達克的超賽變身），這裡定期補回
    def regrant_skills
      return if @grant_key == nil or $game_actors == nil or $game_actors.object_id != @grant_key
      return if $data_actors == nil or $data_skills == nil
      $game_switches[595] = true if $game_switches != nil and $game_switches[595] != true
      GRANT_SKILLS.each do |a, list|
        next if $data_actors[a] == nil
        actor = $game_actors[a]
        next if actor == nil
        ape = oozaru_now?(a)
        for id in list
          next if $data_skills[id] == nil
          # 大猿狀態中，原版會讓角色暫時忘記的招式不要補回
          next if ape and (KAD_ENH::OOZ_TRANSFORM_SKILLS.include?(id) or (OOZARU_FORGET[a] != nil and OOZARU_FORGET[a].include?(id)))
          next if KAD_ENH.ssj2_hidden?(a, id)
          actor.learn_skill(id)
        end
        if KAD_ENH.ssj2_hidden?(a, 59) and $data_skills[59] != nil and actor.skill_learn?($data_skills[59])
          actor.forget_skill(59)
        end
      end
    end

    # 大猿狀態中只暫時移除「大猿變身」技能本身，其他招式全部保留
    OOZARU_FORGET = {27 => [251], 28 => [262], 29 => [270], 30 => [278], 5 => [51]}
    OOZARU_INDEX  = {27 => 1, 28 => 2, 29 => 3, 30 => 4}
    def oozaru_now?(a)
      KAD_ENH.respond_to?(:oozaru?) ? KAD_ENH.oozaru?(a) : false
    rescue StandardError
      false
    end
  end
end

# 巴達克(超)(角色29列)頭像：Z1/Z2 臉圖表該列為空白，改用 Z3 臉圖表同位置的圖
module Share
  alias_method :kad_enh_set_character_face, :set_character_face unless method_defined?(:kad_enh_set_character_face) or private_method_defined?(:kad_enh_set_character_face)
  def set_character_face(column, row, *args)
    rect, picture = kad_enh_set_character_face(column, row, *args)
    begin
      if row == 29
        if picture.is_a?(String)
          unless picture =~ /Z3_/
            picture = "Z3_顔味方"
            rect = Rect.new(column * 64, 64 * 29, 64, 64)
          end
        elsif picture.is_a?(Bitmap)
          if $game_variables[40] != 2
            picture = Cache.picture("Z3_顔味方")
            rect = Rect.new(column * 64, 64 * 29, 64, 64)
          end
        end
      end
    rescue StandardError
    end
    # ZG 章節臉圖表：龜仙人(列21)整列空白、巴達克(列13)受傷臉(第2欄)空白 -> 改用 Z3 臉圖表同位置
    begin
      if $game_variables[40] == 3 and (row == 21 or (row == 13 and column == 1) or (row == 12 and column == 1))
        if picture.is_a?(String)
          if picture == "ZG_顔味方"
            picture = "Z3_顔味方"
            rect = Rect.new(column * 64, 64 * row, 64, 64)
          end
        elsif picture.is_a?(Bitmap)
          if picture.equal?(Cache.picture("ZG_顔味方"))
            picture = Cache.picture("Z3_顔味方")
            rect = Rect.new(column * 64, 64 * row, 64, 64)
          end
        end
      end
    rescue StandardError
    end
    return rect, picture
  end
end

#==============================================================================
# ■ 加強版修正（16號「全功率地獄閃光」）
#   1. 演出：依序播放 地獄飛拳(224)→大能量波(223)→地獄閃光(225)，最後一段才進入傷害判定
#   2. 傷害：技能 216 原本威力為 0，改為地獄閃光(215)的 2 倍
#==============================================================================
module KAD_ENH
  # 串連演出：原本沒有動畫（或動畫未完成）的招式／組合技，依序播放其他招式的動畫
  #  226＝16號 フルパワーヘルズフラッシュ
  #  848＝戦場の女神(チチ＋18號＋セリパ)、872＝弟子コンビアタック(未來悟飯＋若者)、
  #  874＝あっちいってけろ改(ヤムチャ＋チチ)、885＝師弟アタック？(悟飯＋若者)
  CHAIN_ANIM = { 226 => [224, 223, 225], 731 => [75, 204, 729], 848 => [114, 203, 267], 872 => [247, 153], 874 => [85, 117], 885 => [57, 153] }
  # 組合技各段落顯示的角色（對應 CHAIN_ANIM 的順序）
  CHAIN_ACTOR = { 731 => [6, 21, 0], 848 => [10, 21, 28], 872 => [26, 15], 874 => [7, 10], 885 => [18, 15] }
  FULLPOWER_SKILL = 216
  BASE_SKILL = 215

  def self.chain_label(scene, label)
    begin
      if scene.instance_variable_get(:@kad_chain) == nil
        list = CHAIN_ANIM[label]
        return label if list == nil
        for l in list
          return label unless anim_known?(l)
        end
        scene.instance_variable_set(:@kad_chain, list)
        scene.instance_variable_set(:@kad_chain_src, label)
        scene.instance_variable_set(:@kad_chain_stage, 0)
      end
      list = scene.instance_variable_get(:@kad_chain)
      st = scene.instance_variable_get(:@kad_chain_stage)
      st = 0 unless st.is_a?(Integer) and st >= 0 and st < list.size
      acts = CHAIN_ACTOR[scene.instance_variable_get(:@kad_chain_src)]
      if acts != nil and acts[st] == 0
        # 0：此段改回原本的人物（例如組合技本身的演出），不沿用前一段指定的角色
        scene.instance_variable_set(:@btl_ani_cha_chg_no, 0)
      elsif acts != nil and acts[st].is_a?(Integer) and $data_actors != nil and $data_actors[acts[st]] != nil
        scene.instance_variable_set(:@btl_ani_cha_chg_no, acts[st])
      end
      return list[st]
    rescue StandardError
      scene.instance_variable_set(:@kad_chain, nil)
      return label
    end
  end

  # 新增組合技「曖昧愛愛氣圓斬」（克林＋18 號；克林氣圓裂斬 65＋18 號氣圓斬 194；敵方全體）
  # 借用資料庫中未使用的組合技欄位 721（原為廢案「ボツ…」），在記憶體中改寫。
  # 威力：組合技本身基礎值 = 兩招基礎值總和的 0.5 倍，遊戲會再加上兩招各自的威力，合計 1.5 倍；
  #       熟練度加成照原版另外加算，不放大。
  AIAI_SKILL = 721
  AIAI_NAME  = "曖昧愛愛氣圓斬"
  def self.install_combo_skills
    return if $data_skills == nil
    return if @aiai_data.equal?($data_skills)
    base = $data_skills[719]
    a = $data_skills[65]
    b = $data_skills[194]
    tgt = $data_skills[AIAI_SKILL]
    return if base == nil or a == nil or b == nil or tgt == nil
    return unless tgt.element_set.is_a?(Array) and tgt.element_set.include?(33)
    sk = Marshal.load(Marshal.dump(base))
    sk.id = AIAI_SKILL
    sk.name = AIAI_NAME
    sk.description = AIAI_NAME
    sk.scope = 2
    sk.base_damage = ((a.base_damage + b.base_damage) * 0.5).ceil
    $data_skills[AIAI_SKILL] = sk
    @aiai_data = $data_skills
  end

  # 「曖昧愛愛氣圓斬」使用次數（熟練度）至少 999，與其他必殺技／組合技一致（舊存檔也會補上）
  def self.raise_aiai_level
    lv = $cha_skill_level
    return unless lv.is_a?(Array)
    lv.push(nil) while lv.size <= AIAI_SKILL
    cur = lv[AIAI_SKILL]
    lv[AIAI_SKILL] = LEVEL_MIN if cur == nil or (cur.is_a?(Integer) and cur < LEVEL_MIN)
  end

  def self.tweak_skills
    return if $data_skills == nil
    a = $data_skills[BASE_SKILL]
    b = $data_skills[FULLPOWER_SKILL]
    return if a == nil or b == nil
    # 資料表（加強版_Skills.rvdata）已直接設定全功率地獄閃光＝600；
    # 只有在使用沒換過的原版 Skills.rvdata（傷害為 0）時才補上，避免覆蓋你指定的數值
    b.base_damage = 600 if b.base_damage <= 0
  end
end

module KAD_ENH
  class << self
    alias_method :kad_enh_enforce_fp, :enforce unless method_defined?(:kad_enh_enforce_fp) or private_method_defined?(:kad_enh_enforce_fp)
    def enforce
      kad_enh_enforce_fp
      begin
        tweak_skills
        install_combo_skills
        raise_aiai_level
      rescue StandardError
      end
    end
  end
end

#==============================================================================
# ■ 加強版修正（地圖小人：隊長沒有專屬圖樣時，不再誤顯示成餃子）
#   地圖上的主角是「依變數42＝隊長編號切換頁面」的事件，多數地圖只定義到 3～9 號，
#   14(超悟空)、10(琪琪)、16/32(巴達克)、22/23(17/16號)、24(龜仙人)等沒有頁面，
#   會落到最後一頁(9號＝餃子)。這裡改用「最接近的既有頁面」，再換成該角色自己的圖樣。
#==============================================================================
module KAD_ENH
  LEADER_VAR = 42
  LEADER_GFX = {
    10 => [['加強版_chara4', 2]], 12 => ['chara2', 7], 14 => ['chara3', 2], 
    16 => ['chara1', 7], 17 => ['chara3', 0], 18 => ['chara3', 2], 19 => ['chara3', 2],
    20 => ['chara3', 1], 22 => [['加強版_chara4', 0]], 23 => [['加強版_chara4', 1]],
    24 => [['加強版_chara4', 3]], 25 => ['chara3', 4],
    # 26(未來悟飯超)：原版地圖頁面與 25 共用 chara3 第5格（chara3 第6格是別人的組合圖，不能用）；新圖為同一張圖頭髮改金色
    26 => [['加強版_chara5', 5], ['chara3', 4]],
    32 => [['加強版_chara4', 4], ['chara1', 7]],
    # 18號、托馬、賽莉帕、特特波、潘布金：原版只在外傳地圖(33號以後)有專屬頁面，且用「固定朝向的組合圖」
    # （同一格圖依朝向放不同角色），改成 4 方向都相同的新圖，其他地圖才能正常顯示
    21 => [['加強版_chara5', 0]],
    27 => [['加強版_chara5', 1]], 28 => [['加強版_chara5', 2]],
    29 => [['加強版_chara5', 3]], 30 => [['加強版_chara5', 4]],
    # 若者：原版只有部分地圖有專屬頁面，且是「固定朝向」的組合圖（chara1 第2格，四列是不同角色的背面）
    15 => [['加強版_chara5', 6]]
  }
  # 大猿狀態（開關 364～367）的地圖圖樣
  OOZARU_SWITCH = {27 => 364, 28 => 365, 29 => 366, 30 => 367}
  OOZARU_GFX = {
    27 => [['加強版_chara6', 0]], 28 => [['加強版_chara6', 1]],
    29 => [['加強版_chara6', 2]], 30 => [['加強版_chara6', 3]]
  }
  # 飛行狀態（開關19）時的圖樣：地圖若沒有該隊長的飛行頁面，改用這裡的圖
  FLY_GFX = {
    10 => ['chara_fly2', 7], 16 => ['chara_fly1', 2], 22 => ['chara_fly4', 4],
    23 => ['chara_fly4', 6],
    24 => [['加強版_chara_fly6', 0]],
    32 => [['加強版_chara_fly6', 1], ['chara_fly1', 2]],
    # 原版飛行圖：18號 fly4 第6格、未來悟飯 fly3 第5格、未來悟飯超 fly5 第3格（原版只有部分地圖有對應頁面）
    21 => ['chara_fly4', 5], 25 => ['chara_fly3', 4], 26 => ['chara_fly5', 2],
    # 托馬、賽莉帕、特特波、潘布金：原版沒有飛行圖，依行走圖另製
    27 => [['加強版_chara_fly7', 0]], 28 => [['加強版_chara_fly7', 1]],
    29 => [['加強版_chara_fly7', 2]], 30 => [['加強版_chara_fly7', 3]],
    15 => [['加強版_chara_fly7', 4]]
  }
  LEADER_FALLBACK = {
    14 => [3], 18 => [5], 19 => [12, 3], 20 => [17, 3], 26 => [25, 5, 3], 25 => [3],
    32 => [16, 14, 3], 16 => [3], 10 => [3], 22 => [3], 23 => [3], 24 => [3],
    21 => [3], 27 => [3], 28 => [3], 29 => [3], 30 => [3], 15 => [3]
  }

  def self.leader_values(event)
    vals = []
    ev = event.instance_variable_get(:@event)
    return vals if ev == nil
    for pg in ev.pages
      c = pg.condition
      if c.variable_valid and c.variable_id == LEADER_VAR
        vals.push(c.variable_value) unless vals.include?(c.variable_value)
      end
    end
    vals
  end

  # 目前（除了隊長變數以外的）條件都成立的頁面，所對應的隊長編號
  def self.leader_active_vals(event)
    res = []
    ev = event.instance_variable_get(:@event)
    return res if ev == nil
    mid = event.instance_variable_get(:@map_id)
    for pg in ev.pages
      c = pg.condition
      next unless c.variable_valid and c.variable_id == LEADER_VAR
      ok = true
      ok = false if c.switch1_valid and $game_switches[c.switch1_id] != true
      ok = false if ok and c.switch2_valid and $game_switches[c.switch2_id] != true
      if ok and c.variable_valid and c.variable_id != LEADER_VAR
        ok = false unless $game_variables[c.variable_id] >= c.variable_value
      end
      if ok and c.self_switch_valid
        key = [mid, ev.id, c.self_switch_ch]
        ok = false unless $game_self_switches != nil and $game_self_switches[key] == true
      end
      res.push(c.variable_value) if ok and !res.include?(c.variable_value)
    end
    res
  rescue StandardError
    []
  end

  # 回傳 [代用編號, 實際隊長編號]；不需要代用時回傳 nil
  def self.leader_substitute(event)
    return nil if $game_variables == nil
    vals = event.instance_variable_get(:@kad_leader_vals)
    if vals == nil
      vals = leader_values(event)
      event.instance_variable_set(:@kad_leader_vals, vals)
    end
    return nil if vals.empty?
    lid = $game_variables[LEADER_VAR]
    return nil unless lid.is_a?(Integer)
    if lid == SATAN
      # 撒旦：原版部分地圖（例：世界地圖 38）只有「某些開關狀態」的頁面有撒旦(31)，其他狀態沒有任何頁面成立，隊長小人就消失。
      # 改成只看「目前條件成立」的頁面；沒有撒旦的成立頁面時，改用代用角色的頁面再換成撒旦圖。
      act = leader_active_vals(event)
      return nil if act.include?(lid) or act.empty?
      vals = act
    end
    return nil if vals.include?(lid)
    eff = nil
    chain = LEADER_FALLBACK[lid]
    if chain != nil
      for c in chain
        if vals.include?(c)
          eff = c
          break
        end
      end
    end
    if eff == nil
      lower = vals.select { |v| v < lid }
      eff = lower.empty? ? vals.min : lower.max
    end
    [eff, lid]
  end

  # 巴達克超賽亞人狀態：隊長編號仍是 16，但旗標 7 為真 -> 當作 32(超) 顯示
  def self.ss_adjust(lid)
    if lid == 16 and $super_saiyazin_flag.is_a?(Array) and $super_saiyazin_flag[7] == true
      return 32
    end
    if lid == 25 and $super_saiyazin_flag.is_a?(Array) and $super_saiyazin_flag[6] == true
      return 26
    end
    lid
  rescue StandardError
    lid
  end

  def self.leader_event?(event)
    vals = event.instance_variable_get(:@kad_leader_vals)
    if vals == nil
      vals = leader_values(event)
      event.instance_variable_set(:@kad_leader_vals, vals)
    end
    !vals.empty?
  rescue StandardError
    false
  end

  # 飛行時行走用事件會切到「隱藏頁」(只有開關19條件、沒有隊長變數條件)；此頁不可被覆蓋成隊長圖，否則行走圖與飛行圖同時出現
  def self.hide_page?(page)
    c = page.condition
    sw = ((c.switch1_valid and c.switch1_id == 19) or (c.switch2_valid and c.switch2_id == 19))
    # 影子頁面（開關19＋變數19≧n）同樣不可被覆蓋成隊長圖
    sw and (!c.variable_valid or c.variable_id == 19)
  rescue StandardError
    false
  end

  def self.apply_leader_gfx(event, lid)
    page = event.instance_variable_get(:@page)
    if page != nil and hide_page?(page)
      if event.instance_variable_get(:@kad_gfx_over)
        event.instance_variable_set(:@kad_gfx_over, false)
        event.setup(page)
      end
      return
    end
    cur = (page == nil ? '' : page.graphic.character_name.to_s)
    flying = (cur =~ /\Achara_fly\d*\z/) ? true : false
    g = (lid == nil ? nil : (flying ? FLY_GFX[lid] : LEADER_GFX[lid]))
    if !flying and lid != nil and OOZARU_SWITCH[lid] != nil and $game_switches != nil
      g = OOZARU_GFX[lid] if $game_switches[OOZARU_SWITCH[lid]] == true and OOZARU_GFX[lid] != nil
    end
    cands = (g == nil ? [] : (g[0].is_a?(Array) ? g : [g]))
    pick = nil
    if !cands.empty? and page != nil and (cur =~ /\Achara\d*\z/ or flying)
      for c in cands
        begin
          Cache.character(c[0])
          pick = c
          break
        rescue StandardError
        end
      end
    end
    if pick != nil
      event.instance_variable_set(:@character_name, pick[0])
      event.instance_variable_set(:@character_index, pick[1])
      event.instance_variable_set(:@kad_gfx_over, true)
    elsif event.instance_variable_get(:@kad_gfx_over)
      event.instance_variable_set(:@kad_gfx_over, false)
      event.setup(page)
    end
  rescue StandardError
    event.instance_variable_set(:@kad_gfx_over, false)
  end
end

class Game_Event
  alias_method :kad_enh_refresh_leader, :refresh unless method_defined?(:kad_enh_refresh_leader) or private_method_defined?(:kad_enh_refresh_leader)
  def refresh
    sub = nil
    begin
      sub = KAD_ENH.leader_substitute(self)
    rescue StandardError
      sub = nil
    end
    if sub == nil
      kad_enh_refresh_leader
      begin
        ss = ($game_variables == nil ? nil : KAD_ENH.ss_adjust($game_variables[KAD_ENH::LEADER_VAR]))
        if (ss == 32 or ss == 26) and KAD_ENH.leader_event?(self)
          KAD_ENH.apply_leader_gfx(self, ss)
        elsif @kad_gfx_over
          KAD_ENH.apply_leader_gfx(self, nil)
        end
      rescue StandardError
      end
      return
    end
    data = $game_variables.instance_variable_get(:@data)
    old = data[KAD_ENH::LEADER_VAR]
    data[KAD_ENH::LEADER_VAR] = sub[0]
    begin
      kad_enh_refresh_leader
    ensure
      data[KAD_ENH::LEADER_VAR] = old
    end
    KAD_ENH.apply_leader_gfx(self, KAD_ENH.ss_adjust(sub[1]))
  end
end

#==============================================================================
# ■ 加強版修正（飛行中，隊長走路圖與飛行圖同時出現：氷の大陸等「影子頁面」型地圖）
#   部分地圖(34/37/43/46～48/55/56/84/90/97～99/103～110)的行走事件，飛行時靠「開關19＋變數19(飛行方向)≧2」
#   的頁面顯示地面影子。變數19 若還是 0／1（剛切換飛行、重排隊伍後、讀檔後），這些頁面不成立，
#   隊長的走路頁面就會露出來，與飛行圖同時出現。換頁判斷時把變數19 暫時當作 2，判斷完立刻還原。
#==============================================================================
module KAD_ENH
  def self.shadow_event?(event)
    v = event.instance_variable_get(:@kad_shadow_ev)
    if v == nil
      v = false
      ev = event.instance_variable_get(:@event)
      if ev != nil
        for pg in ev.pages
          c = pg.condition
          if c.switch1_valid and c.switch1_id == 19 and c.variable_valid and c.variable_id == 19
            v = true
            break
          end
        end
      end
      event.instance_variable_set(:@kad_shadow_ev, v)
    end
    v
  rescue StandardError
    false
  end
end

class Game_Event
  alias_method :kad_enh_refresh_shadow, :refresh unless method_defined?(:kad_enh_refresh_shadow) or private_method_defined?(:kad_enh_refresh_shadow)
  def refresh
    saved = nil
    begin
      if $game_switches != nil and $game_variables != nil and $game_switches[19] == true
        v19 = $game_variables[19]
        if v19.is_a?(Integer) and v19 < 2 and KAD_ENH.shadow_event?(self)
          data = $game_variables.instance_variable_get(:@data)
          if data != nil
            saved = [data, v19]
            data[19] = 2
          end
        end
      end
    rescue StandardError
      saved = nil
    end
    begin
      kad_enh_refresh_shadow
    ensure
      saved[0][19] = saved[1] if saved != nil
    end
  end
end

#==============================================================================
# ■ 加強版修正（新增角色：臉圖表空白列、切入圖、大猿戰鬥圖）
#   Z1／ZG 的「顔味方」臉圖表，未來悟飯(超)～巴達克(超)（角色 25～32）、ZG 的龜仙人(24) 那幾列是純白方塊，
#   直接把 Z3 臉圖表同位置的圖貼上去（在載入圖片時處理，所有用到臉圖表的畫面都會一起修正）。
#==============================================================================
module KAD_ENH
  FACE_FIX_ROWS = {"Z1_顔味方" => (22..29), "ZG_顔味方" => (21..29)}
  # 單格修補（列＝角色編號−3，欄）：ZG 的若者(列12)、巴達克(列13) 受傷臉是空白
  FACE_FIX_CELLS = {"ZG_顔味方" => [[12, 1], [13, 1]]}

  def self.fix_face_sheet(name, bmp)
    rows = FACE_FIX_ROWS[name]
    return bmp if rows == nil or !bmp.is_a?(Bitmap)
    @face_fixed = [] if @face_fixed == nil
    @face_fixed.delete_if { |b| b.disposed? }
    for b in @face_fixed
      return bmp if b.equal?(bmp)
    end
    return bmp if bmp.disposed?
    @face_fixed.push(bmp)
    src = Cache.picture("Z3_顔味方")
    return bmp unless src.is_a?(Bitmap) and !src.disposed?
    for r in rows
      next if 64 * (r + 1) > bmp.height or 64 * (r + 1) > src.height
      w = (bmp.width < src.width ? bmp.width : src.width)
      bmp.blt(0, 64 * r, src, Rect.new(0, 64 * r, w, 64))
    end
    cells = FACE_FIX_CELLS[name]
    cells = [] if cells == nil
    for rc in cells
      r, c = rc
      next if 64 * (r + 1) > bmp.height or 64 * (r + 1) > src.height
      next if 64 * (c + 1) > bmp.width or 64 * (c + 1) > src.width
      bmp.blt(64 * c, 64 * r, src, Rect.new(64 * c, 64 * r, 64, 64))
    end
    bmp
  rescue StandardError
    bmp
  end
end

class << Cache
  alias_method :kad_enh_picture_face, :picture unless method_defined?(:kad_enh_picture_face) or private_method_defined?(:kad_enh_picture_face)
  def picture(filename)
    bmp = kad_enh_picture_face(filename)
    if filename.is_a?(String) and (filename == "Z1_顔味方" or filename == "ZG_顔味方")
      KAD_ENH.fix_face_sheet(filename, bmp)
    end
    bmp
  end
end

# ZG 的「味方カットイン」只有 12 列（角色 3～14），超出的角色切入圖會是空白，改用 Z3 的切入圖同位置
module Share
  alias_method :kad_enh_set_battle_cutin_name, :set_battle_cutin_name unless method_defined?(:kad_enh_set_battle_cutin_name) or private_method_defined?(:kad_enh_set_battle_cutin_name)
  def set_battle_cutin_name(cha_no)
    rect, picture = kad_enh_set_battle_cutin_name(cha_no)
    begin
      if rect.is_a?(Rect) and picture.is_a?(Bitmap) and !picture.disposed?
        if rect.y + rect.height > picture.height or rect.x + rect.width > picture.width
          z3 = Cache.picture("Z3_味方カットイン")
          if z3.is_a?(Bitmap) and !z3.disposed? and rect.y + rect.height <= z3.height and rect.x + rect.width <= z3.width
            picture = z3
          end
        end
      end
    rescue StandardError
    end
    return rect, picture
  end
end

# 托馬、賽莉帕、特特波、潘布金大猿狀態的戰鬥圖：原版只在 Z2／Z3 章節處理，Z1／ZG 章節改用 Z3 的大猿圖
module Share
  alias_method :kad_enh_set_battle_character_name, :set_battle_character_name unless method_defined?(:kad_enh_set_battle_character_name) or private_method_defined?(:kad_enh_set_battle_character_name)
  def set_battle_character_name(cha_no, pic_mode = 0)
    r = kad_enh_set_battle_character_name(cha_no, pic_mode)
    begin
      v = $game_variables[40]
      if (v == 0 or v == 3 or v == 4) and cha_no.is_a?(Integer) and cha_no >= 27 and cha_no <= 30 and $oozaru_flag.is_a?(Array) and $oozaru_flag[cha_no - 26] == true
        nm = ["トーマ", "セリパ", "トテッポ", "パンブーキン"][cha_no - 27]
        r = "Z3_" + (pic_mode == 0 ? "戦闘_" : "戦闘_必殺技_") + nm + "(大猿)96×96"
      end
    rescue StandardError
    end
    r
  end
end

#==============================================================================
# ■ 加強版修正（戰鬥演出：圖片系列對齊／未完成的組合技演出）
#   1. 招式沒有該系列的動畫、改用 Z2／Z3 動畫時，戰鬥圖也要用同系列的圖：
#      Z3 動畫會用到 Z1／Z2 圖檔沒有的後段影格（例如 Z3 版的 ピッコロ／ヤムチャ／ベジータ／若者 圖檔比較長），
#      若仍用 Z1／Z2 圖檔，那幾格會變成空白（角色消失）。
#      只改「戦闘_」開頭的我方圖片；敵人圖片與戰鬥背景維持原系列。
#   2. 原版沒做完的 3 個組合技演出編號（2962／2964／2975 沒有程式），會卡住不結束，改接通用光線演出(1131)。
#==============================================================================
module KAD_ENH
  UNDEF_PATTERN = {2962 => 1131, 2964 => 1131, 2975 => 1131}
  SERIES_PREFIX = ["Z1_", "Z2_", "Z3_"]
  class << self
    attr_accessor :anim_series
  end

  def self.set_anim_series(natural, sp)
    nat = (natural.is_a?(Integer) ? natural : 0)
    nat = 2 if nat > 2
    nat = 0 if nat < 0
    if sp.is_a?(Integer) and sp >= 0 and sp <= 2 and sp != nat
      @anim_series = sp
    else
      @anim_series = nil
    end
    sp
  rescue StandardError
    @anim_series = nil
    sp
  end

  def self.align_picture_name(filename)
    s = @anim_series
    return filename if s == nil or !filename.is_a?(String)
    return filename if filename.size < 8
    pre = filename[0, 3]
    return filename unless pre == "Z1_" or pre == "Z2_" or pre == "Z3_" or pre == "ZG_"
    rest = filename[3..-1]
    return filename unless rest.index("戦闘_") == 0
    return filename if rest.include?("敵") or rest.index("戦闘_背景") == 0
    SERIES_PREFIX[s] + rest
  rescue StandardError
    filename
  end
end

class << Cache
  alias_method :kad_enh_picture_align, :picture unless method_defined?(:kad_enh_picture_align) or private_method_defined?(:kad_enh_picture_align)
  def picture(filename)
    kad_enh_picture_align(KAD_ENH.align_picture_name(filename))
  end
end

class Scene_Db_Battle_Anime
  alias_method :kad_enh_anime_pattern, :anime_pattern unless method_defined?(:kad_enh_anime_pattern) or private_method_defined?(:kad_enh_anime_pattern)
  def anime_pattern(n)
    n2 = KAD_ENH::UNDEF_PATTERN[n]
    n = n2 if n2 != nil
    kad_enh_anime_pattern(n)
  end

  alias_method :kad_enh_battle_start_align, :battle_start unless method_defined?(:kad_enh_battle_start_align) or private_method_defined?(:kad_enh_battle_start_align)
  def battle_start(*args)
    KAD_ENH.anim_series = nil
    kad_enh_battle_start_align(*args)
  end
end


#==============================================================================
# ■ 加強版修正（戰鬥後獎勵：候用名單成員與主隊領取完全相同的經驗值／ZP／SP）
#   戰鬥後的經驗值、ZP、SP、附加技能進度，原版都是對「獎勵名單」(get_full_party) 逐人用同一套公式計算。
#   原版只有部分章節的候用成員會進獎勵名單。現在改成：
#   編隊畫面（筋斗雲卡片）上看得到的所有候用成員，都加入獎勵名單，
#   與主隊成員一模一樣地領取（同一個迴圈、同一套倍率與技能加成）。
#   同一人的一般／超賽型態只算一次（以編隊畫面顯示的那一個型態為準）。
#==============================================================================
module KAD_ENH
  class << self
    attr_accessor :orig_full
  end

  # 一般型態 → 基本編號（同一人的不同型態視為同一人）
  FORM_BASE = {14 => 3, 18 => 5, 19 => 12, 20 => 17, 32 => 16, 26 => 25}
  def self.base_of(c)
    r = FORM_BASE[c]
    r == nil ? c : r
  end

  # 編隊畫面會顯示的成員（與 Scene_Db_Member_change#create_party_picture 的條件一致，
  # 其中琪琪／龜仙人／巴達克／若者／托馬等四位／未來悟飯／16～18號 在加強版中常駐）
  def self.pool_ids
    sw = $game_switches
    l = [3, 4, 5, 6, 7, 8, 9, 10, 24, 15, 16, 27, 28, 29, 30, 25, 23, 22, 21]
    l.push(12) if sw[522] == true
    l.push(17) if sw[426] == true
    rep = [0, 3, 5, 12, 17, 5, 25, 16]
    chk = [0, 14, 18, 19, 20, 18, 26, 32]
    flags = $super_saiyazin_flag
    if flags != nil
      for y in 1...rep.size
        if flags[y] == true
          l = l.map { |x| x == rep[y] ? chk[y] : x }
        end
      end
    end
    del = $party_del_list
    del = [] if del == nil
    l - del
  end

  def self.in_party_same?(c)
    return false if $partyc == nil
    k = canon(c)
    for p in $partyc
      return true if canon(p) == k
    end
    false
  end
end

module Share
  if method_defined?(:get_full_party)
    alias_method :kad_enh_get_full_party, :get_full_party unless method_defined?(:kad_enh_get_full_party) or private_method_defined?(:kad_enh_get_full_party)
    def get_full_party
      r = kad_enh_get_full_party
      begin
        update_party_del_list          # 與編隊畫面相同的方式更新「不在名單內」的成員
        have = []
        for x in r
          have.push(KAD_ENH.base_of(x))
        end
        for c in KAD_ENH.pool_ids
          b = KAD_ENH.base_of(c)
          next if have.include?(b)
          begin
            set_skill_nil_to_zero(c)   # 確保技能陣列存在，與主隊成員的處理一致
          rescue StandardError
            next                       # 該角色資料異常時略過，不影響其他人與戰鬥結算
          end
          r.push(c)
          have.push(b)
        end
        for x in r                     # 名單內所有候用者都先補齊技能陣列（原版名單成員也一併處理）
          begin
            set_skill_nil_to_zero(x)
          rescue StandardError
          end
        end
      rescue StandardError
      end
      r
    end
  end
end

#==============================================================================
# ■ 加強版修正（劇情讓角色離隊：防呆）
#   1) $chadead.delete_at($partyc.index(某角色))：該角色不在主隊伍（例如已被筋斗雲換到候用、
#      或是超賽型態編號不同）時 index 為 nil，原版會 TypeError 當機 → 改成不做任何事。
#   2) $partyc.delete(16/32/25/26)：同一人的兩種型態一起處理，並維持 $chadead 對齊。
#   離隊的角色只是離開主隊伍，仍保留在候用名單，之後可用筋斗雲卡片再編入。
#==============================================================================
class Array
  alias_method :kad_enh_delete_at, :delete_at unless method_defined?(:kad_enh_delete_at) or private_method_defined?(:kad_enh_delete_at)
  alias_method :kad_enh_delete, :delete unless method_defined?(:kad_enh_delete) or private_method_defined?(:kad_enh_delete)

  def delete_at(i)
    return nil if i == nil
    kad_enh_delete_at(i)
  end

  def delete(obj)
    if $partyc != nil and $partyc.equal?(self) and KAD_ENH.alt_member?(obj) and KAD_ENH.party_scene_ok?
      k = KAD_ENH.canon(obj)
      aligned = ($chadead != nil and $chadead.size == size)
      found = nil
      i = size - 1
      while i >= 0
        if KAD_ENH.canon(self[i]) == k
          kad_enh_delete_at(i)
          $chadead.kad_enh_delete_at(i) if aligned
          found = obj
        end
        i -= 1
      end
      KAD_ENH.log("離隊 " + obj.to_s + " 後=" + self.inspect + " " + KAD_ENH.where_am_i) if found != nil
      return found
    end
    kad_enh_delete(obj)
  end
end

module KAD_ENH
  def self.alt_member?(c)
    ROSTER_ALT.has_key?(c) or ROSTER_ALT.value?(c)
  end

  # 隊伍被清空時（任何劇情都不應該發生）的保險：恢復上一次的隊伍第一位，避免之後地圖／戰鬥以 nil 當機
  class << self
    alias_method :kad_enh_enforce_empty, :enforce unless method_defined?(:kad_enh_enforce_empty) or private_method_defined?(:kad_enh_enforce_empty)
    def enforce
      kad_enh_enforce_empty
      begin
        if $partyc != nil and party_scene_ok?
          if $partyc.size > 0
            @last_nonempty = $partyc[0]
            @empty_ticks = 0
          elsif @last_nonempty != nil and $scene.class.to_s == "Scene_Map" and (@empty_ticks = (@empty_ticks == nil ? 1 : @empty_ticks + 1)) >= 10
            @empty_ticks = 0
            log("隊伍為空，恢復 " + @last_nonempty.to_s)
            $partyc.kad_enh_push(@last_nonempty)
            $chadead = [] if $chadead == nil
            $chadead.kad_enh_push(false) while $chadead.size < $partyc.size
          end
        end
      rescue StandardError
      end
    end
  end
end

#==============================================================================
# ■ 加強版修正（組合技由變身型態角色發動時的演出當機）
#   原版部分組合技的演出程式只判斷「發動者是一般型態」（例如悟空＝3），
#   由超級賽亞人型態（例如超悟空＝14）發動時找不到隊友編號，演出會出錯被略過。
#   只在這些組合技的演出期間，把發動者暫時視為一般型態來決定隊友位置，
#   圖片仍顯示變身後的樣子；演出結束立即還原。不影響傷害、KI、經驗值。
#==============================================================================
module KAD_ENH
  ANIM_FORM_BASE = {14 => 3, 18 => 5, 19 => 12, 20 => 17, 26 => 25, 32 => 16}
  LEADER_SWAP = {740 => [14]}
  SSJ_APE_SWAP = {39 => [14], 69 => [18], 143 => [19], 168 => [32], 195 => [20], 255 => [26]}
  class << self
    attr_accessor :swap_pic
  end

  # 組合技「變身型態承襲」：本次發動的成員列若是由原表一般型態列衍生（成員換成變身型態），
  # 回傳 {變身編號 => 一般編號}；原表本來就有的列回傳 nil（照原版處理）
  def self.combo_swap_for(scene)
    return nil unless scene.instance_variable_get(:@scombo_flag) == true
    return nil unless const_defined?(:COMBO_ORIG_SETS)
    return nil unless $partyc.is_a?(Array) and $cha_set_action.is_a?(Array)
    no = $cha_set_action[scene.instance_variable_get(:@chanum).to_i].to_i - 10
    sets = COMBO_ORIG_SETS[no]
    return nil if sets == nil
    mem = $tmp_btl_ani_scombo_cha
    return nil unless mem.is_a?(Array) and !mem.empty?
    mem = mem.map { |x| x.to_i }
    return nil if sets.include?(mem)
    for o in sets
      next unless o.size == mem.size
      ok = true
      map = {}
      for i in 0...o.size
        if o[i] == mem[i]
          next
        elsif ANIM_FORM_BASE[mem[i]] == o[i]
          map[mem[i]] = o[i]
        else
          ok = false
          break
        end
      end
      return map if ok and !map.empty?
    end
    nil
  rescue StandardError
    nil
  end

  def self.leader_swap_for(scene)
    return nil unless $partyc.is_a?(Array) and $cha_set_action.is_a?(Array)
    return nil unless scene.instance_variable_get(:@attackcourse) == 0
    idx = scene.instance_variable_get(:@chanum).to_i
    form = $partyc[idx]
    label = $cha_set_action[idx]
    list = LEADER_SWAP[label]
    if list == nil and SSJ_APE_SWAP[label] != nil and SSJ_APE_SWAP[label].include?(form)
      # 超賽大猿使用「超賽變身」變回超賽：特寫借用該角色一般型態的超賽變身演出（超賽型態本身沒有這段演出）
      # 悟飯（18）不借用：超賽大猿→超2大猿、超2大猿→超2，都是悟飯自己的超2變身特寫
      return nil unless respond_to?(:oozaru?) and oozaru?(form)
      return nil if form == 18
      base = ANIM_FORM_BASE[form]
      return nil if base == nil
      return [idx, form, base]
    end
    return nil if list == nil or !list.include?(form)
    base = ANIM_FORM_BASE[form]
    return nil if base == nil
    [idx, form, base]
  rescue StandardError
    nil
  end
end

class Scene_Db_Battle_Anime
  alias_method :kad_enh_anime_pattern_swap, :anime_pattern unless method_defined?(:kad_enh_anime_pattern_swap) or private_method_defined?(:kad_enh_anime_pattern_swap)
  def anime_pattern(n)
    sw = KAD_ENH.leader_swap_for(self)
    if sw == nil
      cs = KAD_ENH.combo_swap_for(self)
      return kad_enh_anime_pattern_swap(n) if cs == nil
      # 變身型態承襲的組合技：演出期間把變身型態暫時視為一般型態（決定站位與分支），圖片仍顯示變身後的樣子
      done = []
      prev_sp = nil
      begin
        cs.each do |f, b|
          i = $partyc.index(f)
          next if i == nil
          $partyc[i] = b
          done << [i, f]
        end
        prev_sp = KAD_ENH.swap_pic   # 第四十三次：撒旦頂替時外層已設的撒旦圖對應要保留
        KAD_ENH.swap_pic = (prev_sp.is_a?(Hash) ? prev_sp.merge(cs.invert) : cs.invert)
        return kad_enh_anime_pattern_swap(n)
      ensure
        done.each { |i, f| $partyc[i] = f }
        KAD_ENH.swap_pic = prev_sp
      end
    end
    $partyc[sw[0]] = sw[2]
    KAD_ENH.swap_pic = {sw[2] => sw[1]}
    begin
      kad_enh_anime_pattern_swap(n)
    ensure
      $partyc[sw[0]] = sw[1]
      KAD_ENH.swap_pic = nil
    end
  end
end

module Share
  alias_method :kad_enh_set_battle_character_name_swap, :set_battle_character_name unless method_defined?(:kad_enh_set_battle_character_name_swap) or private_method_defined?(:kad_enh_set_battle_character_name_swap)
  def set_battle_character_name(cha_no, pic_mode = 0)
    sp = KAD_ENH.swap_pic
    cha_no = sp[cha_no] if sp.is_a?(Hash) and sp[cha_no] != nil
    kad_enh_set_battle_character_name_swap(cha_no, pic_mode)
  end
end


#==============================================================================
# ■ 加強版修正（新遊戲／組合技資料防呆）
#   1. 標題畫面選「新遊戲」時，原版會逐一讀取 $runzp（已使用的 ZP）；
#      若 $runzp 尚未建立會出現 NoMethodError。開始前先補成空陣列。
#   2. 組合技表讀入後，技能編號若是文字（例如 "721"）一律轉成數字，
#      避免組合技選單出現 TypeError（cannot convert String into Integer）。
#==============================================================================
if defined?(Scene_Title)
  class Scene_Title
    if method_defined?(:command_new_game) or private_method_defined?(:command_new_game)
      alias_method :kad_enh_command_new_game, :command_new_game unless method_defined?(:kad_enh_command_new_game) or private_method_defined?(:kad_enh_command_new_game)
      def command_new_game
        begin
          KAD_ENH.fill_runzp
        rescue StandardError
        end
        kad_enh_command_new_game
      end
    end
  end
end

module Share
  if method_defined?(:set_scombo) or private_method_defined?(:set_scombo)
    alias_method :kad_enh_set_scombo, :set_scombo unless method_defined?(:kad_enh_set_scombo) or private_method_defined?(:kad_enh_set_scombo)
    def set_scombo(*args)
      r = kad_enh_set_scombo(*args)
      begin
        if $scombo_no.is_a?(Array)
          for i in 0...$scombo_no.size
            v = $scombo_no[i]
            $scombo_no[i] = v.to_i if v.is_a?(String)
          end
        end
      rescue StandardError
      end
      r
    end
  end
end

#==============================================================================
# ■ 加強版修正（讀取資料檔時的暫時性錯誤重試）
#   Windows 讀檔若遇到防毒掃描、雲端同步（OneDrive 等）暫時鎖住檔案，
#   會以 Errno::EINVAL／EACCES 等錯誤回報，原版會直接跳錯誤視窗關閉遊戲。
#   這裡改成：同一個檔案最多重試 10 次（每次間隔約 0.1 秒，期間畫面照常更新），
#   仍失敗才回報原本的錯誤，並把情況寫入 kad_party_log.txt。檔案內容不做任何更動。
#==============================================================================
class Object
  if private_method_defined?(:load_data) or method_defined?(:load_data)
    unless private_method_defined?(:kad_enh_load_data) or method_defined?(:kad_enh_load_data)
      alias_method :kad_enh_load_data, :load_data
    end
    def load_data(*args)
      tries = 0
      begin
        return kad_enh_load_data(*args)
      rescue Errno::EINVAL, Errno::EACCES, Errno::EAGAIN, Errno::EBUSY, Errno::EIO => e
        tries += 1
        begin
          KAD_ENH.log("讀檔失敗第 " + tries.to_s + " 次 " + args[0].to_s + " " + e.class.to_s + ": " + e.message.to_s)
        rescue StandardError
        end
        raise e if tries >= 10
        begin
          6.times { Graphics.update }
        rescue StandardError
          sleep(0.1) rescue nil
        end
        retry
      end
    end
    private :load_data
  end
end

#==============================================================================
# ■ 加強版修正（變身能力倍率）
#   超級賽亞人型態（超悟空14、超悟飯18、超貝吉塔19、超特南克斯20、超未來悟飯26、超巴達克32）：
#     HP、KI、攻擊、防禦、速度 ×2；必殺技威力 ×2.5
#   悟飯超級賽亞人第二階段（超悟飯18 且「超2」旗標開啟）：上述五項 ×2.5；必殺技威力 ×3
#   大猿狀態（悟飯5、托馬27、賽莉帕28、特特波29、潘布金30 的大猿旗標開啟）：
#     HP、KI、攻擊、防禦 ×1.8；速度 ×1.5（原有必殺技威力 ×2 保留）
#   做法：只在「讀取數值」時乘上倍率，資料庫與存檔中的原始數值不變。
#   變身／解除變身、大猿切換、舊存檔 ZP 換算時，暫停倍率，以原始數值比較與複製，
#   避免變身一次數值永久膨脹。加能力（ZP、事件）時，加的點數直接加在原始數值上。
#==============================================================================
module KAD_ENH
  SSJ_ACTORS  = [14, 18, 19, 20, 26, 32]
  SSJ_RATE    = {:maxhp => 2.0, :maxmp => 2.0, :atk => 2.0, :def => 2.0, :agi => 1.3}
  SSJ2_RATE   = {:maxhp => 2.5, :maxmp => 2.5, :atk => 2.5, :def => 2.5, :agi => 1.5}
  OOZARU_ACTOR = {27 => 1, 28 => 2, 29 => 3, 30 => 4, 5 => 5}
  OOZARU_RATE = {:maxhp => 1.8, :maxmp => 1.8, :atk => 1.8, :def => 1.8, :agi => 1.3}
  SSJ_TEC_RATE  = 2.5
  SSJ2_TEC_RATE = 3.0
  @raw_depth = 0
  class << self
    attr_accessor :raw_depth
  end

  def self.raw_mode?
    @raw_depth.is_a?(Integer) and @raw_depth > 0
  end

  def self.with_raw
    @raw_depth = 0 unless @raw_depth.is_a?(Integer)
    @raw_depth += 1
    begin
      yield
    ensure
      @raw_depth -= 1
      @raw_depth = 0 if @raw_depth < 0
    end
  end

  def self.ssj2?(id)
    id == 18 and $super_saiyazin_flag.is_a?(Array) and $super_saiyazin_flag[5] == true
  end

  # 悟飯處於超賽2（非大猿）時，隱藏「超賽變身」(技能 59)；一般、大猿、超賽大猿、超2大猿狀態都保留
  def self.ssj2_hidden?(actor_id, skill_id)
    actor_id == 18 and skill_id == 59 and ssj2?(18) and !oozaru?(18)
  rescue StandardError
    false
  end

  def self.oozaru?(id)
    n = OOZARU_ACTOR[id]
    n != nil and $oozaru_flag.is_a?(Array) and $oozaru_flag[n] == true
  end

  # 能力倍率（1.0＝不變）
  def self.stat_rate(id, kind)
    return 1.0 if raw_mode?
    return 1.0 unless id.is_a?(Integer)
    if SSJ_ACTORS.include?(id)
      t = (ssj2?(id) ? SSJ2_RATE : SSJ_RATE)
      return t[kind] || 1.0
    end
    return (OOZARU_RATE[kind] || 1.0) if oozaru?(id)
    1.0
  rescue StandardError
    1.0
  end

  # 必殺技威力倍率（超賽型態）
  def self.form_tec_power(power, id)
    return power unless power.is_a?(Numeric) and id.is_a?(Integer)
    return power unless SSJ_ACTORS.include?(id)
    r = (ssj2?(id) ? SSJ2_TEC_RATE : SSJ_TEC_RATE)
    (power * r).ceil
  rescue StandardError
    power
  end
end

class Game_Actor
  KAD_STAT_LIMIT = {:maxhp => :maxhp_limit, :maxmp => :maxmp_limit, :atk => :parameter_limit, :def => :parameter_limit, :agi => :parameter_limit}
  KAD_STAT_DEFAULT_LIMIT = {:maxhp => 9999, :maxmp => 9999, :atk => 999, :def => 999, :agi => 999}

  def kad_stat_cap(kind)
    m = KAD_STAT_LIMIT[kind]
    if m != nil and respond_to?(m, true)
      v = send(m)
      return v if v.is_a?(Integer)
    end
    KAD_STAT_DEFAULT_LIMIT[kind]
  rescue StandardError
    KAD_STAT_DEFAULT_LIMIT[kind]
  end

  [:maxhp, :maxmp, :atk, :def, :agi].each do |kind|
    raw = ("kad_raw_" + kind.to_s).intern
    setter = (kind.to_s + "=").intern
    raw_setter = ("kad_raw_" + kind.to_s + "_set").intern
    next unless (method_defined?(kind) or method_defined?(raw)) and (method_defined?(setter) or method_defined?(raw_setter))
    unless method_defined?(raw) or private_method_defined?(raw)
      alias_method raw, kind
    end
    unless method_defined?(raw_setter) or private_method_defined?(raw_setter)
      alias_method raw_setter, setter
    end
    define_method(kind) do
      v = send(raw)
      r = KAD_ENH.stat_rate(@actor_id, kind)
      if r == 1.0 or !v.is_a?(Numeric)
        v
      else
        n = (v * r).floor
        cap = kad_stat_cap(kind)
        n = cap if cap.is_a?(Integer) and n > cap
        n = v if n < v
        n
      end
    end
    define_method(setter) do |nv|
      r = KAD_ENH.stat_rate(@actor_id, kind)
      if r == 1.0 or !nv.is_a?(Numeric)
        send(raw_setter, nv)
      else
        cur = send(kind)
        cur_raw = KAD_ENH.with_raw { send(raw) }
        # 加減的量直接加在原始數值上（例如 ZP 加 4 點 → 原始值 +4），
        # 變回一般型態後投資的點數不會減少；變身中顯示的增加量會乘上倍率
        d = nv - cur
        d = d.round if d.is_a?(Float)
        target = cur_raw + d
        keep_hp = @hp
        keep_mp = @mp
        KAD_ENH.with_raw { send(raw_setter, target) }
        # 原版設定上限時會把 HP／KI 壓到「原始上限」，這裡改回以倍率後上限為準
        if kind == :maxhp and keep_hp.is_a?(Integer)
          @hp = [keep_hp, send(:maxhp)].min
        elsif kind == :maxmp and keep_mp.is_a?(Integer)
          @mp = [keep_mp, send(:maxmp)].min
        end
      end
      nv
    end
  end

  # 倍率解除後，HP／KI 不可超過上限
  def kad_clamp_hp_mp
    begin
      @hp = maxhp if @hp.is_a?(Integer) and @hp > maxhp
      @mp = maxmp if @mp.is_a?(Integer) and @mp > maxmp
    rescue StandardError
    end
  end
end

module Share
  [:on_off_super_saiyazin, :on_off_oozaru, :set_start_val].each do |m|
    next unless method_defined?(m) or private_method_defined?(m)
    orig = ("kad_enh_raw_" + m.to_s).intern
    unless method_defined?(orig) or private_method_defined?(orig)
      alias_method orig, m
    end
    define_method(m) do |*args|
      begin
        r = KAD_ENH.with_raw { send(orig, *args) }
      ensure
        begin
          if (m == :on_off_super_saiyazin or m == :on_off_oozaru) and $game_actors != nil
            for id in KAD_ENH::SSJ_ACTORS + KAD_ENH::OOZARU_ACTOR.keys + [3, 12, 16, 17, 25]
              a = $game_actors[id]
              a.kad_clamp_hp_mp if a != nil and a.respond_to?(:kad_clamp_hp_mp)
            end
          end
        rescue StandardError
        end
      end
      r
    end
  end
end

#==============================================================================
# ■ 加強版修正（大猿擴充）
#   1. 悟空、悟飯（含超賽、超2、未來悟飯）、貝吉塔、特南克斯、巴達克（含各自超賽型態）
#      都可用「大猿變身」(KI 1)；超賽型態變大猿＝超賽大猿（金色），超2悟飯＝超2大猿（金色＋藍火）。
#   2. 大猿時保留變身前所有招式（只暫時移除大猿變身本身），並追加能量波／多重能量波／大能量波。
#   3. 大猿使用非大猿專用招式時：照原招式動畫播放，人物改用一般尺寸的大猿圖（不切圖、不空白）。
#   4. 大猿狀態下超賽變身／解除，大猿狀態跟著轉移。
#   5. 倍率：大猿 HP/KI/攻/防 ×1.8、速度 ×1.5、必殺技 ×2；超賽大猿五項 ×2.25、必殺技 ×2.5；
#      超2大猿五項 ×3、必殺技 ×3.5。
#   6. 組合技：成員為大猿也可發動。
#   7. 超2大猿悟飯的「超龜派氣功(悟飯)」改播「界王拳龜派氣功」動畫；
#      比克「全力穿透魔貫光殺砲」改為先播激烈光彈、再播魔貫光殺砲。
#==============================================================================
module KAD_ENH
  OOZ_NEW = {3 => 6, 14 => 7, 18 => 8, 12 => 9, 19 => 10, 17 => 11, 20 => 12, 16 => 13, 32 => 14, 25 => 15, 26 => 16}
  OOZ_OLD = {27 => 1, 28 => 2, 29 => 3, 30 => 4, 5 => 5}
  OOZ_ALL = OOZ_OLD.merge(OOZ_NEW)
  OOZ_ACTOR_BY_INDEX = OOZ_ALL.invert
  OOZ_TRANSFORM_SKILLS = [51, 251, 262, 270, 278]
  OOZ_BASIC = [246, 247, 248]
  # 大猿專用演出（大尺寸）：大猿變身、托馬系能量波三招
  APE_LABELS = [61, 261, 272, 280, 288, 256, 257, 258, 265, 266, 267, 275, 276, 277, 283, 284, 285]
  APE_FAMILY_A = [3, 14, 5, 18, 25, 26]          # 悟空／悟飯系：用悟飯大猿圖
  APE_FAMILY_B = [12, 19, 17, 20, 16, 32]        # 貝吉塔／特南克斯／巴達克：用托馬大猿圖
  APE_OLD_NAME = {27 => "トーマ", 28 => "セリパ", 29 => "トテッポ", 30 => "パンブーキン"}
  # 服裝大猿（悟空、未來悟飯、特蘭克斯）：戰鬥圖名稱、臉圖列（21 悟空系、22 特蘭克斯；金色 23、24）、地圖圖
  APE_OUTFIT = {3 => "ゴクウ", 14 => "ゴクウ", 25 => "ゴハン(未来)", 26 => "ゴハン(未来)", 17 => "トランクス", 20 => "トランクス"}
  APE_FACE_GOLD = {21 => 23, 22 => 24, 25 => 26}

  # 悟飯大猿的服裝：Z1（進度 0）＝nil（原版圖）；Z2 以後依人形戰鬥圖的服裝
  #   戰鬥服：Z2 變數161＝1、Z3 變數172＝1 且開關445 關；橘色道服：Z3 以後變數172＝2（悟飯需開關445）；其餘紫色道服
  def self.gohan_outfit(id)
    return nil unless id == 5 or id == 18
    v = $game_variables
    return nil if v == nil
    s = v[40].to_i
    return nil if s <= 0
    sw445 = ($game_switches != nil and $game_switches[445] == true)
    return :suit if s == 1 and v[161] == 1
    return :suit if s >= 2 and v[172] == 1 and !sw445
    return :red if s >= 2 and v[172] == 2 and (id == 18 or sw445)
    :purple
  rescue StandardError
    nil
  end

  def self.ape_face_row(id)
    go = gohan_outfit(id)
    return {:purple => 25, :suit => 5, :red => 21}[go] if go != nil
    APE_FACE_ROW[id]
  end
  APE_MAP_KEY = {3 => ['ゴクウ', 0], 14 => ['ゴクウ', 0], 25 => ['未来ゴハン', 1], 26 => ['未来ゴハン', 1],
                 17 => ['トランクス', 2], 20 => ['トランクス', 2], 12 => ['ベジータ', 3], 19 => ['ベジータ', 3],
                 16 => ['バーダック', 4], 32 => ['バーダック', 4]}
  APE_FACE_ROW = {3 => 21, 14 => 21, 5 => 2, 18 => 2, 25 => 21, 26 => 21, 12 => 3, 19 => 3, 16 => 4, 32 => 4, 17 => 22, 20 => 22,
                  27 => 5, 28 => 6, 29 => 7, 30 => 8}   # 托馬一行：原版只在 Z2／Z3 進度顯示大猿臉圖與切入圖，改為任何進度都顯示
  # 超賽大猿／超2大猿可用的「超賽變身」（KI 1）：使用後解除大猿、維持超賽型態
  SSJ_REVERT_SKILL = {14 => 29, 18 => 59, 19 => 133, 20 => 185, 26 => 245, 32 => 158}
  SSJ_REVERT_NO = {14 => [nil, 1], 18 => [2, 5], 19 => [nil, 3], 20 => [nil, 4], 26 => [nil, 6], 32 => [nil, 7]}
  SSJ_SKILL_LABELS = [39, 69, 143, 168, 195, 255]
  # 托馬一行大猿時本來就有自己的大猿能量波三招，不再追加托馬的 246～248（避免清單出現重複招式）
  OOZ_OWN_BASIC = [27, 28, 29, 30]
  class << self
    attr_accessor :ssj_skill_actor
  end
  SSJ_OOZ_RATE  = {:maxhp => 2.25, :maxmp => 2.25, :atk => 2.25, :def => 2.25, :agi => 1.35}
  SSJ2_OOZ_RATE = {:maxhp => 3.0, :maxmp => 3.0, :atk => 3.0, :def => 3.0, :agi => 1.5}
  OOZ_TEC_RATE = 2.0
  SSJ_OOZ_TEC_RATE = 2.5
  SSJ2_OOZ_TEC_RATE = 3.5
  CHAIN_ANIM[51] = [49, 46]     # 全力穿透魔貫光殺砲：激烈光彈 → 魔貫光殺砲
  class << self
    attr_accessor :cur_actor
  end

  def self.oozaru?(id, flags = nil)
    idx = OOZ_ALL[id]
    f = (flags.is_a?(Array) and flags.size > 1) ? flags : $oozaru_flag
    idx != nil and f.is_a?(Array) and f[idx] == true
  rescue StandardError
    false
  end

  def self.ape_style(id)
    return :ssj2 if ssj2?(id)
    return :gold if SSJ_ACTORS.include?(id)
    :normal
  end

  # 大猿戰鬥圖名稱（small：一般尺寸）；不處理的角色回傳 nil
  def self.ape_pic(id, pic_mode, small)
    kind = (pic_mode == 0 ? "戦闘_" : "戦闘_必殺技_")
    st = ape_style(id)
    tail = (small ? "" : "96×96")
    # 悟飯：Z1 維持原版大猿圖（沒穿衣服）；Z2 以後依人形服裝（紫道服／戰鬥服／橘色道服）
    go = gohan_outfit(id)
    if go != nil
      base = {:purple => "ゴハン(紫)", :suit => "トーマ", :red => "ゴクウ"}[go]
      sfx = {:normal => "(大猿)", :gold => "(超大猿)", :ssj2 => "(超2大猿)"}[st]
      return "加強版_" + kind + base + sfx + tail
    end
    # 悟空、未來悟飯、特蘭克斯：穿著與人形相同服裝的大猿（未來悟飯只有右手）
    on = APE_OUTFIT[id]
    if on != nil
      nm = on + (st == :normal ? "(大猿)" : "(超大猿)")
      if small and pic_mode != 0 and (id == 25 or id == 26)
        return "加強版_" + kind + nm + "_未来"
      end
      return "加強版_" + kind + nm + tail
    end
    if APE_FAMILY_A.include?(id)
      nm = {:normal => "ゴハン(大猿)", :gold => "ゴハン(超大猿)", :ssj2 => "ゴハン(超2大猿)"}[st]
      # 未來悟飯的必殺技圖較長（30 格），第 19 格以後的動作與悟飯不同，另用專屬對應的小圖
      if small and pic_mode != 0 and (id == 25 or id == 26) and st != :ssj2
        return "加強版_" + kind + nm + "_未来"
      end
      return "加強版_" + kind + nm + tail
    elsif id == 16 or id == 32
      # 巴達克：無肩甲的綠色戰鬥服大猿（以托特波大猿為底改色）
      nm = (st == :normal ? "バーダック(大猿)" : "バーダック(超大猿)")
      return "加強版_" + kind + nm + tail
    elsif APE_FAMILY_B.include?(id)
      nm = (st == :normal ? "トーマ(大猿)" : "トーマ(超大猿)")
      return "加強版_" + kind + nm + tail
    elsif APE_OLD_NAME[id] != nil
      # 托馬一行：任何系列進度都用固定的 加強版_ 圖（避免後期系列前綴沒有大猿圖而顯示成人形）
      return "加強版_" + kind + APE_OLD_NAME[id] + "(大猿)" + tail
    end
    nil
  rescue StandardError
    nil
  end

  # 該角色目前是否以大尺寸顯示：只有在戰鬥演出畫面且巨大化旗標開啟時
  def self.ape_big?(id)
    return false unless $scene.class.to_s == "Scene_Db_Battle_Anime"
    return false unless $partyc.is_a?(Array) and $cha_bigsize_on.is_a?(Array)
    i = $partyc.index(id)
    i != nil and $cha_bigsize_on[i] == true
  rescue StandardError
    false
  end

  def self.stat_rate(id, kind)
    return 1.0 if raw_mode?
    return 1.0 unless id.is_a?(Integer)
    if SSJ_ACTORS.include?(id)
      if oozaru?(id)
        t = (ssj2?(id) ? SSJ2_OOZ_RATE : SSJ_OOZ_RATE)
      else
        t = (ssj2?(id) ? SSJ2_RATE : SSJ_RATE)
      end
      return t[kind] || 1.0
    end
    return (OOZARU_RATE[kind] || 1.0) if oozaru?(id)
    1.0
  rescue StandardError
    1.0
  end

  # 必殺技威力：big_applied＝原版「大猿 ×2」是否已乘上
  def self.form_tec_power(power, id, big_applied = false)
    return power unless power.is_a?(Numeric) and id.is_a?(Integer)
    want = 1.0
    if SSJ_ACTORS.include?(id)
      if oozaru?(id)
        want = (ssj2?(id) ? SSJ2_OOZ_TEC_RATE : SSJ_OOZ_TEC_RATE)
      else
        want = (ssj2?(id) ? SSJ2_TEC_RATE : SSJ_TEC_RATE)
      end
    elsif oozaru?(id)
      want = OOZ_TEC_RATE
    end
    have = (big_applied ? 2.0 : 1.0)
    return power if want == have
    (power * want / have).ceil
  rescue StandardError
    power
  end

  # 大猿開／關的技能調整（原版大猿 1～5 號呼叫後、或新大猿）
  def self.ooz_skill_adjust(actor_id, on)
    a = $game_actors[actor_id]
    return if a == nil
    base = (GRANT_SKILLS[actor_id] || [])
    rv = SSJ_REVERT_SKILL[actor_id]
    if on
      for s in OOZ_TRANSFORM_SKILLS
        a.forget_skill(s) if a.skill_learn?($data_skills[s])
      end
      for s in base
        next if OOZ_TRANSFORM_SKILLS.include?(s) or $data_skills[s] == nil
        a.learn_skill(s)
      end
      unless OOZ_OWN_BASIC.include?(actor_id)
        for s in OOZ_BASIC
          a.learn_skill(s) if $data_skills[s] != nil
        end
      end
      # 超賽大猿／超2大猿：保留「超賽變身」，用來解除大猿回到超賽
      if rv != nil and $data_skills[rv] != nil and ape_style(actor_id) != :normal
        a.learn_skill(rv)
      end
    else
      for s in OOZ_BASIC
        a.forget_skill(s) unless base.include?(s)
      end
      a.forget_skill(rv) if rv != nil and !base.include?(rv) and $data_skills[rv] != nil
      for s in base
        a.learn_skill(s) if $data_skills[s] != nil
      end
    end
  rescue StandardError
  end

  # 狀態改變時同步招式清單（也修正舊存檔）：
  #  超賽大猿／超2大猿要有「超賽變身」，非大猿的超賽型態則移除（原本就有的除外）；
  #  托馬一行不保留重複的 246～248
  def self.ooz_skill_sync
    return unless $game_actors != nil and $data_skills != nil
    # 大猿狀態的基本招式：目前是大猿的角色一定有能量波三招、沒有大猿變身技（也修正讀入的舊存檔）；
    # 不是大猿時移除只屬於大猿的能量波三招（原本就會的除外）。托馬一行用自己的三招，不在此處理。
    OOZ_ALL.each_key do |id|
      next if OOZ_OWN_BASIC.include?(id)
      begin
        a = $game_actors[id]
        next if a == nil
        base = (GRANT_SKILLS[id] || [])
        if oozaru?(id)
          for s in OOZ_BASIC
            a.learn_skill(s) if $data_skills[s] != nil and !a.skill_learn?($data_skills[s])
          end
          for s in OOZ_TRANSFORM_SKILLS
            a.forget_skill(s) if $data_skills[s] != nil and a.skill_learn?($data_skills[s])
          end
        else
          for s in OOZ_BASIC
            a.forget_skill(s) if !base.include?(s) and $data_skills[s] != nil and a.skill_learn?($data_skills[s])
          end
        end
      rescue StandardError
      end
    end
    begin
      g = $game_actors[18]
      if g != nil and $data_skills[59] != nil
        if ssj2_hidden?(18, 59)
          g.forget_skill(59) if g.skill_learn?($data_skills[59])
        elsif !g.skill_learn?($data_skills[59]) and (GRANT_SKILLS[18] || []).include?(59)
          g.learn_skill(59)
        end
      end
    rescue StandardError
    end
    SSJ_REVERT_SKILL.each do |id, rv|
      a = $game_actors[id]
      next if a == nil or $data_skills[rv] == nil
      base = (GRANT_SKILLS[id] || [])
      if oozaru?(id) and ape_style(id) != :normal
        a.learn_skill(rv) unless a.skill_learn?($data_skills[rv])
      elsif !base.include?(rv) and a.skill_learn?($data_skills[rv])
        a.forget_skill(rv)
      end
    end
    [28, 29, 30].each do |id|
      a = $game_actors[id]
      next if a == nil
      base = (GRANT_SKILLS[id] || [])
      for s in OOZ_BASIC
        a.forget_skill(s) if !base.include?(s) and $data_skills[s] != nil and a.skill_learn?($data_skills[s])
      end
    end
  rescue StandardError
  end

  def self.set_new_oozaru(idx, on)
    id = OOZ_ACTOR_BY_INDEX[idx]
    return if id == nil
    $oozaru_flag = [] unless $oozaru_flag.is_a?(Array)
    $oozaru_flag[idx] = (on ? true : false)
    ooz_skill_adjust(id, on)
    if $partyc.is_a?(Array) and $cha_bigsize_on.is_a?(Array)
      i = $partyc.index(id)
      $cha_bigsize_on[i] = (on ? true : false) if i != nil and !on
    end
  rescue StandardError
  end

  # 超2大猿悟飯的「超龜派氣功(悟飯)」改播界王拳龜派氣功
  def self.remap_label(scene, label)
    if scene.instance_variable_get(:@attackcourse) == 0 and label == 64
      a = $partyc[scene.instance_variable_get(:@chanum).to_i]
      return 17 if a == 18 and ssj2?(18) and oozaru?(18)
    end
    label
  rescue StandardError
    label
  end

  class << self
    alias_method :kad_enh_chain_label_ooz, :chain_label unless method_defined?(:kad_enh_chain_label_ooz)
    def chain_label(scene, label)
      kad_enh_chain_label_ooz(scene, remap_label(scene, label))
    end
  end

  def self.map_ooz_gfx(lid)
    return nil unless lid.is_a?(Integer) and OOZ_ALL[lid] != nil and oozaru?(lid)
    return nil if OOZ_OLD[lid] != nil and lid != 5
    st = ape_style(lid)
    # 超賽／超2大猿用單人大格圖（$ 開頭，每格 64×64，四方向都有光圈且不被裁切）；讀不到時退回 chara7 小圖
    big = {:gold => '$加強版_大猿金', :ssj2 => '$加強版_大猿超2'}[st]
    key = APE_MAP_KEY[lid]
    go = gohan_outfit(lid)
    key = {:purple => ['ゴハン紫', 5], :suit => ['ベジータ', 3], :red => ['ゴクウ', 0]}[go] if go != nil
    if go != nil and st == :ssj2
      begin
        nm = '$加強版_大猿超2_' + key[0]
        Cache.character(nm)
        return [[nm, 0]]
      rescue StandardError
      end
    end
    if key != nil
      # 各角色服裝色的地圖大猿（一般：加強版_chara8；超賽：$加強版_大猿金_○○）
      begin
        if st == :normal
          Cache.character('加強版_chara8')
          return [['加強版_chara8', key[1]]]
        elsif st == :gold
          nm = '$加強版_大猿金_' + key[0]
          Cache.character(nm)
          return [[nm, 0]]
        end
      rescue StandardError
      end
    end
    if big != nil
      begin
        Cache.character(big)
        return [[big, 0]]
      rescue StandardError
      end
    end
    i = {:normal => 0, :gold => 1, :ssj2 => 2}[st]
    [['加強版_chara7', i]]
  rescue StandardError
    nil
  end
end

module Share
  # 大猿開關：原版 1～5 號照舊，新角色（6 號以後）由這裡處理；編號不明時用目前行動角色判斷
  alias_method :kad_enh_ooz_ext, :on_off_oozaru unless method_defined?(:kad_enh_ooz_ext) or private_method_defined?(:kad_enh_ooz_ext)
  def on_off_oozaru(no, on_off = 1)
    idx = no
    unless no.is_a?(Integer) and no >= 1
      a = KAD_ENH.cur_actor
      idx = KAD_ENH::OOZ_ALL[a] if a != nil and KAD_ENH::OOZ_ALL[a] != nil
    end
    if idx.is_a?(Integer) and idx >= 1 and idx <= 5
      r = kad_enh_ooz_ext(idx, on_off)
      begin
        id = KAD_ENH::OOZ_ACTOR_BY_INDEX[idx]
        KAD_ENH.ooz_skill_adjust(id, on_off == 0) if id != nil
      rescue StandardError
      end
      return r
    elsif idx.is_a?(Integer) and idx >= 6
      KAD_ENH.with_raw { KAD_ENH.set_new_oozaru(idx, on_off == 0) }
      begin
        a = $game_actors[KAD_ENH::OOZ_ACTOR_BY_INDEX[idx]]
        a.kad_clamp_hp_mp if a != nil and a.respond_to?(:kad_clamp_hp_mp)
      rescue StandardError
      end
      return nil
    end
    kad_enh_ooz_ext(no, on_off)
  end

  alias_method :kad_enh_off_oozaru_all_ext, :off_oozaru_all unless method_defined?(:kad_enh_off_oozaru_all_ext) or private_method_defined?(:kad_enh_off_oozaru_all_ext)
  def off_oozaru_all
    kad_enh_off_oozaru_all_ext
    begin
      KAD_ENH::OOZ_NEW.each do |id, idx|
        next unless $oozaru_flag.is_a?(Array) and $oozaru_flag[idx] == true
        next unless $cha_tactics.is_a?(Array) and $cha_tactics[3].is_a?(Array) and $cha_tactics[3][id] == 1
        on_off_oozaru(idx, 1)
      end
    rescue StandardError
    end
  end

  # 超賽變身／解除時，大猿狀態轉移到新型態
  KAD_SSJ_PAIR = {1 => [3, 14], 2 => [5, 18], 3 => [12, 19], 4 => [17, 20], 6 => [25, 26], 7 => [16, 32]}
  alias_method :kad_enh_ssj_ooz, :on_off_super_saiyazin unless method_defined?(:kad_enh_ssj_ooz) or private_method_defined?(:kad_enh_ssj_ooz)
  def on_off_super_saiyazin(no, on_off = 1)
    # 超賽變身的規則（只有在該角色「最高階」的大猿型態才會變回超賽）：
    #  - 一般大猿 → 超賽大猿（大猿狀態轉移，下方原流程處理）
    #  - 悟飯：超賽大猿 → 超2大猿（原流程：編號 5 開啟，大猿狀態跟著轉移）；超2大猿 → 解除大猿、維持超2
    #  - 其他角色：超賽大猿 → 解除大猿、維持超賽
    begin
      a = KAD_ENH.ssj_skill_actor
      if on_off == 0 and a != nil and $scene.class.to_s == "Scene_Db_Battle_Anime" and
         KAD_ENH::SSJ_REVERT_NO[a] != nil and KAD_ENH::SSJ_REVERT_NO[a].include?(no) and
         KAD_ENH.oozaru?(a) and KAD_ENH.ape_style(a) != :normal and
         !(a == 18 and KAD_ENH.ape_style(a) == :gold)
        KAD_ENH.ssj_skill_actor = nil
        keep = KAD_ENH.cur_actor
        KAD_ENH.cur_actor = a
        on_off_oozaru(KAD_ENH::OOZ_ALL[a], 1)
        KAD_ENH.cur_actor = keep
        i = $partyc.index(a)
        $cha_bigsize_on[i] = false if i != nil and $cha_bigsize_on.is_a?(Array)
        return nil
      end
    rescue StandardError
    end
    # 編號不明（例如已是超賽型態的角色再觸發變身）：原版會因 nil 編號出錯，直接略過
    unless no.is_a?(Integer)
      KAD_ENH.log("超賽變身編號不明，略過") rescue nil
      return nil
    end
    from = nil
    to = nil
    begin
      if no == 5
        from, to = (on_off == 0 ? [18, 18] : [18, 5])
      elsif KAD_SSJ_PAIR[no] != nil
        from, to = (on_off == 0 ? KAD_SSJ_PAIR[no] : KAD_SSJ_PAIR[no].reverse)
      end
      cur = ($super_saiyazin_flag.is_a?(Array) and $super_saiyazin_flag[no] == true)
      want = (on_off == 0)
      move = (from != nil and to != nil and from != to and cur != want and KAD_ENH.oozaru?(from))
    rescue StandardError
      move = false
    end
    if move
      keep = KAD_ENH.cur_actor
      KAD_ENH.cur_actor = from
      on_off_oozaru(KAD_ENH::OOZ_ALL[from], 1)
      KAD_ENH.cur_actor = keep
    end
    r = kad_enh_ssj_ooz(no, on_off)
    if move
      keep = KAD_ENH.cur_actor
      KAD_ENH.cur_actor = to
      on_off_oozaru(KAD_ENH::OOZ_ALL[to], 0)
      KAD_ENH.cur_actor = keep
      begin
        i = $partyc.index(to)
        $cha_bigsize_on[i] = true if i != nil and $cha_bigsize_on.is_a?(Array)
      rescue StandardError
      end
    end
    r
  end

  # 隊伍巨大化旗標：加上新大猿
  alias_method :kad_enh_inparty_ooz, :update_inparty_detail_status unless method_defined?(:kad_enh_inparty_ooz) or private_method_defined?(:kad_enh_inparty_ooz)
  def update_inparty_detail_status(*args)
    r = kad_enh_inparty_ooz(*args)
    begin
      if $partyc.is_a?(Array) and $cha_bigsize_on.is_a?(Array)
        for i in 0...$partyc.size
          id = $partyc[i]
          $cha_bigsize_on[i] = true if KAD_ENH::OOZ_NEW[id] != nil and KAD_ENH.oozaru?(id)
        end
      end
    rescue StandardError
    end
    r
  end

  # 戰鬥圖：大猿時改用大猿圖（戰鬥演出中依巨大化旗標決定大／小尺寸，其他畫面一律小尺寸）
  alias_method :kad_enh_sbcn_ooz, :set_battle_character_name unless method_defined?(:kad_enh_sbcn_ooz) or private_method_defined?(:kad_enh_sbcn_ooz)
  def set_battle_character_name(cha_no, pic_mode = 0)
    r = kad_enh_sbcn_ooz(cha_no, pic_mode)
    begin
      sp = KAD_ENH.swap_pic
      cha_no = sp[cha_no] if sp.is_a?(Hash) and sp[cha_no] != nil
      if KAD_ENH.oozaru?(cha_no)
        n = KAD_ENH.ape_pic(cha_no, pic_mode, !KAD_ENH.ape_big?(cha_no))
        r = n if n != nil
      end
    rescue StandardError
    end
    r
  end

  # 臉圖
  alias_method :kad_enh_face_ooz, :set_character_face unless method_defined?(:kad_enh_face_ooz) or private_method_defined?(:kad_enh_face_ooz)
  def set_character_face(column, row, *args)
    begin
      sp = KAD_ENH.swap_pic
      row = sp[row + 3] - 3 if row.is_a?(Integer) and sp.is_a?(Hash) and sp[row + 3] != nil
    rescue StandardError
    end
    rect, picture = kad_enh_face_ooz(column, row, *args)
    begin
      id = row + 3
      flags = args[3]
      if KAD_ENH::APE_FACE_ROW[id] != nil and KAD_ENH.oozaru?(id, flags)
        st = KAD_ENH.ape_style(id)
        r = KAD_ENH.ape_face_row(id)
        r = 20 if st == :ssj2
        r = (KAD_ENH::APE_FACE_GOLD[r] || r + 10) if st == :gold
        rect = Rect.new(column * 64, 64 * r, 64, 64)
        picture = ((args[0] == nil or args[0] == 0) ? Cache.picture("加強版_顔大猿") : "加強版_顔大猿")
      end
    rescue StandardError
    end
    return rect, picture
  end

  # 切入圖
  alias_method :kad_enh_cutin_ooz, :set_battle_cutin_name unless method_defined?(:kad_enh_cutin_ooz) or private_method_defined?(:kad_enh_cutin_ooz)
  def set_battle_cutin_name(cha_no)
    begin
      sp = KAD_ENH.swap_pic
      cha_no = sp[cha_no] if sp.is_a?(Hash) and sp[cha_no] != nil
    rescue StandardError
    end
    rect, picture = kad_enh_cutin_ooz(cha_no)
    begin
      if KAD_ENH::APE_FACE_ROW[cha_no] != nil and KAD_ENH.oozaru?(cha_no)
        r = {:normal => 0, :gold => 1, :ssj2 => 2}[KAD_ENH.ape_style(cha_no)]
        rect = Rect.new(0, 64 * r, 640, 64)
        picture = Cache.picture("加強版_大猿カットイン")
      end
    rescue StandardError
    end
    return rect, picture
  end
end

class Scene_Db_Battle_Anime
  # 大猿使用非大猿專用招式／組合技：演出期間改為一般尺寸（大猿小圖）
  alias_method :kad_enh_battle_start_ooz, :battle_start unless method_defined?(:kad_enh_battle_start_ooz) or private_method_defined?(:kad_enh_battle_start_ooz)
  def battle_start
    saved = []
    begin
      KAD_ENH.cur_actor = (@attackcourse == 0 ? $partyc[@chanum.to_i] : nil)
      KAD_ENH.ssj_skill_actor = nil
      if @attackcourse == 0 and @scombo_flag != true and KAD_ENH::SSJ_SKILL_LABELS.include?($cha_set_action[@chanum.to_i])
        KAD_ENH.ssj_skill_actor = $partyc[@chanum.to_i]
      end
      if @attackcourse == 0 and $cha_bigsize_on.is_a?(Array) and $partyc.is_a?(Array)
        label = $cha_set_action[@chanum.to_i]
        if @scombo_flag == true and !KAD_ENH.ape_only_combo?(self)
          for i in 0...$partyc.size
            if $cha_bigsize_on[i] == true and KAD_ENH.oozaru?($partyc[i])
              saved.push(i)
              $cha_bigsize_on[i] = false
            end
          end
        else
          i = @chanum.to_i
          if $cha_bigsize_on[i] == true and KAD_ENH.oozaru?($partyc[i]) and !KAD_ENH::APE_LABELS.include?(label)
            saved.push(i)
            $cha_bigsize_on[i] = false
          end
        end
      end
    rescue StandardError
      saved = []
    end
    begin
      kad_enh_battle_start_ooz
    ensure
      begin
        for i in saved
          $cha_bigsize_on[i] = true if KAD_ENH.oozaru?($partyc[i])
        end
      rescue StandardError
      end
      # 變身技即使演出被快速取消，也保證變身效果生效
      begin
        if @attackcourse == 0 and @scombo_flag != true
          lb = $cha_set_action[@chanum.to_i]
          @tec_tyousaiya = true if KAD_ENH::SSJ_SKILL_LABELS.include?(lb)
          @tec_oozaru = true if [61, 261, 272, 280, 288].include?(lb)
        end
      rescue StandardError
      end
    end
  end
end

# 地圖隊長小人：大猿狀態改用大猿圖（原色／金色／超2）
module KAD_ENH
  class << self
    alias_method :kad_enh_apply_leader_gfx_ooz, :apply_leader_gfx unless method_defined?(:kad_enh_apply_leader_gfx_ooz)
    def apply_leader_gfx(event, lid)
      og = map_ooz_gfx(lid)
      page = event.instance_variable_get(:@page)
      if page != nil and hide_page?(page)
        kad_enh_apply_leader_gfx_ooz(event, lid)
        return
      end
      cur = (page == nil ? '' : page.graphic.character_name.to_s)
      flying = (cur =~ /\Achara_fly\d*\z/) ? true : false
      if og != nil and !flying and page != nil and cur =~ /\Achara\d*\z/
        begin
          Cache.character(og[0][0])
          event.instance_variable_set(:@character_name, og[0][0])
          event.instance_variable_set(:@character_index, og[0][1])
          event.instance_variable_set(:@kad_gfx_over, true)
          return
        rescue StandardError
        end
      end
      kad_enh_apply_leader_gfx_ooz(event, lid)
    end

    alias_method :kad_enh_enforce_ooz, :enforce unless method_defined?(:kad_enh_enforce_ooz)
    def enforce
      kad_enh_enforce_ooz
      begin
        sig = ($oozaru_flag.is_a?(Array) ? $oozaru_flag.inspect : "") + ($super_saiyazin_flag.is_a?(Array) ? $super_saiyazin_flag.inspect : "")
        if sig != @ooz_sig
          @ooz_sig = sig
          $game_map.need_refresh = true if $game_map != nil and $game_map.respond_to?(:need_refresh=)
          ooz_skill_sync
        end
      rescue StandardError
      end
    end
  end
end

class Game_Event
  alias_method :kad_enh_refresh_ooz, :refresh unless method_defined?(:kad_enh_refresh_ooz) or private_method_defined?(:kad_enh_refresh_ooz)
  def refresh
    kad_enh_refresh_ooz
    begin
      lid = ($game_variables == nil ? nil : KAD_ENH.ss_adjust($game_variables[KAD_ENH::LEADER_VAR]))
      if KAD_ENH.map_ooz_gfx(lid) != nil and KAD_ENH.leader_event?(self)
        KAD_ENH.apply_leader_gfx(self, lid)
      end
    rescue StandardError
    end
  end
end

# 組合技等「直接寫死人物圖名」的戰鬥演出：隊伍中已大猿化（且未以大尺寸顯示）的角色，人物圖改用大猿小圖
module KAD_ENH
  APE_BASE_NAMES = [
    [3, ["ゴクウ"]], [14, ["ゴクウ(超)"]], [5, ["ゴハン"]], [18, ["ゴハン(超)", "ゴハン(超2)"]],
    [25, ["ゴハン(未来)"]], [26, ["ゴハン(未来超)"]], [12, ["ベジータ"]], [19, ["ベジータ(超)"]],
    [17, ["トランクス"]], [20, ["トランクス(超)"]], [16, ["バーダック"]], [32, ["バーダック(超)"]],
    [27, ["トーマ"]], [28, ["セリパ"]], [29, ["トテッポ"]], [30, ["パンブーキン"]],
    # 第二輪：超賽角色在組合技中被畫成一般型態時
    [14, ["ゴクウ"]], [18, ["ゴハン"]], [26, ["ゴハン(未来)"]], [19, ["ベジータ"]], [20, ["トランクス"]], [32, ["バーダック"]]
  ]
  APE_PIC_RE = /\A(?:加強版_)?(?:Z1_|Z2_|Z3_|ZG_|ZSSD_)?戦闘_(必殺技_)?(.+)\z/
  @ape_swap_busy = false
  def self.ape_swap_name(name)
    return nil if @ape_swap_busy
    return nil unless name.is_a?(String)
    return nil unless $scene.class.to_s == "Scene_Db_Battle_Anime"
    return nil unless $oozaru_flag.is_a?(Array) and $partyc.is_a?(Array)
    m = APE_PIC_RE.match(name)
    return nil if m == nil
    base = m[2]
    return nil if base.include?("大猿") or base.include?("敵_")
    @ape_swap_busy = true
    begin
      for pair in APE_BASE_NAMES
        id = pair[0]
        next unless pair[1].include?(base)
        i = $partyc.index(id)
        if i == nil and swap_pic.is_a?(Hash)
          swap_pic.each { |k, v| i = $partyc.index(k) if v == id and i == nil }
        end
        next if i == nil
        next unless oozaru?(id)
        next if $cha_bigsize_on.is_a?(Array) and $cha_bigsize_on[i] == true
        n = ape_pic(id, (m[1] == nil ? 0 : 1), true)
        return n if n != nil
      end
      sp = swap_pic
      if sp.is_a?(Hash) and $scene.respond_to?(:set_battle_character_name)
        sp.each do |b, f|
          prim = APE_BASE_NAMES.find { |pr| pr[0] == b }
          next if prim == nil or !prim[1].include?(base)
          next if oozaru?(f)
          n = $scene.set_battle_character_name(f, (m[1] == nil ? 0 : 1))
          return n if n.is_a?(String) and n != name
        end
      end
    ensure
      @ape_swap_busy = false
    end
    nil
  rescue StandardError
    @ape_swap_busy = false
    nil
  end
end

module Cache
  class << self
    alias_method :kad_enh_picture_ape, :picture unless method_defined?(:kad_enh_picture_ape) or private_method_defined?(:kad_enh_picture_ape)
    def picture(filename, *args)
      alt = nil
      begin
        alt = KAD_ENH.ape_swap_name(filename)
      rescue StandardError
        alt = nil
      end
      if alt != nil and alt != filename
        begin
          return kad_enh_picture_ape(alt, *args)
        rescue StandardError
        end
      end
      kad_enh_picture_ape(filename, *args)
    end
  end
end

# 共通事件 9「必殺技設定」會依劇情進度讓角色遺忘技能（例如 Z2 以後悟飯的大猿變身、托馬的全力火焰彈）。
# 原版在大猿變身／解除、讀檔時都會呼叫它；地圖上每 10 格畫面會補回，但戰鬥前或戰鬥中不會。
# 這裡在「事件 9 執行完」與「卡牌戰鬥畫面開始」時立即補回加強版授予的技能（大猿狀態的變身技能除外）。
module KAD_ENH
  def self.after_skill_event
    regrant_skills
    ooz_skill_sync
  rescue StandardError
  end
end

module Share
  alias_method :kad_enh_run_ce_regrant, :run_common_event unless method_defined?(:kad_enh_run_ce_regrant) or private_method_defined?(:kad_enh_run_ce_regrant)
  def run_common_event(event_no)
    r = kad_enh_run_ce_regrant(event_no)
    KAD_ENH.after_skill_event if event_no == 9
    r
  end
end

class Scene_Db_Battle
  if (method_defined?(:start) or private_method_defined?(:start)) and !(method_defined?(:kad_enh_start_regrant) or private_method_defined?(:kad_enh_start_regrant))
    alias_method :kad_enh_start_regrant, :start
  end
  if method_defined?(:kad_enh_start_regrant) or private_method_defined?(:kad_enh_start_regrant)
    def start(*args)
      KAD_ENH.after_skill_event
      kad_enh_start_regrant(*args)
    end
  end
end

#==============================================================================
# ■ 加強版修正（主線 BOSS 被打倒後強制變身）
#   只限下列主線劇情戰鬥（時之間重打、競技場等其他戰鬥維持原版）：
#     155  Z1 貝吉塔            12 → 26  貝吉塔(大猿)
#     511  Z2 達列斯＋史拉格    59 → 70  達列斯(大猿)、60 → 71 史拉格(巨大化)
#     6086 ZG 達列斯軍          59 → 70
#     6116 ZG 史拉格軍          60 → 71
#     6261 ZG 達列斯軍（強）    233 → 222
#     6326 ZG 史拉格軍（強）    255 → 223
#     6411 ZG 幽靈戰士一味      233 → 222、255 → 223
#   1. 這些戰鬥中，原版「HP 低於一定比例時可能自己變身」的招式停用（沿用原版的「本場已變身」旗標）。
#   2. 普通型態 HP 歸零時不判定擊倒，改為立即變身，HP／KI 回滿；每個敵人每場只變身一次。
#      變身後再被打倒才算擊倒（被切尾巴變回普通型態後，再打倒也算擊倒）。
#   3. 變身後數值＝普通型態數值 × 我方大猿倍率（HP、KI、攻擊、防禦 ×1.8，速度 ×1.5），
#      只在這些戰鬥中生效，不改 Enemies 資料檔，任何經驗值倍率檔都適用。
#==============================================================================
module KAD_ENH
  FORCE_FORM = {
    155  => {12 => 26},
    511  => {59 => 70, 60 => 71},
    6086 => {59 => 70},
    6116 => {60 => 71},
    6261 => {233 => 222},
    6326 => {255 => 223},
    6411 => {233 => 222, 255 => 223},
    9134 => {12 => 26},          # 時之間：貝吉塔
    9349 => {59 => 70, 60 => 71} # 時之間：達列斯＋史拉格
  }
  FORCE_RATE = {:maxhp => 1.8, :maxmp => 1.8, :atk => 1.8, :def => 1.8, :agi => 1.3}
  SSJ_ENEMY_RATE = {:maxhp => 2.0, :maxmp => 2.0, :atk => 2.0, :def => 2.0, :agi => 1.3}
  # 第 N 次變身的倍率（相對於「變身前第一型態」的原始數值）：1 次 ×1.3、2 次 ×1.6、3 次 ×1.8、4 次 ×2
  STAGE_RATE = [nil, 1.3, 1.6, 1.8, 2.0]
  # 速度（agi）另外計算：第 1 次 ×1.2、第 2 次 ×1.25、第 3 次 ×1.3、第 4 次 ×1.4
  STAGE_AGI_RATE = [nil, 1.2, 1.25, 1.3, 1.4]
  # 變身後敵人編號 => [第一型態編號, 第幾次變身 或 :ape（大猿／巨大化，同我方大猿倍率）或 :ssj（超賽，同我方超賽 ×2）]
  # 只要該敵人出現（主線劇情、時之間、競技場），數值一律＝第一型態原始數值 × 倍率。
  # 沒有「第一型態」可對照的敵人（布羅利 150 為空殼、強化版薩博 245、覺醒系 256 以上）不改。
  # 布羅利：151(超) 為本作最早出現的型態，視為基準，152(全力) 為其第 1 次變身。
  FORM_TABLE = {
    17 => [16, 1], 46 => [45, 1],
    54 => [53, 1], 55 => [53, 2], 56 => [53, 3], 57 => [53, 4],
    26 => [12, :ape], 58 => [12, :ssj],
    70 => [59, :ape], 71 => [60, :ape], 222 => [233, :ape], 223 => [255, :ape],
    121 => [120, 1], 128 => [127, 1], 129 => [127, 2], 135 => [127, 3],
    139 => [138, 1], 143 => [142, 1], 152 => [151, 1], 182 => [181, 1], 253 => [154, 1]
  }
  FORCE_LIMIT = {:maxhp => 999999999, :maxmp => 999999999, :atk => 999999, :def => 999999, :agi => 999999}
  class << self
    attr_accessor :force_event, :force_done
  end

  # 目前是否在強制變身戰鬥中（由 battle_process 設定，且劇情事件編號一致）
  def self.force_map
    ev = @force_event
    return nil if ev == nil
    return nil unless $game_variables != nil and $game_variables[41] == ev
    FORCE_FORM[ev]
  rescue StandardError
    nil
  end

  # 變身後的敵人編號 → 普通型態編號
  def self.force_base_of(eid)
    m = force_map
    return nil if m == nil
    m.each { |b, t| return b if t == eid }
    nil
  end

  def self.form_rate(info, kind)
    t = info[1]
    return FORCE_RATE[kind] if t == :ape
    return SSJ_ENEMY_RATE[kind] if t == :ssj
    (kind == :agi ? STAGE_AGI_RATE[t] : STAGE_RATE[t])
  end

  def self.force_stat(enemy, kind, v)
    return v unless v.is_a?(Numeric)
    info = FORM_TABLE[enemy.id]
    return v if info == nil
    b = info[0]
    return v if $data_enemies == nil or $data_enemies[b] == nil
    raw = ("kad_raw_e_" + kind.to_s).intern
    bv = $data_enemies[b].send(raw)
    return v unless bv.is_a?(Numeric)
    r = form_rate(info, kind)
    return v if r == nil
    n = (bv * r).floor
    lim = FORCE_LIMIT[kind]
    n = lim if n > lim
    n < 1 ? 1 : n
  rescue StandardError
    v
  end

  # 戰鬥開始前：記錄是否為強制變身戰鬥，並停用原版自行變身
  def self.force_setup(event_no)
    @force_done = []
    if FORCE_FORM.has_key?(event_no)
      @force_event = event_no
      bases = FORCE_FORM[event_no].keys
      $battle_begi_oozaru_run = true if bases.include?(12)
      $battle_tare_oozaru_run = true if bases.include?(59) or bases.include?(233)
      $battle_sura_big_run = true if bases.include?(60) or bases.include?(255)
    else
      @force_event = nil
    end
  rescue StandardError
    @force_event = nil
  end

  def self.force_clear
    @force_event = nil
    @force_done = []
    @force_pending = {}
  end

  # 變身招式（原版敵方招式）：普通型態編號 => 招式編號
  FORCE_TF_SKILL = {12 => 373, 59 => 644, 233 => 644, 60 => 645, 255 => 645}

  # 敵人行動選擇後：待命中的敵人改用變身招式
  def self.force_action(slot, cur)
    return cur unless @force_pending.is_a?(Hash) and @force_pending[slot] != nil
    return cur if force_map == nil
    sk = FORCE_TF_SKILL[$battleenemy[slot]]
    return cur if sk == nil or $data_skills == nil or $data_skills[sk] == nil
    sk + 10
  rescue StandardError
    cur
  end

  # 每格畫面：待命中的敵人已由原版演出換成變身後編號 → HP／KI 回滿、結束待命
  def self.force_watch
    return unless @force_pending.is_a?(Hash) and !@force_pending.empty?
    return unless $battleenemy.is_a?(Array) and $enehp.is_a?(Array)
    @force_pending.keys.each do |slot|
      to = @force_pending[slot]
      if $battleenemy[slot] == to
        @force_pending.delete(slot)
        @force_done = [] unless @force_done.is_a?(Array)
        @force_done[slot] = true
        $enehp[slot] = $data_enemies[to].maxhp
        $enemp[slot] = $data_enemies[to].maxmp if $enemp.is_a?(Array)
        $enedeadchk[slot] = false if $enedeadchk.is_a?(Array)
        log("主線強制變身完成 位置=" + slot.to_s + " 敵人" + to.to_s + " HP=" + $enehp[slot].to_s) rescue nil
      elsif $enedeadchk.is_a?(Array) and $enedeadchk[slot] == true
        # 待命中再被打倒：維持 HP 1，等變身
        $enedeadchk[slot] = false
        $enehp[slot] = 1
        $battle_enedead_cha_no[slot] = nil if $battle_enedead_cha_no.is_a?(Array)
      end
    end
  rescue StandardError
  end

  # 我方攻擊造成傷害並做完死亡判定後呼叫
  def self.force_after_damage(course, slot)
    m = force_map
    return if m == nil
    return unless $battleenemy.is_a?(Array) and $enehp.is_a?(Array)
    @force_done = [] unless @force_done.is_a?(Array)
    if course == 0 and slot.is_a?(Integer) and $enedeadchk.is_a?(Array) and $enedeadchk[slot] == true
      self_dead = ($eneselfdeadchk.is_a?(Array) and $eneselfdeadchk[slot] == true)
      to = m[$battleenemy[slot]]
      if to != nil and !self_dead and @force_done[slot] != true and $data_enemies[to] != nil
        # 先不倒下（HP 1），等他下一次行動時用原版的變身招式（含原版演出）變身
        @force_pending = {} unless @force_pending.is_a?(Hash)
        @force_pending[slot] = to
        $enehp[slot] = 1
        $enedeadchk[slot] = false
        $battle_enedead_cha_no[slot] = nil if $battle_enedead_cha_no.is_a?(Array)
        log("主線強制變身待命 事件=" + @force_event.to_s + " 位置=" + slot.to_s + " 下次行動變為敵人" + to.to_s)
      end
    end
    force_watch
    # 被切尾巴變回普通型態時，HP 不可超過普通型態上限
    for x in 0...$battleenemy.size
      e = $data_enemies[$battleenemy[x]]
      next if e == nil or !$enehp[x].is_a?(Numeric)
      mx = e.maxhp
      $enehp[x] = mx if mx.is_a?(Numeric) and $enehp[x] > mx
    end
  rescue StandardError
  end
end

if defined?(RPG) and defined?(RPG::Enemy)
  RPG::Enemy.class_eval do
    [:maxhp, :maxmp, :atk, :def, :agi].each do |kind|
      raw = ("kad_raw_e_" + kind.to_s).intern
      next unless method_defined?(kind) or method_defined?(raw)
      alias_method raw, kind unless method_defined?(raw) or private_method_defined?(raw)
      define_method(kind) do
        KAD_ENH.force_stat(self, kind, send(raw))
      end
    end
  end
end

class Event_Main
  if (method_defined?(:battle_process) or private_method_defined?(:battle_process)) and !(method_defined?(:kad_enh_battle_process_force) or private_method_defined?(:kad_enh_battle_process_force))
    alias_method :kad_enh_battle_process_force, :battle_process
  end
  if method_defined?(:kad_enh_battle_process_force) or private_method_defined?(:kad_enh_battle_process_force)
    def battle_process(event_no)
      KAD_ENH.force_setup(event_no)
      kad_enh_battle_process_force(event_no)
    end
  end
end

class Scene_Db_Battle
  if (method_defined?(:my_terminate) or private_method_defined?(:my_terminate)) and !(method_defined?(:kad_enh_my_terminate_force) or private_method_defined?(:kad_enh_my_terminate_force))
    alias_method :kad_enh_my_terminate_force, :my_terminate
  end
  if method_defined?(:kad_enh_my_terminate_force) or private_method_defined?(:kad_enh_my_terminate_force)
    def my_terminate(*args)
      r = kad_enh_my_terminate_force(*args)
      KAD_ENH.force_clear
      r
    end
  end
end

class Scene_Db_Battle_Anime
  if (method_defined?(:chk_battle_damage) or private_method_defined?(:chk_battle_damage)) and !(method_defined?(:kad_enh_cbd_force) or private_method_defined?(:kad_enh_cbd_force))
    alias_method :kad_enh_cbd_force, :chk_battle_damage
  end
  if method_defined?(:kad_enh_cbd_force) or private_method_defined?(:kad_enh_cbd_force)
    def chk_battle_damage(*args)
      r = kad_enh_cbd_force(*args)
      KAD_ENH.force_after_damage(@attackcourse, @enenum)
      r
    end
  end
end

#==============================================================================
# ■ 加強版：遊戲內修改選單（CHEAT_MENU = true 時才有）
#   地圖上按 F5（或同時按 L＋R）開啟。選單開啟期間遊戲暫停（不切換場景，不影響地圖上的卡片視窗與事件）。
#   共有經驗值／CAP、卡片（持有上限與各卡數量）、戰後獎勵倍率（經驗值／CAP／SP／ZP）、組合技熟練度；
#   角色：等級、經驗值、HP、HP上限、KI、KI上限、攻擊、防禦、速度、ZP，以及各必殺技熟練度。
#   A 減少、S 增加、←→ 或 Shift 切換增減量（1～10,000,000）、D 鎖定／解鎖、Enter 進入、Esc 返回。
#   有選單的版本：卡片、共有經驗值／CAP、ZP 預設維持原版數值，不自動補滿或鎖定，由玩家自行設定。
#   能力值改的是「原始數值」；超賽／大猿時遊戲會再乘上變身倍率（畫面另外顯示有效值）。
#   鎖定：每格畫面把數值寫回鎖定值；HP／KI 鎖定時受到傷害也不會減少。
#   鎖定資料存在隊伍資料內，會跟著存檔保存；換成沒有選單的版本時鎖定不會生效。
#==============================================================================
module KAD_ENH
  MENU_NAMES = {3 => "悟空", 4 => "比克", 5 => "悟飯", 6 => "克林", 7 => "飲茶", 8 => "天津飯", 9 => "餃子",
    10 => "琪琪", 11 => "亞奇洛貝", 12 => "貝吉塔", 13 => "內爾", 14 => "超悟空", 15 => "青年", 16 => "巴達克",
    17 => "特蘭克斯", 18 => "超悟飯", 19 => "超貝吉塔", 20 => "超特蘭克斯", 21 => "18號", 22 => "17號", 23 => "16號",
    24 => "龜仙人", 25 => "未來悟飯", 26 => "超未來悟飯", 27 => "多瑪", 28 => "莎莉巴", 29 => "多達布", 30 => "普普堅",
    31 => "撒旦", 32 => "超巴達克"}
  MENU_SKILL_TW = {
    1 => "沖擊波", 2 => "能量波", 3 => "多重能量波", 4 => "太陽拳", 5 => "龜派氣功", 6 => "界王拳",
    7 => "界王拳龜派氣功", 18 => "元氣彈", 19 => "超級元氣彈", 20 => "超級元氣彈(事件)", 21 => "氣功波", 22 => "氣合炮",
    23 => "超級氣功波", 24 => "連氣彈", 25 => "氣投炮", 26 => "超級龜派氣功", 27 => "瞬間移動龜派氣功", 29 => "超賽變身",
    31 => "魔光炮", 32 => "爆裂波", 33 => "眼部怪光線", 34 => "魔口炮", 35 => "爆裂魔光炮", 36 => "魔貫光殺炮",
    37 => "魔激炮", 38 => "魔空波", 39 => "激烈光彈", 40 => "魔空包圍彈", 41 => "全功率魔貫光殺炮", 46 => "魔光炮",
    47 => "魔閃光", 48 => "龜派氣功", 49 => "爆裂魔彈", 50 => "超魔彈", 51 => "大猿變身", 52 => "爆裂沖擊",
    53 => "激烈魔閃光", 54 => "超級龜派氣功", 55 => "親子龜派氣功", 59 => "超賽變身", 61 => "能量彈", 62 => "龜派氣功",
    63 => "擴散能量波", 64 => "氣圓斬", 65 => "氣圓烈斬", 71 => "狼牙風風拳", 72 => "龜派氣功", 73 => "操氣彈",
    74 => "超級操氣彈", 75 => "新狼牙風風拳", 81 => "能量波", 82 => "四身拳", 83 => "氣功炮", 84 => "四身拳氣功炮",
    85 => "新氣功炮", 91 => "洞洞波", 92 => "超能力", 93 => "精神攻擊", 94 => "念力", 95 => "全力洞洞波",
    101 => "沖擊波", 102 => "光束", 103 => "氣功爆彈", 104 => "超級氣功爆彈", 105 => "悟空救我", 106 => "爆裂亂舞",
    107 => "芭蕉扇", 121 => "能量波", 122 => "多重能量波", 123 => "爆發波", 124 => "伽力克炮", 125 => "大爆炸攻擊",
    127 => "千兆爆能炮", 128 => "光子炸彈", 129 => "氣圓斬", 130 => "終極閃光", 133 => "超賽變身", 141 => "能量波",
    142 => "魔口炮", 143 => "大能量波", 144 => "那美戰士", 145 => "魔貫光殺炮", 146 => "神秘閃光", 147 => "能量波",
    148 => "大能量波", 149 => "爆發波", 150 => "賽亞精神", 151 => "復仇標槍", 152 => "靈魂加農", 155 => "超級復仇標槍",
    158 => "超賽變身", 159 => "能量波", 160 => "大能量波", 161 => "爆發波", 162 => "賽亞精神", 163 => "復仇標槍",
    164 => "靈魂加農", 169 => "能量波", 170 => "能量波", 171 => "能量波", 172 => "劍擊", 173 => "爆發波",
    174 => "魔閃光", 176 => "烈焰攻擊", 177 => "閃耀劍擊", 178 => "烈弧攻擊", 179 => "脈衝碎裂", 180 => "神滅擊",
    181 => "終結爆裂", 185 => "超賽變身", 191 => "能量波", 192 => "多重能量波", 193 => "大能量波", 194 => "氣圓斬",
    195 => "加速舞", 198 => "能量波動", 201 => "能量波", 202 => "多重能量波", 203 => "大能量波", 204 => "加速舞",
    208 => "能量波動", 211 => "能量波", 212 => "多重能量波", 213 => "大能量波", 214 => "火箭飛拳", 215 => "地獄閃光",
    216 => "全功率地獄閃光", 217 => "自爆", 225 => "殘像拳", 226 => "元祖龜派氣功", 227 => "催眠拳", 228 => "萬國驚天掌",
    229 => "MAX龜派氣功", 230 => "魔封波", 236 => "魔光炮", 237 => "魔閃光", 238 => "超爆波", 239 => "激烈魔閃光",
    240 => "魔貫光殺炮", 241 => "超級龜派氣功", 242 => "爆裂亂舞", 245 => "超賽變身", 246 => "能量波", 247 => "多重能量波",
    248 => "大能量波", 249 => "火焰狙擊", 250 => "全功率火焰狙擊", 251 => "大猿變身", 255 => "能量波", 256 => "多重能量波",
    257 => "大能量彈", 259 => "歇斯底裡的塞亞女士", 260 => "狩獵之箭", 262 => "大猿變身", 265 => "能量波", 266 => "多重能量波",
    267 => "大能量波", 268 => "憤怒攻擊", 269 => "憤怒加農", 270 => "大猿變身", 273 => "能量波", 274 => "多重能量波",
    275 => "大能量波", 276 => "巨型彈射", 277 => "巨型加農", 278 => "大猿變身", 701 => "師徒攻擊", 702 => "賽亞人無雙(悟空＆悟飯）",
    703 => "賽亞人無雙(悟空＆巴達克）", 704 => "雙重沖擊波", 705 => "舍身攻擊", 706 => "龜派亂舞", 707 => "操氣氣圓斬", 708 => "聚合元氣彈",
    709 => "雙重洞洞波", 710 => "超能力氣功炮", 711 => "狼鶴相打陣", 712 => "地球人強襲", 713 => "伽力克龜派氣功", 714 => "洞洞龜派氣功",
    718 => "地獄螺旋", 719 => "雙重氣圓斬", 720 => "伽力克爆裂", 721 => "最終加農", 722 => "氣的開放", 723 => "沉睡的力量",
    725 => "OS射擊(巴達克＆比克)", 726 => "雙重魔閃光(悟飯＆特蘭克斯)", 728 => "答案是8！", 730 => "龜仙流龜派氣功", 732 => "賽亞攻擊(多瑪＆普普堅)", 733 => "OS射擊(巴達克＆多瑪)",
    734 => "賽亞攻擊(莎莉巴＆多達布)", 735 => "OS射擊(巴達克＆莎莉巴)", 736 => "OS射擊(巴達克＆多達布)", 737 => "OS射擊(巴達克＆普普堅)", 738 => "三大超級賽亞人", 739 => "世上最強的傢伙",
    740 => "合金粉碎", 741 => "走開！", 742 => "賽亞人強襲", 743 => "OS射擊(比克＆17號)", 744 => "不可能躲開噠！", 745 => "行動封印！",
    746 => "雙重殘像拳(悟空＆克林)", 747 => "師徒攻擊(F悟飯＆特蘭克斯)", 748 => "謝了飲茶！", 749 => "雙重殘像拳(克林＆龜仙人)", 750 => "攻擊啊！悟飯！！", 751 => "謝謝你比克",
    752 => "由我們來解決！！", 753 => "擴散氣功炮", 754 => "不要欺負媽媽！", 755 => "OS射擊(比克＆貝吉塔)", 756 => "你大意了吧！", 757 => "比克！？",
    758 => "往地球的方向去了喲！", 759 => "意外默契的兩個人", 760 => "雙重魔貫光殺炮(比克＆青年)", 761 => "老師傅和徒孫", 762 => "雙重斬擊", 763 => "伽力克龜派氣功？",
    764 => "親子龜派氣功", 765 => "OS射擊(多瑪＆莎莉巴)", 766 => "OS射擊(多瑪＆多達布)", 767 => "OS射擊(莎莉巴＆普普堅)", 768 => "OS射擊(多達布＆普普堅)", 769 => "雙重魔貫光殺炮(F悟飯＆青年)",
    770 => "媽媽由我來保護！", 772 => "三重魔閃光", 773 => "三重魔貫光殺炮", 774 => "OS射擊(比克＆18號)", 775 => "OS射擊(比克＆16號)", 776 => "OS射擊(F悟飯＆18號)",
    777 => "OS射擊(F悟飯＆17號)", 778 => "OS射擊(F悟飯＆16號)", 779 => "OS射擊(F悟飯＆貝吉塔)", 780 => "超爆力魔波(比克＆F悟飯)", 781 => "雙重攻擊(天津飯＆特蘭克斯)", 782 => "雙重攻擊(餃子＆特蘭克斯)",
    783 => "別把悟飯捲進來!", 784 => "別把悟空捲進來！", 785 => "戰鬥民族賽亞人", 786 => "雙重龜派氣功(悟空)", 787 => "雙重龜派氣功(悟飯)", 788 => "雙重龜派氣功(克林)",
    789 => "雙重龜派氣功(飲茶)", 790 => "雙重龜派氣功(F悟飯)", 791 => "龜派亂舞(親子)", 792 => "人造人強襲", 793 => "我會把那時欠的人情還你！", 794 => "我會把那時欠的人情還你！",
    795 => "好像有欠你次人情", 796 => "我會幫你的！", 797 => "我來幫你了！", 798 => "這次我來幫你了", 799 => "超越流派的連攜(天津飯)", 800 => "超越流派的連攜(餃子)",
    801 => "雙重魔封波(比克)", 802 => "雙重魔封波(青年)", 803 => "勇氣龜派氣功", 804 => "絕好的機會！", 805 => "把我打個半死吧！", 806 => "超級賽亞人孫悟空",
    807 => "對我們來說沒有不可能！", 808 => "獻身攻擊", 809 => "地球超決戰", 810 => "果然是配合默契的兩人", 811 => "腳下沒有人了哦！", 813 => "新狼鶴相打陣",
    814 => "超操氣圓烈斬", 815 => "烈戰人造人", 816 => "讓開！我來破壞！", 817 => "讓開！混蛋！", 819 => "雙重眼睛射線", 820 => "超能力氣功炮改",
    821 => "激烈魔閃光彈", 822 => "最終爆裂", 823 => "最終龜派氣功", 824 => "未來的Z戰士", 825 => "意念氣圓烈斬", 826 => "謝了飲茶改！",
    827 => "雙重爆裂(貝吉塔＆特蘭克斯)", 828 => "雙重爆裂(F悟飯＆特蘭克斯)", 829 => "雙重爆裂(比克＆特蘭克斯)", 830 => "雙重爆裂(比克＆貝吉塔)", 831 => "雙重爆裂(貝吉塔＆F悟飯)", 832 => "雙重爆裂(巴達克＆比克)",
    833 => "雙重爆裂(巴達克＆貝吉塔)", 834 => "雙重爆裂(巴達克＆特蘭克斯)", 835 => "雙重爆裂(巴達克＆F悟飯)", 838 => "戰場的女神", 839 => "親子亂舞(悟飯)", 840 => "親子亂舞(F悟飯)",
    841 => "相信的心", 842 => "破壞月亮的人", 843 => "FOS射擊(巴達克＆多瑪)", 844 => "FOS射擊(巴達克＆莎莉巴)", 845 => "FOS射擊(巴達克＆多達布)", 846 => "FOS射擊(巴達克＆普普堅)",
    847 => "FOS射擊(多瑪＆莎莉巴)", 848 => "FOS射擊(多瑪＆多達布)", 849 => "FOS射擊(多瑪＆普普堅)", 850 => "FOS射擊(莎莉巴＆多達布)", 851 => "FOS射擊(莎莉巴＆普普堅)", 852 => "FOS射擊(多達布＆普普堅)",
    853 => "FOS射擊(比克＆18號)", 854 => "FOS射擊(比克＆17號)", 855 => "FOS射擊(比克＆16號)", 856 => "FOS射擊(F悟飯＆18號)", 857 => "FOS射擊(F悟飯＆17號)", 858 => "FOS射擊(F悟飯＆16號)",
    859 => "FOS射擊(F悟飯＆貝吉塔)", 860 => "師徒攻擊改(比克＆F悟飯)", 861 => "那美克勇士", 862 => "弟子組合攻擊(F悟飯＆青年)", 863 => "你也和比克一樣！", 864 => "快走開！",
    865 => "悟空不會讓你得逞的！(18號)", 866 => "悟空不會讓你得逞的！(17號)", 867 => "悟空不會讓你得逞的！(16號)", 868 => "不要緊吧 琪琪！？", 869 => "別讓我照顧你！", 870 => "老東西就退下吧！",
    871 => "FOS射擊(F悟飯＆多瑪)", 872 => "FOS射擊(F悟飯＆莎莉巴)", 873 => "FOS悟飯(F悟飯＆多達布)", 874 => "FOS射擊(F悟飯＆普普堅)", 875 => "師徒攻擊？(悟飯＆青年)", 876 => "決死的超元氣玉",
    877 => "熱愛自然的人", 879 => "超級洞洞波"
  }
  MENU_STATS = [["level", "等級"], ["exp", "經驗值"], ["hp", "HP"], ["maxhp", "HP上限"], ["mp", "KI"], ["maxmp", "KI上限"],
    ["atk", "攻擊"], ["def", "防禦"], ["agi", "速度"], ["zp", "ZP"]]
  MENU_KEYS = ["exp", "level", "maxhp", "hp", "maxmp", "mp", "atk", "def", "agi", "zp"]
  MENU_STEPS = [1, 10, 100, 1000, 10000, 100000, 1000000, 10000000]
  # 戰後獎勵倍率可選值
  RATE_CHOICES = [1, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100, 200, 300, 400, 500, 600, 700, 800, 900,
    1000, 1500, 2000, 3000, 5000, 7500, 10000, 100000, 1000000]
  RATE_KINDS = [["exp", "經驗值"], ["cap", "CAP"], ["sp", "SP（技能點數）"], ["zp", "ZP"]]
  SHARED_VARS = [[305, "共有經驗值"], [25, "CAP"]]
  SHARED_MAX = 99999999      # RPG Maker VX 變數上限
  CARD_MAX = 99              # 卡片持有上限（原版程式寫死的上限）
  MENU_KEY = (defined?(Input::F5) ? Input::F5 : nil)
  # 開啟選單：鍵盤 F5，或同時按住 L＋R（鍵盤 Q＋W／PageUp＋PageDown；手把或手機虛擬按鍵的 L、R 鍵）。
  # 地圖畫面原本沒有使用 L、R 鍵，不會和原版操作衝突。
  def self.menu_key_trigger?
    return true if MENU_KEY != nil and Input.trigger?(MENU_KEY)
    if Input.press?(Input::L) and Input.press?(Input::R)
      return true if Input.trigger?(Input::L) or Input.trigger?(Input::R)
    end
    false
  rescue StandardError
    false
  end

  def self.menu_on?
    CHEAT_MENU == true
  end

  # 鎖定資料（只讀；沒有時回傳 nil）
  def self.menu_lock_data
    return nil unless menu_on? and $game_party != nil
    h = $game_party.instance_variable_get(:@kad_locks)
    h.is_a?(Hash) ? h : nil
  rescue StandardError
    nil
  end

  def self.menu_lock_data!
    h = menu_lock_data
    if h == nil
      h = {"a" => {}, "s" => {}}
      $game_party.instance_variable_set(:@kad_locks, h)
    end
    h["a"] = {} unless h["a"].is_a?(Hash)
    h["s"] = {} unless h["s"].is_a?(Hash)
    h
  end

  def self.lock_value(actor_id, key)
    h = menu_lock_data
    return nil if h == nil or !h["a"].is_a?(Hash)
    t = h["a"][actor_id]
    return nil unless t.is_a?(Hash)
    v = t[key]
    v.is_a?(Integer) ? v : nil
  rescue StandardError
    nil
  end

  def self.skill_lock_value(sid)
    h = menu_lock_data
    return nil if h == nil or !h["s"].is_a?(Hash)
    v = h["s"][sid]
    v.is_a?(Integer) ? v : nil
  rescue StandardError
    nil
  end

  def self.menu_name(id)
    n = MENU_NAMES[id]
    return n if n != nil
    a = $game_actors[id] rescue nil
    (a != nil and a.name.to_s != "") ? a.name.to_s : ("角色" + id.to_s)
  end

  def self.menu_skill_name(sid)
    n = MENU_SKILL_TW[sid]
    return n if n != nil
    sk = $data_skills[sid] rescue nil
    return ("技能" + sid.to_s) if sk == nil
    d = sk.description.to_s.strip
    d != "" ? d : sk.name.to_s
  end

  def self.menu_final_level(a)
    v = (a.respond_to?(:final_level) ? a.final_level : 99)
    v.is_a?(Integer) ? v : 99
  rescue StandardError
    99
  end

  def self.menu_call(a, m, dflt)
    v = (a.respond_to?(m) ? a.send(m) : dflt)
    v.is_a?(Integer) ? v : dflt
  rescue StandardError
    dflt
  end

  # 原始數值
  def self.menu_get(a, key)
    case key
    when "level" then a.level
    when "exp" then a.exp
    when "hp" then a.hp
    when "mp" then a.mp
    when "zp" then (($zp.is_a?(Array) and $zp[a.id].is_a?(Integer)) ? $zp[a.id] : 0)
    else with_raw { a.send(key.intern) }
    end
  end

  # 遊戲實際使用的數值（變身倍率後）
  def self.menu_eff(a, key)
    case key
    when "maxhp", "maxmp", "atk", "def", "agi" then a.send(key.intern)
    else menu_get(a, key)
    end
  end

  def self.menu_range(a, key)
    case key
    when "level" then [1, menu_final_level(a)]
    when "exp" then [0, [menu_call(a, :exp_limit, 99999999), 9999999999].min]
    when "hp" then [1, [a.maxhp, 1].max]
    when "mp" then [0, [a.maxmp, 0].max]
    when "maxhp" then [1, menu_call(a, :maxhp_limit, 9999)]
    when "maxmp" then [1, menu_call(a, :maxmp_limit, 9999)]
    when "zp" then [0, ZP_MAX]
    else [1, menu_call(a, :parameter_limit, 999)]
    end
  end

  def self.menu_clamp(a, key, v)
    lo, hi = menu_range(a, key)
    v = lo if v < lo
    v = hi if v > hi
    v
  end

  def self.menu_set(a, key, v)
    v = menu_clamp(a, key, v.to_i)
    case key
    when "level"
      a.change_level(v, false) if a.level != v
    when "exp"
      a.change_exp(v, false) if a.exp != v
    when "hp"
      a.hp = v
    when "mp"
      a.mp = v
    when "zp"
      $zp = [] unless $zp.is_a?(Array)
      $zp[a.id] = v
    else
      keep_hp = a.hp
      keep_mp = a.mp
      with_raw { a.send((key + "=").intern, v) }
      a.instance_variable_set(:@hp, [keep_hp, a.maxhp].min) if keep_hp.is_a?(Integer)
      a.instance_variable_set(:@mp, [keep_mp, a.maxmp].min) if keep_mp.is_a?(Integer)
    end
  end

  # 每格畫面套用鎖定值
  def self.apply_locks
    h = menu_lock_data
    return if h == nil or $game_actors == nil
    if h["a"].is_a?(Hash)
      h["a"].each do |aid, t|
        next unless t.is_a?(Hash) and aid.is_a?(Integer)
        a = $game_actors[aid]
        next if a == nil
        for k in MENU_KEYS
          v = t[k]
          next unless v.is_a?(Integer)
          want = menu_clamp(a, k, v)
          menu_set(a, k, want) if menu_get(a, k) != want
        end
      end
    end
    if h["s"].is_a?(Hash) and $cha_skill_level.is_a?(Array)
      h["s"].each do |sid, v|
        next unless sid.is_a?(Integer) and v.is_a?(Integer)
        $cha_skill_level[sid] = v if $cha_skill_level[sid] != v
      end
    end
  rescue StandardError
  end

  class << self
    alias_method :kad_enh_enforce_menu, :enforce unless method_defined?(:kad_enh_enforce_menu) or private_method_defined?(:kad_enh_enforce_menu)
    def enforce
      kad_enh_enforce_menu
      apply_locks if menu_on?
    end
  end
end

class Game_Actor
  [:hp, :mp].each do |k|
    setter = (k.to_s + "=").intern
    old = ("kad_enh_lock_" + k.to_s + "_set").intern
    next unless method_defined?(setter) or method_defined?(old)
    alias_method old, setter unless method_defined?(old) or private_method_defined?(old)
    define_method(setter) do |v|
      l = KAD_ENH.lock_value(@actor_id, k.to_s)
      if l != nil and v.is_a?(Numeric)
        mx = (k == :hp ? maxhp : maxmp)
        v = (mx.is_a?(Integer) and l > mx) ? mx : l
      end
      send(old, v)
    end
  end
end

module KAD_ENH
  # ── 修改選單擴充：共有值、卡片、戰後獎勵倍率、組合技熟練度 ──
  def self.menu_rates
    return nil unless menu_on? and $game_party != nil
    h = $game_party.instance_variable_get(:@kad_rates)
    unless h.is_a?(Hash)
      h = {}
      $game_party.instance_variable_set(:@kad_rates, h)
    end
    h
  rescue StandardError
    nil
  end

  # 戰後獎勵倍率（沒有選單的版本一律 1）
  def self.reward_rate(kind)
    h = menu_rates
    return 1 if h == nil
    v = h[kind]
    (v.is_a?(Integer) and v >= 1) ? v : 1
  rescue StandardError
    1
  end

  # 卡片持有上限（nil＝原版：依卡片等級）
  def self.menu_card_cap
    h = menu_lock_data
    return nil if h == nil
    v = h["cap"]
    (v.is_a?(Integer) and v >= 1 and v <= CARD_MAX) ? v : nil
  rescue StandardError
    nil
  end

  def self.card_ids
    l = []
    return l if $data_items == nil
    for i in 1...$data_items.size
      it = $data_items[i]
      next if it == nil or it.name.to_s == ""
      l.push(i)
    end
    l
  rescue StandardError
    []
  end

  def self.card_count(iid)
    items = ($game_party == nil ? nil : $game_party.instance_variable_get(:@items))
    return 0 unless items.is_a?(Hash) or items.is_a?(Array)
    v = items[iid]
    v.is_a?(Integer) ? v : 0
  rescue StandardError
    0
  end

  def self.set_card_count(iid, n)
    items = ($game_party == nil ? nil : $game_party.instance_variable_get(:@items))
    return unless items.is_a?(Hash) or items.is_a?(Array)
    n = 0 if n < 0
    n = CARD_MAX if n > CARD_MAX
    if n == 0 and items.is_a?(Hash)
      items.delete(iid)
    else
      items[iid] = n
    end
  rescue StandardError
  end

  # 組合技（屬性 33）清單
  def self.combo_ids
    return @combo_ids if @combo_ids != nil and @combo_src.equal?($data_skills)
    l = []
    if $data_skills != nil
      for i in 1...$data_skills.size
        sk = $data_skills[i]
        next if sk == nil or sk.name.to_s == ""
        next unless sk.element_set.is_a?(Array) and sk.element_set.include?(33)
        l.push(i)
      end
    end
    @combo_src = $data_skills
    @combo_ids = l
  rescue StandardError
    []
  end

  def self.apply_locks2
    h = menu_lock_data
    return if h == nil
    if h["v"].is_a?(Hash) and $game_variables != nil
      h["v"].each do |vid, v|
        next unless vid.is_a?(Integer) and v.is_a?(Integer)
        $game_variables[vid] = v if $game_variables[vid] != v
      end
    end
    if h["c"].is_a?(Hash) and $game_party != nil
      h["c"].each do |iid, v|
        next unless iid.is_a?(Integer) and v.is_a?(Integer)
        set_card_count(iid, v) if card_count(iid) != v
      end
    end
  rescue StandardError
  end

  class << self
    alias_method :kad_enh_enforce_menu2, :enforce unless method_defined?(:kad_enh_enforce_menu2)
    def enforce
      kad_enh_enforce_menu2
      apply_locks2 if menu_on?
    end
  end
end

# 戰後獎勵倍率：經驗值／CAP／SP 乘在原版的倍率變數上（戰後處理期間），ZP 乘在 ZP 倍率上
class Scene_Db_Battle
  if (method_defined?(:chk_all_enemy_dead) or private_method_defined?(:chk_all_enemy_dead)) and !(method_defined?(:kad_enh_chk_all_dead_rate) or private_method_defined?(:kad_enh_chk_all_dead_rate))
    alias_method :kad_enh_chk_all_dead_rate, :chk_all_enemy_dead
  end
  if method_defined?(:kad_enh_chk_all_dead_rate) or private_method_defined?(:kad_enh_chk_all_dead_rate)
    def chk_all_enemy_dead(*args)
      keep = [$exp_rate, $cap_rate, $sp_rate]
      begin
        if KAD_ENH.menu_on?
          $exp_rate = (keep[0].is_a?(Integer) ? keep[0] : 1) * KAD_ENH.reward_rate("exp")
          $cap_rate = (keep[1].is_a?(Integer) ? keep[1] : 1) * KAD_ENH.reward_rate("cap")
          $sp_rate  = (keep[2].is_a?(Integer) ? keep[2] : 1) * KAD_ENH.reward_rate("sp")
        end
      rescue StandardError
      end
      begin
        kad_enh_chk_all_dead_rate(*args)
      ensure
        $exp_rate, $cap_rate, $sp_rate = keep
      end
    end
  end
end

module Share
  if (method_defined?(:get_zp_bairitu) or private_method_defined?(:get_zp_bairitu)) and !(method_defined?(:kad_enh_zp_bairitu_rate) or private_method_defined?(:kad_enh_zp_bairitu_rate))
    alias_method :kad_enh_zp_bairitu_rate, :get_zp_bairitu
  end
  if method_defined?(:kad_enh_zp_bairitu_rate) or private_method_defined?(:kad_enh_zp_bairitu_rate)
    def get_zp_bairitu(*args)
      r = kad_enh_zp_bairitu_rate(*args)
      begin
        r = r * KAD_ENH.reward_rate("zp") if r.is_a?(Integer) and KAD_ENH.menu_on?
      rescue StandardError
      end
      r
    end
  end
end

class KadEnhMenu
  ROWS = 15
  SPECIAL = [[:shared, "共有經驗值／CAP"], [:cards, "卡片"], [:rates, "戰後獎勵倍率"], [:combos, "組合技熟練度"]]
  def initialize
    @entries = SPECIAL.map { |k, n| [k, n] }
    for i in 3..32
      next if $data_actors[i] == nil or $data_actors[i].name.to_s == ""
      @entries.push([i, nil])
    end
    @mode = :list
    @ci = 0; @ctop = 0
    @ri = 0; @rtop = 0
    @step = 0   # 第三十四次：增減量預設從 1 開始（原本 100）
    @closed = false
    @page = nil
    @help = Window_Base.new(0, 0, 640, 80)
    @list = Window_Base.new(0, 80, 170, 400)
    @main = Window_Base.new(170, 80, 470, 400)
    for w in [@help, @list, @main]
      w.z = 9000
      w.contents.font.size = 20
    end
    refresh_all
  end

  def closed?
    @closed
  end

  def se(name)
    Audio.se_play("Audio/SE/" + name) if name.is_a?(String)
  rescue StandardError
  end

  def run
    loop do
      Graphics.update
      Input.update
      update
      break if @closed
    end
    dispose
    Graphics.update
    Input.update
  end

  def dispose
    for w in [@help, @list, @main]
      w.dispose if w != nil and !w.disposed?
    end
  end

  def step
    KAD_ENH::MENU_STEPS[@step]
  end

  def entry_key
    @entries[@ci][0]
  end

  def entry_name(e)
    e[0].is_a?(Integer) ? KAD_ENH.menu_name(e[0]) : e[1]
  end

  def actor
    k = entry_key
    k.is_a?(Integer) ? $game_actors[k] : nil
  end

  def move(idx, size, d)
    return 0 if size <= 0
    (idx + d) % size
  end

  def update
    if @mode == :list
      update_list
    else
      update_rows
    end
    for w in [@help, @list, @main]
      w.update
    end
  end

  def update_list
    if Input.repeat?(Input::DOWN) or Input.repeat?(Input::UP)
      @ci = move(@ci, @entries.size, Input.repeat?(Input::DOWN) ? 1 : -1)
      @ctop = @ci if @ci < @ctop
      @ctop = @ci - ROWS + 1 if @ci >= @ctop + ROWS
      se($BGM_CursorMove); refresh_all
    elsif Input.trigger?(Input::C)
      k = entry_key
      @page = (k.is_a?(Integer) ? :stats : k)
      @mode = :rows; @ri = 0; @rtop = 0
      if @page == :rates   # 第三十三次：進入戰後獎勵倍率時增減量從 1 開始，離開時恢復原本增減量
        @kad_step_keep = @step
        @step = 0
      end
      se($BGM_CursorOn); refresh_all
    elsif Input.trigger?(Input::B)
      se($BGM_CursorOn); @closed = true
    end
  end

  # ── 各頁的列定義：{ :label, :get, :set, :lo, :hi, :choices, :locked, :lock, :enter, :note } ──
  def rows
    case @page
    when :stats then stat_rows
    when :skills then skill_rows(skill_list)
    when :combos then skill_rows(KAD_ENH.combo_ids)
    when :shared then shared_rows
    when :cards then card_rows
    when :rates then rate_rows
    else []
    end
  rescue StandardError
    []
  end

  def stat_rows
    a = actor
    return [] if a == nil
    r = []
    KAD_ENH::MENU_STATS.each do |key, label|
      lo, hi = KAD_ENH.menu_range(a, key)
      r.push({:label => label, :lo => lo, :hi => hi,
        :get => lambda { KAD_ENH.menu_get(a, key) },
        :eff => lambda { KAD_ENH.menu_eff(a, key) },
        :set => lambda { |v| set_actor_value(a, key, v) },
        :locked => lambda { KAD_ENH.lock_value(a.id, key) != nil },
        :lock => lambda { toggle_actor_lock(a, key) }})
    end
    r.push({:label => "必殺技熟練度（使用次數）▶", :enter => lambda { @page = :skills; @ri = 0; @rtop = 0 }})
    r
  end

  def skill_list
    a = actor
    return [] if a == nil
    a.skills.map { |s| s.id }.uniq
  rescue StandardError
    []
  end

  def skill_rows(list)
    mx = ($cha_skill_level_max.is_a?(Integer) ? $cha_skill_level_max : 99999)
    all_row = (list.size > 1 ? [skill_all_row(list, mx)] : [])
    all_row + list.map do |sid|
      {:label => KAD_ENH.menu_skill_name(sid), :lo => 0, :hi => mx,
       :get => lambda { ($cha_skill_level.is_a?(Array) and $cha_skill_level[sid].is_a?(Integer)) ? $cha_skill_level[sid] : 0 },
       :set => lambda { |v|
         $cha_skill_level = [] unless $cha_skill_level.is_a?(Array)
         $cha_skill_level[sid] = v
         h = KAD_ENH.menu_lock_data
         h["s"][sid] = v if h != nil and h["s"].is_a?(Hash) and h["s"].has_key?(sid)
       },
       :locked => lambda { KAD_ENH.skill_lock_value(sid) != nil },
       :lock => lambda {
         h = KAD_ENH.menu_lock_data!
         if h["s"].has_key?(sid)
           h["s"].delete(sid)
         else
           h["s"][sid] = ($cha_skill_level.is_a?(Array) and $cha_skill_level[sid].is_a?(Integer)) ? $cha_skill_level[sid] : 0
         end
       }}
    end
  end

  # 「全部」：一次設定或鎖定這一頁全部招式的熟練度（數值以第一招為準顯示）
  def skill_all_row(list, mx)
    {:label => "全部", :lo => 0, :hi => mx,
     :get => lambda { ($cha_skill_level.is_a?(Array) and $cha_skill_level[list[0]].is_a?(Integer)) ? $cha_skill_level[list[0]] : 0 },
     :set => lambda { |v|
       $cha_skill_level = [] unless $cha_skill_level.is_a?(Array)
       h = KAD_ENH.menu_lock_data
       for sid in list
         $cha_skill_level[sid] = v
         h["s"][sid] = v if h != nil and h["s"].is_a?(Hash) and h["s"].has_key?(sid)
       end
     },
     :locked => lambda { h = KAD_ENH.menu_lock_data; h != nil and h["s"].is_a?(Hash) and list.all? { |sid| h["s"].has_key?(sid) } },
     :lock => lambda {
       h = KAD_ENH.menu_lock_data!
       if list.all? { |sid| h["s"].has_key?(sid) }
         list.each { |sid| h["s"].delete(sid) }
       else
         list.each { |sid| h["s"][sid] = ($cha_skill_level.is_a?(Array) and $cha_skill_level[sid].is_a?(Integer)) ? $cha_skill_level[sid] : 0 }
       end
     }}
  end

  def var_lock_hash
    h = KAD_ENH.menu_lock_data!
    h["v"] = {} unless h["v"].is_a?(Hash)
    h["v"]
  end

  def shared_rows
    KAD_ENH::SHARED_VARS.map do |vid, label|
      {:label => label, :lo => 1, :hi => KAD_ENH::SHARED_MAX,
       :get => lambda { v = $game_variables[vid]; v.is_a?(Integer) ? v : 0 },
       :set => lambda { |v|
         $game_variables[vid] = v
         t = var_lock_hash
         t[vid] = v if t.has_key?(vid)
       },
       :locked => lambda { h = KAD_ENH.menu_lock_data; h != nil and h["v"].is_a?(Hash) and h["v"].has_key?(vid) },
       :lock => lambda {
         t = var_lock_hash
         if t.has_key?(vid)
           t.delete(vid)
         else
           v = $game_variables[vid]
           t[vid] = (v.is_a?(Integer) ? v : 0)
         end
       }}
    end
  end

  def card_lock_hash
    h = KAD_ENH.menu_lock_data!
    h["c"] = {} unless h["c"].is_a?(Hash)
    h["c"]
  end

  def card_rows
    ids = KAD_ENH.card_ids
    r = []
    capc = [0] + (1..KAD_ENH::CARD_MAX).to_a
    r.push({:label => "持有上限（0＝原版）", :choices => capc,
      :get => lambda { KAD_ENH.menu_card_cap || 0 },
      :set => lambda { |v|
        h = KAD_ENH.menu_lock_data!
        if v.is_a?(Integer) and v >= 1
          h["cap"] = v
        else
          h.delete("cap")
        end
      }})
    r.push({:label => "全部卡片", :lo => 0, :hi => KAD_ENH::CARD_MAX,
      :get => lambda { ids.empty? ? 0 : KAD_ENH.card_count(ids[0]) },
      :set => lambda { |v|
        t = card_lock_hash
        for i in ids
          KAD_ENH.set_card_count(i, v)
          t[i] = v if t.has_key?(i)
        end
      },
      :locked => lambda { h = KAD_ENH.menu_lock_data; h != nil and h["c"].is_a?(Hash) and !ids.empty? and ids.all? { |i| h["c"].has_key?(i) } },
      :lock => lambda {
        t = card_lock_hash
        if !ids.empty? and ids.all? { |i| t.has_key?(i) }
          ids.each { |i| t.delete(i) }
        else
          ids.each { |i| t[i] = KAD_ENH.card_count(i) }
        end
      }})
    for iid in ids
      r.push(card_row(iid))
    end
    r
  end

  def card_row(iid)
    it = $data_items[iid]
    {:label => it.name.to_s, :lo => 0, :hi => KAD_ENH::CARD_MAX,
     :get => lambda { KAD_ENH.card_count(iid) },
     :set => lambda { |v|
       KAD_ENH.set_card_count(iid, v)
       t = card_lock_hash
       t[iid] = v if t.has_key?(iid)
     },
     :locked => lambda { h = KAD_ENH.menu_lock_data; h != nil and h["c"].is_a?(Hash) and h["c"].has_key?(iid) },
     :lock => lambda {
       t = card_lock_hash
       if t.has_key?(iid)
         t.delete(iid)
       else
         t[iid] = KAD_ENH.card_count(iid)
       end
     }}
  end

  def rate_rows
    KAD_ENH::RATE_KINDS.map do |kind, label|
      # 第三十三次：改為數值增減（A／S 依目前增減量 1、10、100…；最低 1、最高 1000000）
      {:label => label + " 倍率", :lo => 1, :hi => 1000000, :suffix => " 倍",
       :get => lambda { KAD_ENH.reward_rate(kind) },
       :set => lambda { |v| h = KAD_ENH.menu_rates; h[kind] = v if h != nil }}
    end
  end

  def set_actor_value(a, key, nv)
    h = KAD_ENH.menu_lock_data
    t = (h != nil and h["a"].is_a?(Hash)) ? h["a"][a.id] : nil
    t[key] = nv if t.is_a?(Hash) and t.has_key?(key)
    KAD_ENH.menu_set(a, key, nv)
  end

  def toggle_actor_lock(a, key)
    h = KAD_ENH.menu_lock_data!
    t = h["a"][a.id]
    t = h["a"][a.id] = {} unless t.is_a?(Hash)
    if t.has_key?(key)
      t.delete(key)
      h["a"].delete(a.id) if t.empty?
    else
      t[key] = KAD_ENH.menu_get(a, key)
    end
  end

  def back
    if @page == :skills
      @page = :stats; @ri = KAD_ENH::MENU_STATS.size; @rtop = 0
    else
      if @page == :rates and @kad_step_keep != nil
        @step = @kad_step_keep
        @kad_step_keep = nil
      end
      @mode = :list; @page = nil
    end
  end

  # A＝減少、S＝增加（依目前增減量；卡片上限等選項則切換到上一個／下一個選項）
  # ←→ 或 Shift：切換增減量；D：鎖定／解鎖；Enter：進入；Esc：返回
  def update_rows
    list = rows
    vis = ROWS - 1
    if Input.repeat?(Input::DOWN) or Input.repeat?(Input::UP)
      @ri = move(@ri, list.size, Input.repeat?(Input::DOWN) ? 1 : -1)
      @rtop = @ri if @ri < @rtop
      @rtop = @ri - vis + 1 if @ri >= @rtop + vis
      se($BGM_CursorMove); refresh_main
    elsif Input.repeat?(Input::RIGHT) or Input.trigger?(Input::A)
      @step = (@step + 1) % KAD_ENH::MENU_STEPS.size
      se($BGM_CursorMove); refresh_help
    elsif Input.repeat?(Input::LEFT)
      @step = (@step - 1) % KAD_ENH::MENU_STEPS.size
      se($BGM_CursorMove); refresh_help
    elsif Input.trigger?(Input::B)
      se($BGM_CursorOn); back; refresh_all
    elsif list.size > 0
      @ri = list.size - 1 if @ri >= list.size
      row = list[@ri]
      d = 0
      d = -1 if Input.repeat?(Input::X)
      d = 1 if Input.repeat?(Input::Y)
      if d != 0 and row[:get] != nil and row[:set] != nil
        cur = row[:get].call
        if row[:choices] != nil
          ch = row[:choices]
          i = ch.index(cur)
          i = (i == nil ? 0 : i + d)
          i = 0 if i < 0
          i = ch.size - 1 if i >= ch.size
          nv = ch[i]
        else
          nv = cur + d * step
          nv = row[:lo] if nv < row[:lo]
          nv = row[:hi] if nv > row[:hi]
        end
        row[:set].call(nv)
        se($BGM_CursorMove); refresh_main
      elsif Input.trigger?(Input::Z) and row[:lock] != nil
        row[:lock].call
        se($BGM_CursorOn); refresh_main
      elsif Input.trigger?(Input::C) and row[:enter] != nil
        row[:enter].call
        se($BGM_CursorOn); refresh_all
      end
    end
  end

  def refresh_all
    refresh_help
    refresh_list
    refresh_main
  end

  def refresh_help
    c = @help.contents
    c.clear
    if @mode == :list
      c.draw_text(0, 0, 608, 24, "修改選單　↑↓ 選擇　Enter 進入　Esc 關閉")
      c.draw_text(0, 24, 608, 24, "選單開啟時遊戲暫停；鎖定的數值每格畫面自動寫回")
    else
      c.draw_text(0, 0, 608, 24, "↑↓ 選項目　A 減少　S 增加　←→／Shift 切換增減量（目前 " + step.to_s + "）")
      c.draw_text(0, 24, 608, 24, "D 鎖定／解鎖　Enter 進入（▶ 的項目）　Esc 返回")
    end
  end

  def refresh_list
    c = @list.contents
    c.clear
    for r in 0...ROWS
      i = @ctop + r
      break if i >= @entries.size
      e = @entries[i]
      mark = (e[0].is_a?(Integer) and $partyc.is_a?(Array) and $partyc.include?(e[0])) ? "★" : "　"
      mark = "◆" unless e[0].is_a?(Integer)
      c.draw_text(0, r * 24, 138, 24, mark + entry_name(e))
    end
    if @mode == :list
      @list.cursor_rect.set(0, (@ci - @ctop) * 24, 138, 24)
    else
      @list.cursor_rect.empty
    end
    @list.active = (@mode == :list)
  end

  def lock_color
    Color.new(255, 200, 64)
  end

  def page_title
    case @page
    when :stats then entry_name(@entries[@ci]) + "　（原始數值／有效數值）"
    when :skills then entry_name(@entries[@ci]) + "　必殺技熟練度"
    when :combos then "組合技熟練度（使用次數）"
    when :shared then "共有經驗值／CAP"
    when :cards then "卡片持有數量"
    when :rates then "戰後獎勵倍率（每場戰鬥）"
    else entry_name(@entries[@ci])
    end
  end

  def refresh_main
    c = @main.contents
    c.clear
    c.font.color = @main.normal_color
    if @mode == :list
      k = entry_key
      c.draw_text(0, 0, 438, 24, entry_name(@entries[@ci]))
      c.draw_text(0, 24, 438, 24, "按 Enter 進入")
      @main.cursor_rect.empty
      return
    end
    c.draw_text(0, 0, 438, 24, page_title)
    list = rows
    if list.empty?
      c.draw_text(0, 24, 438, 24, "（沒有項目）")
      @main.cursor_rect.empty
      return
    end
    vis = ROWS - 1
    for r in 0...vis
      i = @rtop + r
      break if i >= list.size
      row = list[i]
      y = (r + 1) * 24
      locked = (row[:locked] != nil and row[:locked].call)
      c.font.color = (locked ? lock_color : @main.normal_color)
      if row[:get] == nil
        c.draw_text(0, y, 438, 24, row[:label])
        next
      end
      c.draw_text(0, y, 200, 24, row[:label])
      v = row[:get].call
      txt = (row[:choices] != nil and v == 0 and @page == :cards) ? "原版" : v.to_s + (row[:suffix] || "")
      c.draw_text(200, y, 130, 24, txt, 2)
      if row[:eff] != nil
        e = row[:eff].call
        c.draw_text(334, y, 70, 24, "→" + e.to_s) if e != v
      end
      c.draw_text(404, y, 34, 24, "鎖") if locked
    end
    c.font.color = @main.normal_color
    @ri = list.size - 1 if @ri >= list.size
    @main.cursor_rect.set(0, (@ri - @rtop + 1) * 24, 438, 24)
    @main.active = true
  end
end

class Scene_Map
  if (method_defined?(:update_call_debug) or private_method_defined?(:update_call_debug)) and !(method_defined?(:kad_enh_update_call_debug_menu) or private_method_defined?(:kad_enh_update_call_debug_menu))
    alias_method :kad_enh_update_call_debug_menu, :update_call_debug
  end
  if method_defined?(:kad_enh_update_call_debug_menu) or private_method_defined?(:kad_enh_update_call_debug_menu)
    def update_call_debug(*args)
      r = kad_enh_update_call_debug_menu(*args)
      kad_enh_check_menu_key
      r
    end
  end

  def kad_enh_check_menu_key
    return unless KAD_ENH.menu_on?
    return unless KAD_ENH.menu_key_trigger?
    return if $game_party == nil or $game_actors == nil or $data_actors == nil
    return if $game_temp != nil and $game_temp.next_scene != nil
    return if $game_message != nil and $game_message.visible
    begin
      Audio.se_play("Audio/SE/" + $BGM_CursorOn) if $BGM_CursorOn.is_a?(String)
    rescue StandardError
    end
    m = nil
    begin
      m = KadEnhMenu.new
      m.run
    rescue StandardError => e
      KAD_ENH.log("修改選單錯誤 " + e.class.to_s + ": " + e.message.to_s + " " + e.backtrace[0, 3].inspect) rescue nil
      m.dispose rescue nil
    end
  end
end

#==============================================================================
# ■ 加強版修正（作戰「變身狀態：保持／不保持」對所有可變身角色一致生效）
#   原版的作戰設定以「目前型態的角色編號」存放（例如貝吉塔 12、超貝吉塔 19 各一格），
#   只有在作戰畫面「切換」時才會同步兩種型態；只看一眼、或戰鬥中自動補預設值時，
#   兩種型態的設定可能不同（甚至一邊是空的），戰後就會出現「明明設不保持，卻還是大猿」。
#   修正：
#   1. 補預設值時，若另一種型態已有設定，先沿用另一種型態的設定（兩種型態永遠一致）。
#   2. 戰後解除時，以「目前型態的設定，沒有就用另一型態的設定，再沒有就用原版預設（不保持）」判斷；
#      設為不保持的角色，兩種型態的大猿狀態全部解除（含超賽大猿、超2大猿、托馬一行、悟飯）。
#==============================================================================
module KAD_ENH
  TAC_PAIR = {3 => 14, 14 => 3, 5 => 18, 18 => 5, 12 => 19, 19 => 12, 17 => 20, 20 => 17, 25 => 26, 26 => 25, 16 => 32, 32 => 16}

  def self.tac_keep_value(id)
    t = ($cha_tactics.is_a?(Array) and $cha_tactics[3].is_a?(Array)) ? $cha_tactics[3] : nil
    return 1 if t == nil
    v = t[id]
    v = t[TAC_PAIR[id]] if v == nil and TAC_PAIR[id] != nil
    v == nil ? 1 : v
  rescue StandardError
    1
  end

  # 戰後：設為不保持的角色，清除所有殘留的大猿狀態
  def self.sweep_oozaru_after_battle(ctx)
    return unless $partyc.is_a?(Array) and $oozaru_flag.is_a?(Array)
    done = {}
    for id in $partyc.dup
      next if id == nil or done[id]
      ids = [id]
      ids.push(TAC_PAIR[id]) if TAC_PAIR[id] != nil
      ids.each { |x| done[x] = true }
      next unless tac_keep_value(id) == 1
      for x in ids
        idx = OOZ_ALL[x]
        next if idx == nil or $oozaru_flag[idx] != true
        keep = cur_actor
        self.cur_actor = x
        begin
          ctx.on_off_oozaru(idx, 1)
        ensure
          self.cur_actor = keep
        end
        log("戰後不保持：解除殘留大猿 角色" + x.to_s) rescue nil
      end
      if $cha_bigsize_on.is_a?(Array)
        i = $partyc.index(id)
        $cha_bigsize_on[i] = false if i != nil and !oozaru?(id)
      end
    end
  rescue StandardError
  end
end

module Share
  if (method_defined?(:set_cha_tactics_nil_to_zero) or private_method_defined?(:set_cha_tactics_nil_to_zero)) and !(method_defined?(:kad_enh_tac_nil_pair) or private_method_defined?(:kad_enh_tac_nil_pair))
    alias_method :kad_enh_tac_nil_pair, :set_cha_tactics_nil_to_zero
  end
  def set_cha_tactics_nil_to_zero(cha_no)
    return nil unless respond_to?(:kad_enh_tac_nil_pair, true)
    begin
      pr = KAD_ENH::TAC_PAIR[cha_no]
      if pr != nil and $cha_tactics.is_a?(Array)
        for x in 0...$cha_tactics.size
          next if x == 7 or !$cha_tactics[x].is_a?(Array)
          if $cha_tactics[x][cha_no] == nil and $cha_tactics[x][pr] != nil
            $cha_tactics[x][cha_no] = $cha_tactics[x][pr]
          end
        end
      end
    rescue StandardError
    end
    r = kad_enh_tac_nil_pair(cha_no)
    begin
      pr = KAD_ENH::TAC_PAIR[cha_no]
      if pr != nil and $cha_tactics.is_a?(Array)
        for x in 0...$cha_tactics.size
          next if x == 7 or !$cha_tactics[x].is_a?(Array)
          $cha_tactics[x][pr] = $cha_tactics[x][cha_no] if $cha_tactics[x][pr] == nil
        end
      end
    rescue StandardError
    end
    r
  end

  # 原版戰後解除流程（超賽 → 大猿）前，先把兩種型態的設定對齊
  if (method_defined?(:off_super_saiyazin_all) or private_method_defined?(:off_super_saiyazin_all)) and !(method_defined?(:kad_enh_off_ssj_all_tac) or private_method_defined?(:kad_enh_off_ssj_all_tac))
    alias_method :kad_enh_off_ssj_all_tac, :off_super_saiyazin_all
  end
  def off_super_saiyazin_all
    begin
      if $cha_tactics.is_a?(Array) and $cha_tactics[3].is_a?(Array) and $partyc.is_a?(Array)
        for id in $partyc
          pr = KAD_ENH::TAC_PAIR[id]
          next if pr == nil
          v = KAD_ENH.tac_keep_value(id)
          $cha_tactics[3][id] = v
          $cha_tactics[3][pr] = v
        end
        for id in [27, 28, 29, 30]
          $cha_tactics[3][id] = KAD_ENH.tac_keep_value(id) if $partyc.include?(id)
        end
      end
    rescue StandardError
    end
    kad_enh_off_ssj_all_tac if respond_to?(:kad_enh_off_ssj_all_tac, true)
  end

  if (method_defined?(:off_oozaru_all) or private_method_defined?(:off_oozaru_all)) and !(method_defined?(:kad_enh_off_ooz_all_sweep) or private_method_defined?(:kad_enh_off_ooz_all_sweep))
    alias_method :kad_enh_off_ooz_all_sweep, :off_oozaru_all
  end
  def off_oozaru_all
    kad_enh_off_ooz_all_sweep if respond_to?(:kad_enh_off_ooz_all_sweep, true)
    KAD_ENH.sweep_oozaru_after_battle(self)
  end
end

#==============================================================================
# ■ 加強版修正（強力能量波／大能量波演出：所有角色都有光線起點）
#   原版「強力能量波」演出（2499）只替 16～18 號與托馬一行設定光線起點座標，
#   其他角色使用時座標是空值，演出會出錯而被略過（例如悟空超賽大猿的大能量波）。
#   新大猿（大尺寸）依所用的大猿圖決定口部位置：貝吉塔／特蘭克斯用托馬圖、巴達克用多達布圖、
#   悟空／悟飯系用悟飯大猿圖（口部比托馬圖左 14 點）；一般尺寸（串連組合技等）比照 17、18 號。
#==============================================================================
module KAD_ENH
  RAY2499_SMALL = {21 => [300, 120], 22 => [300, 120], 23 => [324, 120], 27 => [318, 122], 28 => [306, 124], 29 => [324, 110], 30 => [312, 120]}
  RAY2499_BIG = {27 => [316, 98], 28 => [304, 86], 29 => [314, 96], 30 => [310, 86]}
  def self.ray_2499(scene)
    chanum = scene.instance_variable_get(:@chanum).to_i
    id = scene.instance_variable_get(:@btl_ani_cha_chg_no)
    id = $partyc[chanum] unless id.is_a?(Integer) and id != 0
    big = ($cha_bigsize_on.is_a?(Array) and $cha_bigsize_on[chanum] == true)
    if big
      p = RAY2499_BIG[id]
      if p == nil
        if [16, 32, 3, 14, 25, 26, 17, 20].include?(id)
          p = RAY2499_BIG[29]
        elsif APE_FAMILY_A.include?(id)
          p = [302, 98]
        else
          p = RAY2499_BIG[27]
        end
      end
      return [p[0], p[1], false]
    end
    p = RAY2499_SMALL[id] || [300, 120]
    [p[0], p[1], true]
  rescue StandardError
    [300, 120, true]
  end
end

#==============================================================================
# ■ 加強版：我方角色「撒旦」(角色 31，流派「闘」)
#   1. 與其他新增角色相同：常駐候用名單、共用經驗值、作戰「變身狀態：保持／不保持」。
#   2. 招式（技能 285～292，資料以原有同名招式為底，在記憶體中寫入）：
#      衝擊波 KI0/15、能量波 KI1/20、狼牙風風拳 KI2/25、殘像拳 KI3/35、
#      多重能量波 KI5/45、爆發波 KI10/60、大能量波 KI15/120。演出借用其他角色的同名招式。
#   3. 超人變身（技能 293，KI1）：能力 ×3，並獲得「我方角色傷害 200 以上、演出不依賴特定角色圖」的
#      必殺技（同名取傷害高者），KI 消耗為原本的一半（無條件進位）。
#      大超人變身（技能 294，KI2）：只在超人狀態出現；巨大化，能力 ×5。
#      巨大化狀態保留「超人變身」，用來變回超人狀態。
#   4. 狀態存在 $oozaru_flag[20]（0＝一般、1＝超人、2＝巨大化），會隨存檔保存。
#   5. 組合技：見下方「撒旦參與組合技」，以原版組合技表為底，把可替換的成員換成撒旦，新增組合技列。
#==============================================================================
module KAD_ENH
  SATAN      = 31
  SATAN_FLAG = 20
  SATAN_T1   = 293   # 超人變身
  SATAN_T2   = 294   # 大超人變身
  # 技能編號 => [資料來源技能, 名稱, KI, 傷害, 屬性（nil＝沿用來源）]
  SATAN_SKILLS = {
    285 => [1,   "衝擊波",     0, 15,  nil],
    286 => [2,   "能量波",     1, 20,  nil],
    287 => [71,  "狼牙風風拳", 2, 25,  nil],
    289 => [225, "殘像拳",     3, 35,  nil],
    290 => [247, "多重能量波", 5, 45,  nil],
    291 => [149, "爆發波",     10, 60, nil],
    292 => [148, "大能量波",   15, 120, nil],
    293 => [29,  "地．球．超．人，變身！！！",   1, 0,   [10, 26, 28]],
    294 => [29,  "銀～河～超～人，變身～～！！！", 2, 0,   [10, 26, 28]]
  }
  SATAN_BASE = [285, 286, 287, 289, 290, 291, 292]
  # 演出借用（撒旦招式的演出編號 => 同名招式的演出編號）
  SATAN_ANIM = {295 => 11, 296 => 12, 297 => 81, 299 => 235, 300 => 13, 301 => 159, 302 => 158}
  SATAN_TRANS_LABELS = [303, 304]
  SATAN_RATE = [1.0, 3.0, 5.0]
  SATAN_TEC_RATE = [1.0, 3.0, 5.0]   # 必殺技威力倍率（普通／超人／大超人）
  SATAN_BIG_AGI = 1.3                # 大超人速度倍率
  SATAN_DEF_RATE = [1.0, 4.0, 6.0]   # 第三十二次：防禦倍率（普通／地球超人／銀河超人）
  # 獲得招式的排除名單：魔封波（230）演出圖固定畫龜仙人
  SATAN_GAIN_EXCLUDE = []
  SATAN_GAIN_MIN = 200    # 傷害「超過」200
  SATAN_PIC_SMALL = "サタン(超人)"
  SATAN_PIC_BIG   = "サタン(銀河)96×96"   # 第三十二次：銀河超人圖
  SATAN_FACE  = "加強版_顔サタン超人"
  SATAN_CUTIN = "加強版_サタンカットイン"
  SATAN_MAP   = "$加強版_サタン超人"
  SATAN_MAP_BIG = "$加強版_銀河_サタン"
  SATAN_FACE_G  = "加強版_顔サタン銀河"
  SATAN_CUTIN_G = "加強版_サタンカットイン銀河"
  SATAN_PIC_MID = "サタン(銀河)"

  GRANT_SKILLS[SATAN] = SATAN_BASE.dup
  ROSTER_EXTRA.push(SATAN) unless ROSTER_EXTRA.include?(SATAN)
  for sid in SATAN_SKILLS.keys
    LEVEL_IDS.push(sid) unless LEVEL_IDS.include?(sid)
  end
  SATAN_SKILLS.each { |sid, d| MENU_SKILL_TW[sid] = d[1] }
  for lb in SATAN_TRANS_LABELS
    ANIM_LABELS[2][lb] = true
  end
  LEADER_GFX[SATAN] = [['chara3', 7]]
  FLY_GFX[SATAN] = [['chara3', 7]]
  LEADER_FALLBACK[SATAN] = [3]
  FACE_FIX_ROWS["Z2_顔味方"] = (28..28)

  @satan_pic_ok = {}
  def self.satan_pic_ok?(name)
    v = @satan_pic_ok[name]
    return v unless v == nil
    ok = false
    begin
      b = Cache.picture(name)
      ok = (b.is_a?(Bitmap) and !b.disposed? and b.width > 0)
    rescue StandardError
      ok = false
    end
    @satan_pic_ok[name] = ok
    ok
  end

  def self.satan_stage(flags = nil)
    f = (flags.is_a?(Array) and flags.size > 1) ? flags : $oozaru_flag
    return 0 unless f.is_a?(Array)
    v = f[SATAN_FLAG]
    (v == 1 or v == 2) ? v : 0
  rescue StandardError
    0
  end

  # 寫入撒旦的技能資料（每份 $data_skills 只寫一次）
  def self.install_satan_skills
    return if $data_skills == nil
    return if @satan_inst.equal?($data_skills)
    SATAN_SKILLS.each do |sid, d|
      src = $data_skills[d[0]]
      next if src == nil
      sk = Marshal.load(Marshal.dump(src))
      sk.id = sid
      sk.name = d[1]
      sk.description = d[1]
      sk.mp_cost = d[2]
      sk.base_damage = d[3]
      el = (d[4] == nil ? src.element_set.dup : d[4].dup)
      el.delete(20)
      sk.element_set = el
      $data_skills[sid] = sk
    end
    @satan_inst = $data_skills
    @satan_gain = nil
  end

  # 超人狀態獲得的招式：我方各角色（撒旦以外）的必殺技，傷害 > 200、非輔助技（屬性 10）、
  # 非組合技（屬性 33），同名者取傷害高者（相同取先出現者）
  def self.satan_gain_ids
    return @satan_gain if @satan_gain != nil and @satan_gain_src.equal?($data_skills)
    best = {}
    order = []
    GRANT_SKILLS.keys.sort.each do |a|
      next if a == SATAN
      for sid in GRANT_SKILLS[a]
        sk = $data_skills[sid]
        next if sk == nil or SATAN_GAIN_EXCLUDE.include?(sid)
        next unless sk.base_damage.is_a?(Integer) and sk.base_damage > SATAN_GAIN_MIN
        next if sk.element_set.include?(10) or sk.element_set.include?(33)
        nm = sk.name.to_s
        cur = best[nm]
        if cur == nil
          best[nm] = sid
          order.push(nm)
        elsif $data_skills[cur].base_damage < sk.base_damage
          best[nm] = sid
        end
      end
    end
    @satan_gain = (order.map { |nm| best[nm] } + (SAT_LEARN + SAT_EXTRA).select { |sid| $data_skills[sid] != nil }).uniq
    @satan_gain_src = $data_skills
    @satan_gain
  rescue StandardError
    []
  end

  def self.satan_gain?(sid)
    satan_gain_ids.include?(sid)   # 2026/10/21 起：一般狀態也可使用
  rescue StandardError
    false
  end

  # 依目前狀態整理撒旦的招式清單
  def self.satan_sync
    return if $game_actors == nil or $data_skills == nil or $data_actors == nil
    return if $data_actors[SATAN] == nil
    a = $game_actors[SATAN]
    return if a == nil
    st = satan_stage
    for sid in SATAN_BASE
      a.learn_skill(sid) if $data_skills[sid] != nil and !a.skill_learn?($data_skills[sid])
    end
    want1 = (st == 0 or st == 2)   # 一般：超人變身；巨大化：超人變身（變回超人）
    want2 = (st == 1)              # 超人：大超人變身
    [[SATAN_T1, want1], [SATAN_T2, want2]].each do |sid, w|
      next if $data_skills[sid] == nil
      has = a.skill_learn?($data_skills[sid])
      if w and !has
        a.learn_skill(sid)
      elsif !w and has
        a.forget_skill(sid)
      end
    end
    own = SATAN_BASE + [SATAN_T1, SATAN_T2]
    for sid in satan_gain_ids
      next if own.include?(sid) or $data_skills[sid] == nil
      has = a.skill_learn?($data_skills[sid])
      a.learn_skill(sid) unless has
    end
  rescue StandardError
  end

  def self.satan_index
    return nil unless $partyc.is_a?(Array)
    $partyc.index(SATAN)
  end

  def self.satan_set(st)
    st = 0 unless st == 1 or st == 2
    $oozaru_flag = [] unless $oozaru_flag.is_a?(Array)
    $oozaru_flag[SATAN_FLAG] = st
    satan_sync
    begin
      i = satan_index
      $cha_bigsize_on[i] = (st == 2) if i != nil and $cha_bigsize_on.is_a?(Array)
    rescue StandardError
    end
    begin
      a = $game_actors[SATAN]
      a.kad_clamp_hp_mp if a != nil and a.respond_to?(:kad_clamp_hp_mp)
    rescue StandardError
    end
    $game_map.need_refresh = true if $game_map != nil and $game_map.respond_to?(:need_refresh=)
  rescue StandardError
  end

  # 戰鬥演出中、且巨大化旗標開啟時才用大圖
  def self.satan_big?
    return false unless $scene.class.to_s == "Scene_Db_Battle_Anime"
    i = satan_index
    i != nil and $cha_bigsize_on.is_a?(Array) and $cha_bigsize_on[i] == true
  rescue StandardError
    false
  end

  # 隊伍重複角色（取代前面同名的版本，規則是它的超集合）：
  #  同一人（含超賽等不同型態，例如悟空 3／超悟空 14）只保留第一位。
  #  原版劇情刻意讓同一角色重複上場的單挑戰（例如 [4,4,4,4]、[26,26]）、
  #  以及劇情用來「全員回復」的暫時名單，維持原設計，避免改變戰鬥難度造成卡關。
  ORIGINAL_DUP_PARTIES = [[3, 14, 4, 5, 18, 6, 7, 8, 9, 10, 24, 12, 19, 17, 20, 23]]
  def self.dedupe_party
    # 第三十二次：隊伍中混入非角色編號（nil、陣列等，例如暫存隊伍還原錯位）時移除，避免後續 TypeError
    if $partyc.is_a?(Array) and $partyc.any? { |v| !(v.is_a?(Integer) and v > 0) }
      j = 0
      while j < $partyc.size
        v = $partyc[j]
        if v.is_a?(Integer) and v > 0
          j += 1
        else
          log("移除無效隊伍資料 " + v.inspect + " 位置=" + j.to_s) rescue nil
          $partyc.delete_at(j)
          $chadead.delete_at(j) if $chadead.is_a?(Array) and $chadead.size > j
        end
      end
    end
    return unless $partyc.is_a?(Array) and $partyc.size > 1
    return if $partyc.uniq.size <= 1
    return if ORIGINAL_DUP_PARTIES.include?($partyc)
    # 第三十七次：整隊都是同一人（例如賽魯遊戲最後一戰劇情設定的 [18,18]，可能被變身處理成 [5,18]）是劇情刻意安排，不刪
    return if $partyc.map { |c| canon(base_of(c)) }.uniq.size <= 1
    seen = {}
    i = 0
    while i < $partyc.size
      c = $partyc[i]
      k = (c.is_a?(Integer) ? canon(base_of(c)) : c)
      if seen[k]
        log("移除重複角色 " + c.to_s + " 位置=" + i.to_s + " " + where_am_i) rescue nil
        $partyc.delete_at(i)
        $chadead.delete_at(i) if $chadead.is_a?(Array) and $chadead.size > $partyc.size
      else
        seen[k] = true
        i += 1
      end
    end
    if $chadead.is_a?(Array)
      $chadead.pop while $chadead.size > $partyc.size
    end
  rescue StandardError
  end

  class << self
    alias_method :kad_enh_enforce_satan, :enforce unless method_defined?(:kad_enh_enforce_satan)
    def enforce
      kad_enh_enforce_satan
      begin
        install_satan_skills
        sig = [satan_stage, ($game_actors == nil ? 0 : $game_actors.object_id), ($data_skills == nil ? 0 : $data_skills.object_id)]
        @satan_tick = (@satan_tick == nil ? 0 : @satan_tick) + 1
        onmap = ($scene != nil and $scene.class.to_s == "Scene_Map")
        if sig != @satan_sig or (onmap and @satan_tick >= 30)
          @satan_sig = sig
          @satan_tick = 0
          satan_sync if $game_actors != nil
        end
        dedupe_party if onmap
      rescue StandardError
      end
    end

    alias_method :kad_enh_stat_rate_satan, :stat_rate unless method_defined?(:kad_enh_stat_rate_satan)
    def stat_rate(id, kind)
      if id == SATAN and !raw_mode?
        st = satan_stage
        return SATAN_DEF_RATE[st] if st > 0 and kind == :def   # 第三十二次：防禦 地球超人 ×4、銀河超人 ×6
        return (kind == :agi ? SATAN_BIG_AGI : SATAN_RATE[st]) if st > 0   # 超人、大超人速度＝普通狀態 1.3 倍
      end
      kad_enh_stat_rate_satan(id, kind)
    end

    alias_method :kad_enh_form_tec_power_satan, :form_tec_power unless method_defined?(:kad_enh_form_tec_power_satan)
    def form_tec_power(power, id, big_applied = false)
      if id == SATAN and power.is_a?(Numeric)
        # 超人必殺技威力 ×3、大超人 ×5（巨大化時原版已先 ×2，扣掉後再乘）
        st = (raw_mode? ? 0 : satan_stage)
        want = SATAN_TEC_RATE[st] || 1.0
        have = (big_applied ? 2.0 : 1.0)
        return power if want == have
        return (power * want / have).ceil
      end
      kad_enh_form_tec_power_satan(power, id, big_applied)
    end

    alias_method :kad_enh_remap_label_satan, :remap_label unless method_defined?(:kad_enh_remap_label_satan)
    def remap_label(scene, label)
      begin
        if scene.instance_variable_get(:@attackcourse) == 0 and SATAN_ANIM[label] != nil
          return SATAN_ANIM[label]
        end
      rescue StandardError
      end
      kad_enh_remap_label_satan(scene, label)
    end

    alias_method :kad_enh_map_ooz_gfx_satan, :map_ooz_gfx unless method_defined?(:kad_enh_map_ooz_gfx_satan)
    def map_ooz_gfx(lid)
      if lid == SATAN and satan_stage > 0
        return [[(satan_stage == 2 ? SATAN_MAP_BIG : SATAN_MAP), 0]]
      end
      kad_enh_map_ooz_gfx_satan(lid)
    end

    alias_method :kad_enh_pool_ids_satan, :pool_ids unless method_defined?(:kad_enh_pool_ids_satan)
    def pool_ids
      l = kad_enh_pool_ids_satan
      del = ($party_del_list.is_a?(Array) ? $party_del_list : [])
      l = l + [SATAN] if !l.include?(SATAN) and !del.include?(SATAN)
      l
    end

    alias_method :kad_enh_sweep_satan, :sweep_oozaru_after_battle unless method_defined?(:kad_enh_sweep_satan)
    def sweep_oozaru_after_battle(ctx)
      kad_enh_sweep_satan(ctx)
      begin
        if satan_stage > 0 and tac_keep_value(SATAN) == 1
          satan_set(0)
          log("戰後不保持：撒旦變回一般狀態") rescue nil
        end
      rescue StandardError
      end
    end
  end
end

# Z2 臉圖表第 28 列（撒旦）是空白，和 Z1／ZG 一樣改貼 Z3 臉圖表同位置
class << Cache
  alias_method :kad_enh_picture_face_z2, :picture unless method_defined?(:kad_enh_picture_face_z2) or private_method_defined?(:kad_enh_picture_face_z2)
  def picture(filename)
    bmp = kad_enh_picture_face_z2(filename)
    if filename.is_a?(String) and filename == "Z2_顔味方"
      KAD_ENH.fix_face_sheet(filename, bmp)
    end
    bmp
  end
end

module Share_Sub_skill
  alias_method :kad_enh_get_mp_cost_satan, :get_mp_cost unless method_defined?(:kad_enh_get_mp_cost_satan) or private_method_defined?(:kad_enh_get_mp_cost_satan)
  def get_mp_cost(cha_no, tec_no, random_skill_run = 0)
    sk = nil
    keep = nil
    begin
      if cha_no == KAD_ENH::SATAN and tec_no.is_a?(Integer) and KAD_ENH.satan_gain?(tec_no)
        sk = $data_skills[tec_no]
        if sk != nil and sk.mp_cost.is_a?(Integer)
          keep = sk.mp_cost
          sk.mp_cost = (keep + 1) / 2
        end
      end
    rescue StandardError
      sk = nil
    end
    begin
      kad_enh_get_mp_cost_satan(cha_no, tec_no, random_skill_run)
    ensure
      sk.mp_cost = keep if sk != nil and keep != nil
    end
  end
end

module Share
  alias_method :kad_enh_sbcn_satan, :set_battle_character_name unless method_defined?(:kad_enh_sbcn_satan) or private_method_defined?(:kad_enh_sbcn_satan)
  def set_battle_character_name(cha_no, pic_mode = 0)
    r = kad_enh_sbcn_satan(cha_no, pic_mode)
    begin
      sp = KAD_ENH.swap_pic
      cha_no = sp[cha_no] if sp.is_a?(Hash) and sp[cha_no] != nil
      if cha_no == KAD_ENH::SATAN
        st = KAD_ENH.satan_stage
        if st > 0
          # 超人：白黃光環圖；大超人：原圖放大（待機等用 2 倍大圖，出招演出用中尺寸圖）
          if st == 2
            nm = (KAD_ENH.satan_big? ? KAD_ENH::SATAN_PIC_BIG : KAD_ENH::SATAN_PIC_MID)
          else
            nm = KAD_ENH::SATAN_PIC_SMALL
          end
          n = "加強版_" + (pic_mode == 0 ? "戦闘_" : "戦闘_必殺技_") + nm
        else
          # 一般狀態：原圖只有 19 格，用補足 30 格的副本（組合技等演出用到後段影格時不會空白）
          n = "加強版_" + (pic_mode == 0 ? "戦闘_" : "戦闘_必殺技_") + "サタン"
        end
        r = n if KAD_ENH.satan_pic_ok?(n)
      end
    rescue StandardError
    end
    r
  end

  alias_method :kad_enh_face_satan, :set_character_face unless method_defined?(:kad_enh_face_satan) or private_method_defined?(:kad_enh_face_satan)
  def set_character_face(column, row, *args)
    rect, picture = kad_enh_face_satan(column, row, *args)
    begin
      sp = KAD_ENH.swap_pic
      row = sp[row + 3] - 3 if row.is_a?(Integer) and sp.is_a?(Hash) and sp[row + 3] != nil
      fst = (row == KAD_ENH::SATAN - 3 ? KAD_ENH.satan_stage(args[3]) : 0)
      fnm = (fst == 1 ? KAD_ENH::SATAN_FACE : (fst == 2 ? KAD_ENH::SATAN_FACE_G : nil))   # 第三十二次：銀河超人頭像（藍框）
      if fnm != nil and KAD_ENH.satan_pic_ok?(fnm)
        c = (column.is_a?(Integer) and column >= 0 and column <= 2) ? column : 0
        rect = Rect.new(c * 64, 0, 64, 64)
        picture = ((args[0] == nil or args[0] == 0) ? Cache.picture(fnm) : fnm)
      end
    rescue StandardError
    end
    return rect, picture
  end

  alias_method :kad_enh_cutin_satan, :set_battle_cutin_name unless method_defined?(:kad_enh_cutin_satan) or private_method_defined?(:kad_enh_cutin_satan)
  def set_battle_cutin_name(cha_no)
    rect, picture = kad_enh_cutin_satan(cha_no)
    begin
      sp = KAD_ENH.swap_pic
      cha_no = sp[cha_no] if sp.is_a?(Hash) and sp[cha_no] != nil
      if cha_no == KAD_ENH::SATAN
        cst = KAD_ENH.satan_stage
        cnm = (cst == 1 ? KAD_ENH::SATAN_CUTIN : (cst == 2 ? KAD_ENH::SATAN_CUTIN_G : nil))   # 第三十二次：銀河超人切入（藍邊）
        if cnm != nil and KAD_ENH.satan_pic_ok?(cnm)
          rect = Rect.new(0, 0, 640, 64)
          picture = Cache.picture(cnm)
        else
          # Z1／Z2／ZG 的切入圖表沒有撒旦（空白或缺列），一律用 Z3 的切入圖
          rect = Rect.new(0, 64 * 28, 640, 64)
          picture = Cache.picture("Z3_味方カットイン")
        end
      end
    rescue StandardError
    end
    return rect, picture
  end

  # 巨大化旗標：撒旦巨大化時開啟，其他狀態關閉
  alias_method :kad_enh_inparty_satan, :update_inparty_detail_status unless method_defined?(:kad_enh_inparty_satan) or private_method_defined?(:kad_enh_inparty_satan)
  def update_inparty_detail_status(*args)
    r = kad_enh_inparty_satan(*args)
    begin
      i = KAD_ENH.satan_index
      $cha_bigsize_on[i] = (KAD_ENH.satan_stage == 2) if i != nil and $cha_bigsize_on.is_a?(Array)
    rescue StandardError
    end
    r
  end
end

class Scene_Db_Battle_Anime
  # 撒旦巨大化時使用招式：演出期間改用一般尺寸（光環小圖）；
  # 變身招式在演出結束（含快速取消）時一定生效
  alias_method :kad_enh_battle_start_satan, :battle_start unless method_defined?(:kad_enh_battle_start_satan) or private_method_defined?(:kad_enh_battle_start_satan)
  def battle_start(*args)
    shrink = nil
    begin
      if @attackcourse == 0 and KAD_ENH.satan_stage == 2 and $cha_bigsize_on.is_a?(Array)
        i = KAD_ENH.satan_index
        if i != nil and $cha_bigsize_on[i] == true and (@scombo_flag == true or i == @chanum.to_i)
          shrink = i
          $cha_bigsize_on[i] = false
        end
      end
    rescue StandardError
      shrink = nil
    end
    begin
      kad_enh_battle_start_satan(*args)
    ensure
      begin
        $cha_bigsize_on[shrink] = true if shrink != nil and KAD_ENH.satan_stage == 2
      rescue StandardError
      end
      begin
        if @attackcourse == 0 and @scombo_flag != true and $partyc[@chanum.to_i] == KAD_ENH::SATAN
          lb = $cha_set_action[@chanum.to_i]
          st = KAD_ENH.satan_stage
          if lb == 303
            KAD_ENH.satan_set(1)
          elsif lb == 304 and st == 1
            KAD_ENH.satan_set(2)
          end
        end
      rescue StandardError
      end
    end
  end
end

#==============================================================================
# ■ 加強版：撒旦參與組合技
#   以原版組合技表為底，把其中一名成員換成撒旦，新增組合技列（附加在原表最後，不改變原有列的編號）。
#   只換「演出中沒有寫死該角色專屬圖檔」的成員（靜態檢查演出程式中的圖檔名稱，見 SATAN_COMBO_DEP）；
#   演出期間把撒旦暫時當成被替換的成員來決定站位與分支，人物圖改畫撒旦。
#   撒旦使用的招式依被替換成員原本招式的威力對應：15 以下 衝擊波、20 能量波、25 狼牙風風拳、
#   35 殘像拳、45 多重能量波、60 爆發波、其餘 大能量波。熟練度需求 0，卡片星數需求與被替換成員相同。
#==============================================================================
module KAD_ENH
  SATAN_COMBO_DEP = {
    701 => [3], 702 => [], 703 => [], 704 => [], 705 => [], 706 => [3, 12], 707 => [], 708 => [], 709 => [],
    710 => [], 711 => [8], 712 => [8, 9], 713 => [], 714 => [], 715 => [], 716 => [], 717 => [], 718 => [],
    719 => [], 720 => [], 721 => [6], 722 => [], 723 => [23], 724 => [], 725 => [], 726 => [5, 17],
    727 => [4, 5, 25], 728 => [], 729 => [8], 730 => [], 731 => [], 732 => [], 733 => [], 734 => [], 735 => [],
    736 => [], 737 => [], 738 => [3], 739 => [], 740 => [8], 741 => [], 742 => [27, 28, 29, 30], 743 => [],
    744 => [], 745 => [24], 746 => [], 747 => [], 748 => [], 749 => [], 750 => [], 751 => [], 752 => [],
    753 => [], 754 => [], 755 => [], 756 => [], 757 => [], 758 => [7, 15], 759 => [], 760 => [4, 15],
    761 => [], 762 => [], 763 => [], 764 => [3, 5], 765 => [], 766 => [], 767 => [], 768 => [],
    769 => [5, 15, 25], 770 => [], 771 => [5, 17], 772 => [], 773 => [4, 5, 15, 25], 774 => [], 775 => [],
    776 => [], 777 => [], 778 => [], 779 => [], 780 => [], 781 => [], 782 => [], 783 => [], 784 => [],
    785 => [], 786 => [], 787 => [], 788 => [], 789 => [], 790 => [], 791 => [], 792 => [21, 22],
    793 => [8, 21], 794 => [8, 23], 795 => [8, 22], 796 => [9, 21], 797 => [9, 23], 798 => [9, 22], 799 => [8],
    800 => [3, 9, 16], 801 => [], 802 => [], 803 => [], 804 => [], 805 => [], 806 => [3], 807 => [],
    808 => [9, 12], 809 => [], 810 => [7, 15], 811 => [4, 7], 812 => [], 813 => [7, 8], 814 => [6, 7],
    815 => [8], 816 => [], 817 => [], 818 => [], 819 => [], 820 => [], 821 => [4, 5], 822 => [],
    823 => [3, 12], 824 => [], 825 => [6, 9], 826 => [], 827 => [], 828 => [], 829 => [], 830 => [], 831 => [],
    832 => [], 833 => [], 834 => [], 835 => [], 836 => [], 837 => [], 838 => [], 839 => [], 840 => [],
    841 => [23], 842 => [], 843 => [], 844 => [], 845 => [], 846 => [], 847 => [], 848 => [], 849 => [],
    850 => [], 851 => [], 852 => [], 853 => [], 854 => [], 855 => [], 856 => [], 857 => [], 858 => [],
    859 => [], 860 => [5, 25], 861 => [15], 862 => [], 863 => [], 864 => [7, 10], 865 => [], 866 => [],
    867 => [], 868 => [3], 869 => [16], 870 => [16, 24], 871 => [], 872 => [], 873 => [], 874 => [],
    875 => [5], 876 => [3], 877 => [5], 878 => [], 879 => []
  }
  SATAN_TEC_TIER = [[15, 285], [20, 286], [25, 287], [35, 289], [45, 290], [60, 291]]
  class << self
    attr_accessor :satan_combo_rows
  end

  def self.satan_tec_for(tec)
    sk = ($data_skills == nil ? nil : $data_skills[tec.to_i])
    d = (sk == nil ? 20 : sk.base_damage.to_i)
    for lim, sid in SATAN_TEC_TIER
      return sid if d <= lim
    end
    292
  rescue StandardError
    286
  end

  def self.satan_tec_order(tec)
    base = satan_tec_for(tec)
    i = SATAN_BASE.index(base) || 1
    SATAN_BASE.sort_by { |s| [(SATAN_BASE.index(s) - i).abs, SATAN_BASE.index(s)] }
  end

  def self.arr(v)
    v.is_a?(Array) ? v.dup : [v]
  end

  # 原表讀入後附加撒旦列；@satan_combo_rows = { [組合技編號, 成員列] => 被替換的成員 }
  def self.add_satan_combos
    return unless $scombo_no.is_a?(Array) and $scombo_cha.is_a?(Array) and $scombo_count.is_a?(Integer)
    @satan_combo_rows = {}
    n0 = $scombo_count
    seen = {}
    for x in 0..n0
      mem = $scombo_cha[x]
      tec = $scombo_flag_tec[x]
      next if mem == nil or tec == nil
      mem = arr(mem).map { |v| v.to_i }
      tec = arr(tec).map { |v| v.to_i }
      next if mem.include?(SATAN) or mem.size != tec.size
      sig = mem.zip(tec).sort.inspect
      seen[sig] = true
    end
    added = 0
    for x in 0..n0
      no = $scombo_no[x].to_i
      dep = SATAN_COMBO_DEP[no]
      next if dep == nil
      mem = arr($scombo_cha[x]).map { |v| v.to_i }
      tec = arr($scombo_flag_tec[x]).map { |v| v.to_i }
      next if mem.size != tec.size or mem.include?(SATAN) or mem.size < 2
      for p in 0...mem.size
        m = mem[p]
        b = base_of(m)
        next if dep.include?(b) or dep.include?(m)
        nm = mem.dup; nm[p] = SATAN
        next if @satan_combo_rows.has_key?([no, nm])   # 同一組合技的一般／超賽型態列換成撒旦後相同，只加一次
        nt = nil
        sig = nil
        # 同一組隊友＋同一招已被其他組合技用掉時，改用撒旦的下一個相近招式，讓每個組合技都發動得到
        for st in satan_tec_order(tec[p])
          t2 = tec.dup; t2[p] = st
          s2 = nm.zip(t2).sort.inspect
          next if seen[s2]
          nt = t2; sig = s2
          break
        end
        next if nt == nil
        seen[sig] = true
        lv = arr($scombo_skill_level_num[x]).map { |v| v.to_i }; lv[p] = 0 if lv.size > p
        ca = arr($scombo_card_attack_num[x]).map { |v| v.to_i }
        cg = arr($scombo_card_gard_num[x]).map { |v| v.to_i }
        $scombo_count += 1
        i = $scombo_count
        $scombo_no[i] = no
        $scombo_get_flag[i] = $scombo_get_flag[x]
        $scombo_new_flag[i] = $scombo_new_flag[x]
        $scombo_cha_count[i] = $scombo_cha_count[x]
        $scombo_cha[i] = nm
        $scombo_flag_tec[i] = nt
        $scombo_skill_level_num[i] = lv
        $scombo_card_attack_num[i] = ca
        $scombo_card_gard_num[i] = cg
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
        @satan_combo_rows[[no, nm]] = m
        added += 1
      end
    end
    log("撒旦組合技列已加入 " + added.to_s + " 列") rescue nil
  rescue StandardError => e
    log("撒旦組合技列加入失敗 " + e.message.to_s) rescue nil
  end

  # 演出時：本次組合技若是撒旦列，回傳被替換的成員編號
  def self.satan_combo_member(scene)
    return nil unless scene.instance_variable_get(:@scombo_flag) == true
    return nil unless @satan_combo_rows.is_a?(Hash)
    mem = $tmp_btl_ani_scombo_cha
    return nil unless mem.is_a?(Array) and mem.include?(SATAN)
    no = $cha_set_action[scene.instance_variable_get(:@chanum).to_i].to_i - 10
    @satan_combo_rows[[no, mem.map { |v| v.to_i }]]
  rescue StandardError
    nil
  end

  def self.form_ids(b)
    l = [b]
    FORM_BASE.each { |f, bb| l.push(f) if bb == b }
    l
  end
end

module Share
  alias_method :kad_enh_set_scombo_satan, :set_scombo unless method_defined?(:kad_enh_set_scombo_satan) or private_method_defined?(:kad_enh_set_scombo_satan)
  def set_scombo(*args)
    r = kad_enh_set_scombo_satan(*args)
    KAD_ENH.add_satan_combos
    r
  end
end

class Scene_Db_Battle_Anime
  alias_method :kad_enh_anime_pattern_satan, :anime_pattern unless method_defined?(:kad_enh_anime_pattern_satan) or private_method_defined?(:kad_enh_anime_pattern_satan)
  def anime_pattern(n)
    m = KAD_ENH.satan_combo_member(self)
    return kad_enh_anime_pattern_satan(n) if m == nil
    si = $partyc.index(KAD_ENH::SATAN)
    return kad_enh_anime_pattern_satan(n) if si == nil
    keep = $partyc.dup
    keep_sp = KAD_ENH.swap_pic
    begin
      # 被替換的成員若也在隊伍中，兩人位置暫時互換，讓演出找到的「該成員」就是撒旦的位置
      j = $partyc.index(m)
      $partyc[j] = KAD_ENH::SATAN if j != nil
      $partyc[si] = m
      sp = {}
      KAD_ENH.form_ids(KAD_ENH.base_of(m)).each { |f| sp[f] = KAD_ENH::SATAN }
      KAD_ENH.swap_pic = sp
      return kad_enh_anime_pattern_satan(n)
    ensure
      for i in 0...keep.size
        $partyc[i] = keep[i] if $partyc[i] != keep[i]
      end
      KAD_ENH.swap_pic = keep_sp
    end
  end
end

#==============================================================================
# ■ 加強版：比克、青年「巨大化」
#   巨大化（技能 295 比克／296 青年，KI1）：能力 比克 ×2.4、青年 ×1.8；必殺技威力 比克 ×2.85、青年 ×2.25；保留全部必殺技與組合技。
#   解除巨大化（技能 297，KI1）：巨大化時才出現，變回一般型態；戰後依作戰「變身狀態：保持／不保持」。
#   圖：待機、受傷等畫面用放大兩倍的巨大圖；使用招式、組合技的演出期間改用中尺寸圖
#   （原圖在 96×96 格內放大到最多 1.25 倍、不超出格子），避免演出錯位或被裁切。比克為橘色，青年維持原色。
#   狀態存在 $oozaru_flag[21]（比克）、[22]（青年），會隨存檔保存。
#==============================================================================
module KAD_ENH
  GIANT_AGI_RATE = 1.3   # 巨大化（比克／青年）速度＝普通狀態 1.3 倍
  GIANT = {
    4  => {:flag => 21, :rate => 2.4, :tec => 2.85, :skill => 295, :label => 305, :pic => "ピッコロ", :series => ["Z1", "Z2", "Z3"]},
    15 => {:flag => 22, :rate => 1.8, :tec => 2.25, :skill => 296, :label => 306, :pic => "わかもの", :series => ["Z2", "Z2", "Z3"]}
  }
  GIANT_OFF = 297
  GIANT_OFF_LABEL = 307
  GIANT_SKILLS = {295 => "巨大化", 296 => "巨大化", 297 => "解除巨大化"}
  for sid in GIANT_SKILLS.keys
    LEVEL_IDS.push(sid) unless LEVEL_IDS.include?(sid)
    MENU_SKILL_TW[sid] = GIANT_SKILLS[sid]
  end
  for lb in [305, 306, 307]
    ANIM_LABELS[2][lb] = true
  end

  def self.giant?(id, flags = nil)
    g = GIANT[id]
    return false if g == nil
    f = (flags.is_a?(Array) and flags.size > 1) ? flags : $oozaru_flag
    f.is_a?(Array) and f[g[:flag]] == true
  rescue StandardError
    false
  end

  def self.install_giant_skills
    return if $data_skills == nil
    return if @giant_inst.equal?($data_skills)
    src = $data_skills[29]
    return if src == nil
    GIANT_SKILLS.each do |sid, nm|
      sk = Marshal.load(Marshal.dump(src))
      sk.id = sid
      sk.name = nm
      sk.description = nm
      sk.mp_cost = 1
      sk.base_damage = 0
      sk.element_set = [10, 26, 28]
      $data_skills[sid] = sk
    end
    @giant_inst = $data_skills
  end

  # 巨大化前：會「巨大化」；巨大化中：會「解除巨大化」
  def self.giant_sync
    return if $game_actors == nil or $data_skills == nil or $data_actors == nil
    GIANT.each do |id, g|
      next if $data_actors[id] == nil
      a = $game_actors[id]
      next if a == nil
      on = giant?(id)
      [[g[:skill], !on], [GIANT_OFF, on]].each do |sid, want|
        next if $data_skills[sid] == nil
        has = a.skill_learn?($data_skills[sid])
        if want and !has
          a.learn_skill(sid)
        elsif !want and has
          a.forget_skill(sid)
        end
      end
    end
  rescue StandardError
  end

  def self.giant_set(id, on)
    g = GIANT[id]
    return if g == nil
    $oozaru_flag = [] unless $oozaru_flag.is_a?(Array)
    $oozaru_flag[g[:flag]] = (on ? true : false)
    giant_sync
    begin
      i = ($partyc.is_a?(Array) ? $partyc.index(id) : nil)
      $cha_bigsize_on[i] = (on ? true : false) if i != nil and $cha_bigsize_on.is_a?(Array)
    rescue StandardError
    end
    begin
      a = $game_actors[id]
      a.kad_clamp_hp_mp if a != nil and a.respond_to?(:kad_clamp_hp_mp)
    rescue StandardError
    end
    $game_map.need_refresh = true if $game_map != nil and $game_map.respond_to?(:need_refresh=)
  rescue StandardError
  end

  def self.giant_big?(id)
    return false unless $scene.class.to_s == "Scene_Db_Battle_Anime"
    i = ($partyc.is_a?(Array) ? $partyc.index(id) : nil)
    i != nil and $cha_bigsize_on.is_a?(Array) and $cha_bigsize_on[i] == true
  rescue StandardError
    false
  end

  # 系列：演出借用其他系列時跟著該系列，否則用目前進度（ZG 以後用 Z3）
  def self.giant_series(id)
    g = GIANT[id]
    s = anim_series
    s = ($game_variables == nil ? 2 : $game_variables[40].to_i) unless s.is_a?(Integer)
    s = 2 if s > 2 or s < 0
    g[:series][s]
  rescue StandardError
    "Z3"
  end

  class << self
    alias_method :kad_enh_enforce_giant, :enforce unless method_defined?(:kad_enh_enforce_giant)
    def enforce
      kad_enh_enforce_giant
      begin
        install_giant_skills
        sig = [giant?(4), giant?(15), ($game_actors == nil ? 0 : $game_actors.object_id), ($data_skills == nil ? 0 : $data_skills.object_id)]
        @giant_tick = (@giant_tick == nil ? 0 : @giant_tick) + 1
        onmap = ($scene != nil and $scene.class.to_s == "Scene_Map")
        if sig != @giant_sig or (onmap and @giant_tick >= 30)
          @giant_sig = sig
          @giant_tick = 0
          giant_sync if $game_actors != nil
        end
      rescue StandardError
      end
    end

    alias_method :kad_enh_stat_rate_giant, :stat_rate unless method_defined?(:kad_enh_stat_rate_giant)
    def stat_rate(id, kind)
      if GIANT[id] != nil and !raw_mode? and giant?(id)
        return (kind == :agi ? GIANT_AGI_RATE : GIANT[id][:rate])   # 速度固定為普通狀態的 1.3 倍
      end
      kad_enh_stat_rate_giant(id, kind)
    end

    alias_method :kad_enh_form_tec_power_giant, :form_tec_power unless method_defined?(:kad_enh_form_tec_power_giant)
    def form_tec_power(power, id, big_applied = false)
      if GIANT[id] != nil and power.is_a?(Numeric) and giant?(id)
        have = (big_applied ? 2.0 : 1.0)
        return (power * GIANT[id][:tec] / have).ceil
      end
      kad_enh_form_tec_power_giant(power, id, big_applied)
    end

    alias_method :kad_enh_map_ooz_gfx_giant, :map_ooz_gfx unless method_defined?(:kad_enh_map_ooz_gfx_giant)
    def map_ooz_gfx(lid)
      if GIANT[lid] != nil and giant?(lid)
        return [['$加強版_巨大_' + GIANT[lid][:pic], 0]]
      end
      kad_enh_map_ooz_gfx_giant(lid)
    end

    alias_method :kad_enh_sweep_giant, :sweep_oozaru_after_battle unless method_defined?(:kad_enh_sweep_giant)
    def sweep_oozaru_after_battle(ctx)
      kad_enh_sweep_giant(ctx)
      begin
        GIANT.each_key do |id|
          if giant?(id) and tac_keep_value(id) == 1
            giant_set(id, false)
            log("戰後不保持：解除巨大化 角色" + id.to_s) rescue nil
          end
        end
      rescue StandardError
      end
    end
  end
end

module Share
  alias_method :kad_enh_sbcn_giant, :set_battle_character_name unless method_defined?(:kad_enh_sbcn_giant) or private_method_defined?(:kad_enh_sbcn_giant)
  def set_battle_character_name(cha_no, pic_mode = 0)
    r = kad_enh_sbcn_giant(cha_no, pic_mode)
    begin
      c = cha_no
      sp = KAD_ENH.swap_pic
      c = sp[c] if sp.is_a?(Hash) and sp[c] != nil
      g = KAD_ENH::GIANT[c]
      if g != nil and KAD_ENH.giant?(c)
        n = "加強版_" + KAD_ENH.giant_series(c) + "_" + (pic_mode == 0 ? "戦闘_" : "戦闘_必殺技_") + g[:pic] + "(巨大)" +
            (KAD_ENH.giant_big?(c) ? "96×96" : "")
        r = n if KAD_ENH.satan_pic_ok?(n)
      end
    rescue StandardError
    end
    r
  end

  alias_method :kad_enh_face_giant, :set_character_face unless method_defined?(:kad_enh_face_giant) or private_method_defined?(:kad_enh_face_giant)
  def set_character_face(column, row, *args)
    rect, picture = kad_enh_face_giant(column, row, *args)
    begin
      r = row
      sp = KAD_ENH.swap_pic
      r = sp[r + 3] - 3 if r.is_a?(Integer) and sp.is_a?(Hash) and sp[r + 3] != nil
      if r == 1 and KAD_ENH.giant?(4, args[3]) and KAD_ENH.satan_pic_ok?("加強版_顔ピッコロ巨大")
        s = ($game_variables == nil ? 2 : $game_variables[40].to_i)
        s = 2 if s > 3 or s < 0
        c = (column.is_a?(Integer) and column >= 0 and column <= 2) ? column : 0
        rect = Rect.new(c * 64, 64 * s, 64, 64)
        picture = ((args[0] == nil or args[0] == 0) ? Cache.picture("加強版_顔ピッコロ巨大") : "加強版_顔ピッコロ巨大")
      end
    rescue StandardError
    end
    return rect, picture
  end

  alias_method :kad_enh_cutin_giant, :set_battle_cutin_name unless method_defined?(:kad_enh_cutin_giant) or private_method_defined?(:kad_enh_cutin_giant)
  def set_battle_cutin_name(cha_no)
    rect, picture = kad_enh_cutin_giant(cha_no)
    begin
      c = cha_no
      sp = KAD_ENH.swap_pic
      c = sp[c] if sp.is_a?(Hash) and sp[c] != nil
      if c == 4 and KAD_ENH.giant?(4) and KAD_ENH.satan_pic_ok?("加強版_ピッコロ巨大カットイン")
        rect = Rect.new(0, 0, 640, 64)
        picture = Cache.picture("加強版_ピッコロ巨大カットイン")
      end
    rescue StandardError
    end
    return rect, picture
  end

  alias_method :kad_enh_inparty_giant, :update_inparty_detail_status unless method_defined?(:kad_enh_inparty_giant) or private_method_defined?(:kad_enh_inparty_giant)
  def update_inparty_detail_status(*args)
    r = kad_enh_inparty_giant(*args)
    begin
      if $partyc.is_a?(Array) and $cha_bigsize_on.is_a?(Array)
        KAD_ENH::GIANT.each_key do |id|
          i = $partyc.index(id)
          $cha_bigsize_on[i] = KAD_ENH.giant?(id) if i != nil
        end
      end
    rescue StandardError
    end
    r
  end
end

class Scene_Db_Battle_Anime
  # 巨大化中使用招式／組合技：演出期間改用中尺寸圖；巨大化／解除招式在演出結束（含快速取消）時一定生效
  alias_method :kad_enh_battle_start_giant, :battle_start unless method_defined?(:kad_enh_battle_start_giant) or private_method_defined?(:kad_enh_battle_start_giant)
  def battle_start(*args)
    shrink = []
    begin
      if @attackcourse == 0 and $cha_bigsize_on.is_a?(Array) and $partyc.is_a?(Array)
        KAD_ENH::GIANT.each_key do |id|
          i = $partyc.index(id)
          next if i == nil or !KAD_ENH.giant?(id) or $cha_bigsize_on[i] != true
          next unless @scombo_flag == true or i == @chanum.to_i
          shrink.push(i)
          $cha_bigsize_on[i] = false
        end
      end
    rescue StandardError
      shrink = []
    end
    begin
      kad_enh_battle_start_giant(*args)
    ensure
      begin
        for i in shrink
          $cha_bigsize_on[i] = true if KAD_ENH.giant?($partyc[i])
        end
      rescue StandardError
      end
      begin
        if @attackcourse == 0 and @scombo_flag != true
          id = $partyc[@chanum.to_i]
          g = KAD_ENH::GIANT[id]
          if g != nil
            lb = $cha_set_action[@chanum.to_i]
            if lb == g[:label]
              KAD_ENH.giant_set(id, true)
            elsif lb == KAD_ENH::GIANT_OFF_LABEL
              KAD_ENH.giant_set(id, false)
            end
          end
        end
      rescue StandardError
      end
    end
  end
end

#==============================================================================
# ■ 加強版：巨大角色出招時縮小敵人、撒旦固有技能、組合技正體中文名稱
#   1. 戰鬥演出畫面上有我方大猿（含超賽、超2大猿）、巨大化（比克、青年）、大超人撒旦時
#      （普通攻擊、被敵人攻擊、出招、組合技），敵人的戰鬥圖在原格子內縮成 25%（以格子中心為準，位置不變）。
#      本身就是巨大的敵人（192 格）不縮。只需要大猿狀態才能發動的組合技（強襲賽亞人）維持大圖。
#   2. 撒旦的固有技能初始為「絶望への反抗9」「ムダのない動き9」「自由」，追加技能三格全開；
#      每個存檔只設定一次（新遊戲或第一次讀到這版），之後可在技能畫面自由更換。
#   3. 仍是日文的組合技改為正體中文名稱。
#==============================================================================
module KAD_ENH
  ENEMY_SMALL_RATE = 0.25
  APE_ONLY_COMBOS = [742]
  SATAN_TYP_INIT = [362, 112, 34]   # 絶望への反抗9、ムダのない動き9、自由
  COMBO_TW = {716 => "無間連環擊", 727 => "雙重魔貫光殺砲(比克＆悟飯)", 771 => "雙重魔閃光(悟飯＆特蘭克斯)",
              818 => "雙人戳戳樂", 836 => "皇家護衛隊(貝吉塔)", 837 => "皇家護衛隊(特蘭克斯)"}
  COMBO_TW.each { |k, v| MENU_SKILL_TW[k] = v }

  def self.ape_only_combo?(sc)
    no = sc.instance_variable_get(:@btl_ani_scombo_no)
    return true if no.is_a?(Integer) and APE_ONLY_COMBOS.include?(no)
    sc.instance_variable_get(:@btl_ani_scombo_chk_flag_oozaru_put) == 1
  rescue StandardError
    false
  end

  # 大猿、巨大化、大超人撒旦
  def self.big_form?(id)
    return false unless id.is_a?(Integer)
    return true if id == SATAN and satan_stage == 2
    return true if GIANT[id] != nil and giant?(id)
    oozaru?(id) ? true : false
  rescue StandardError
    false
  end

  # 目前演出畫面上是否有我方巨大角色（我方攻擊、被攻擊都算）
  def self.enemy_small?
    sc = $scene
    return false unless sc != nil and sc.class.to_s == "Scene_Db_Battle_Anime"
    return false unless $partyc.is_a?(Array)
    if sc.instance_variable_get(:@attackcourse) == 0 and sc.instance_variable_get(:@scombo_flag) == true
      mem = sc.instance_variable_get(:@btl_ani_scombo_cha)
      idx = []
      if mem.is_a?(Array)
        mem.each { |c| i = $partyc.index(c); idx.push(i) if i != nil }
      end
    else
      idx = [sc.instance_variable_get(:@chanum).to_i]
    end
    idx.any? { |i| big_form?($partyc[i]) }
  rescue StandardError
    false
  end

  def self.small_enemy_bitmap(name, bmp)
    return bmp if bmp == nil or bmp.disposed?
    fs = bmp.width
    return bmp unless fs == 96 and bmp.height >= 96 and bmp.height % 96 == 0
    @small_cache = {} if @small_cache == nil
    c = @small_cache[name]
    return c[1] if c != nil and c[0] == bmp.object_id and !c[1].disposed?
    n = bmp.height / fs
    out = Bitmap.new(fs, bmp.height)
    d = (fs * ENEMY_SMALL_RATE).round
    off = (fs - d) / 2
    for k in 0...n
      out.stretch_blt(Rect.new(off, fs * k + off, d, d), bmp, Rect.new(0, fs * k, fs, fs))
    end
    @small_cache[name] = [bmp.object_id, out]
    out
  rescue StandardError
    bmp
  end

  def self.install_combo_tw
    return if $data_skills == nil or @combo_tw_inst.equal?($data_skills)
    COMBO_TW.each do |sid, nm|
      sk = $data_skills[sid]
      next if sk == nil
      sk.name = nm
      sk.description = nm
    end
    @combo_tw_inst = $data_skills
  rescue StandardError
  end

  def self.flag_set(a, cha, sid, val, n)
    return unless a.is_a?(Array)
    row = a[cha]
    row = Array.new([n, sid + 1].max, 0) unless row.is_a?(Array)
    row.push(0) while row.size <= sid
    row[sid] = val if row[sid] == nil or row[sid] < val
    a[cha] = row
  end

  # 需要初始設定：這個存檔還沒設定過，或固有技能被重設成空的（例如新遊戲不繼承技能）
  def self.satan_typical_need?
    t = ($cha_typical_skill.is_a?(Array) ? $cha_typical_skill[SATAN] : nil)
    empty = (!t.is_a?(Array) or t.all? { |x| x == nil or x == 0 })
    $game_party.instance_variable_get(:@kad_satan_typ_init) != true or empty
  rescue StandardError
    false
  end

  # 撒旦固有技能、追加技能初始設定（每個存檔一次）
  def self.satan_typical_init
    return false if $data_actors == nil or $data_actors[SATAN] == nil or $game_party == nil
    return false unless $cha_typical_skill.is_a?(Array) and $cha_typical_skill[3].is_a?(Array)
    return true unless satan_typical_need?
    return false unless $cha_skill_set_flag.is_a?(Array)
    return false unless $cha_skill_get_flag.is_a?(Array) and $cha_skill_spval.is_a?(Array)
    return false unless $cha_add_skill.is_a?(Array) and $cha_add_skill_set_num.is_a?(Array)
    n = ($cha_upgrade_skill_no.is_a?(Array) and $cha_upgrade_skill_no.size > 0) ? $cha_upgrade_skill_no.size : 0
    for x in SATAN_TYP_INIT
      flag_set($cha_skill_set_flag, SATAN, x, 1, n)
      flag_set($cha_skill_get_flag, SATAN, x, 1, n)
      gv = ($cha_skill_get_val.is_a?(Array) and $cha_skill_get_val[x].is_a?(Integer)) ? $cha_skill_get_val[x] : 0
      flag_set($cha_skill_spval, SATAN, x, gv, n)
    end
    $cha_typical_skill[SATAN] = SATAN_TYP_INIT.dup
    add = $cha_add_skill[SATAN]
    add = [0] unless add.is_a?(Array)
    add.push(0) while add.size < 3
    $cha_add_skill[SATAN] = add
    $cha_add_skill_set_num[SATAN] = 3
    $game_party.instance_variable_set(:@kad_satan_typ_init, true)
    log("撒旦固有技能初始設定完成") rescue nil
    true
  rescue StandardError
    false
  end

  class << self
    alias_method :kad_enh_enforce_misc2, :enforce unless method_defined?(:kad_enh_enforce_misc2)
    def enforce
      kad_enh_enforce_misc2
      begin
        install_combo_tw
        # 撒旦的固有技能改由「固有／追加技能預設」統一設定
      rescue StandardError
      end
    end
  end
end

class << Cache
  alias_method :kad_enh_picture_small, :picture unless method_defined?(:kad_enh_picture_small) or private_method_defined?(:kad_enh_picture_small)
  def picture(filename)
    bmp = kad_enh_picture_small(filename)
    begin
      if filename.is_a?(String) and filename.include?("_敵_") and !filename.include?("背景") and KAD_ENH.enemy_small?
        return KAD_ENH.small_enemy_bitmap(filename, bmp)
      end
    rescue StandardError
    end
    bmp
  end
end

#==============================================================================
# ■ 加強版：撒旦（大超人）、比克、青年巨大化的戰鬥圖，在貼到戰鬥畫面時再放大 50%
#   圖檔不變；只在戰鬥演出畫面、貼這些巨大化圖的整格（96×96 或 192×192）時，以該格中心為準放大貼上。
#   整張圖都會畫出（不會被格子切掉）；出招點、打擊點會與手的位置差約 24～48 點。大猿不套用。
#==============================================================================
module KAD_ENH
  GIANT_ZOOM = 1.5
  GIANT_ZOOM_RE = /^加強版_(Z[123]_)?戦闘_(必殺技_)?((ピッコロ|わかもの|サタン)\(巨大\)|サタン\(銀河\))/
  @zoom_bmp = {}
  class << self
    attr_reader :zoom_bmp
  end

  def self.zoom_register(name, bmp)
    return if bmp == nil or !name.is_a?(String)
    @zoom_bmp[bmp.object_id] = bmp if name =~ GIANT_ZOOM_RE
  rescue StandardError
  end

  def self.zoom_for(src, rect)
    return nil if src.nil? or rect.nil?   # 第四十一次：Rect 不可與 nil 用 == 比較（RGSS2 會丟 TypeError）
    b = @zoom_bmp[src.object_id]
    return nil unless b != nil and b.equal?(src)
    w = rect.width
    return nil unless w == rect.height and (w == 96 or w == 192)
    return nil unless $scene != nil and $scene.class.to_s == "Scene_Db_Battle_Anime"
    GIANT_ZOOM
  rescue StandardError
    nil
  end
end

class << Cache
  alias_method :kad_enh_picture_zoom, :picture unless method_defined?(:kad_enh_picture_zoom) or private_method_defined?(:kad_enh_picture_zoom)
  def picture(filename)
    bmp = kad_enh_picture_zoom(filename)
    KAD_ENH.zoom_register(filename, bmp)
    bmp
  end
end

class Bitmap
  alias_method :kad_enh_blt_zoom, :blt unless method_defined?(:kad_enh_blt_zoom) or private_method_defined?(:kad_enh_blt_zoom)
  def blt(x, y, src_bitmap, src_rect, opacity = 255)
    s = KAD_ENH.zoom_for(src_bitmap, src_rect)
    # 第三十八次：原本整格都在畫面外（演出中刻意把角色移到畫面外藏起來）時不放大，避免放大後露出一角
    begin
      s = nil if s != nil and (x + src_rect.width <= 0 or y + src_rect.height <= 0 or x >= self.width or y >= self.height)
    rescue StandardError
    end
    if s != nil
      begin
        w = (src_rect.width * s).round
        h = (src_rect.height * s).round
        dx = x - (w - src_rect.width) / 2
        dy = y - (h - src_rect.height) / 2
        return stretch_blt(Rect.new(dx, dy, w, h), src_bitmap, src_rect, opacity)
      rescue StandardError
      end
    end
    kad_enh_blt_zoom(x, y, src_bitmap, src_rect, opacity)
  end
end

#==============================================================================
# ■ 加強版：我方固有／追加技能預設（每個存檔每名角色只套用一次，之後可自由更換）
#   新遊戲、或第一次用這一版讀舊存檔時套用；超賽型態用同一組（原版變身時也會複製一般型態的固有技能）。
#   追加技能三格：攻擊 Lv4、光之旅 Lv5、輕視 Lv9。
#   之後的劇情事件（例如比克與內爾同化）照原版改動固有技能。
#==============================================================================
module KAD_ENH
  SKILL_DEFAULTS = {
    3  => [94, 154, 106],   # 悟空：賽亞人之血9、鋼鐵之拳9、Z戰士的羈絆9
    4  => [35, 106, 362],   # 比克：魔族之力、Z戰士的羈絆9、面向絕望的反抗9
    5  => [172, 94, 106],   # 悟飯：M力量全開9、賽亞人之血9、Z戰士的羈絆9
    6  => [106, 124, 362],  # 克林：Z戰士的羈絆9、氣的控制9、面向絕望的反抗9
    7  => [106, 112, 362],  # 飲茶：Z戰士的羈絆9、不要多餘的動作9、面向絕望的反抗9
    8  => [106, 166, 362],  # 天津飯：Z戰士的羈絆9、湧出之力9、面向絕望的反抗9
    9  => [106, 136, 362],  # 餃子：Z戰士的羈絆9、束縛9、面向絕望的反抗9
    10 => [202, 190, 362],  # 琪琪：應援9、不服輸9、面向絕望的反抗9
    12 => [429, 94, 130],   # 貝吉塔：王子的驕傲3、賽亞人之血9、挑釁9
    15 => [12, 124, 362],   # 青年：自我再生HP・KI、氣的控制9、面向絕望的反抗9
    16 => [8, 100, 154],    # 巴達克：最終決戰、賽亞人之魂9、鋼鐵之拳9
    17 => [344, 94, 106],   # 特蘭克斯：向著未來的希望9、賽亞人之血9、Z戰士的羈絆9
    21 => [425, 130, 362],  # 18號：P能量爐3、挑釁9、面向絕望的反抗9
    22 => [425, 130, 362],  # 17號：P能量爐3、挑釁9、面向絕望的反抗9
    23 => [427, 425, 154],  # 16號：慈愛之心3、P能量爐3、鋼鐵之拳9
    24 => [695, 106, 136],  # 龜仙人：武泰斗的教誨9、Z戰士的羈絆9、束縛9
    25 => [362, 94, 106],   # 未來悟飯：面向絕望的反抗9、賽亞人之血9、Z戰士的羈絆9
    27 => [100, 88, 154],   # 多瑪：賽亞人之魂9、賽亞人的團結9、鋼鐵之拳9
    28 => [100, 88, 130],   # 莎莉巴：賽亞人之魂9、賽亞人的團結9、挑釁9
    29 => [100, 88, 154],   # 多達布：賽亞人之魂9、賽亞人的團結9、鋼鐵之拳9
    30 => [100, 88, 154],   # 普普堅：賽亞人之魂9、賽亞人的團結9、鋼鐵之拳9
    31 => [362, 112, 202]   # 撒旦：面向絕望的反抗9、不要多餘的動作9、應援9
  }
  SKILL_DEFAULT_FORMS = {14 => 3, 18 => 5, 19 => 12, 20 => 17, 26 => 25, 32 => 16}
  ADD_DEFAULT = [506, 624, 401]   # 攻擊4、光之旅5、輕視9

  def self.skill_defaults_ready?
    return false if $game_party == nil or $data_actors == nil
    return false unless $cha_typical_skill.is_a?(Array) and $cha_typical_skill[3].is_a?(Array)
    return false unless $cha_add_skill.is_a?(Array) and $cha_add_skill_set_num.is_a?(Array)
    return false unless $cha_skill_set_flag.is_a?(Array) and $cha_skill_get_flag.is_a?(Array) and $cha_skill_spval.is_a?(Array)
    true
  end

  def self.skill_mark(a, ids, n)
    for x in ids
      next unless x.is_a?(Integer) and x > 0
      flag_set($cha_skill_set_flag, a, x, 1, n)
      flag_set($cha_skill_get_flag, a, x, 1, n)
      gv = ($cha_skill_get_val.is_a?(Array) and $cha_skill_get_val[x].is_a?(Integer)) ? $cha_skill_get_val[x] : 0
      flag_set($cha_skill_spval, a, x, gv, n)
    end
  end

  def self.apply_skill_defaults
    return unless skill_defaults_ready?
    done = $game_party.instance_variable_get(:@kad_skill_def)
    done = {} unless done.is_a?(Hash)
    n = ($cha_upgrade_skill_no.is_a?(Array) and $cha_upgrade_skill_no.size > 0) ? $cha_upgrade_skill_no.size : 0
    targets = SKILL_DEFAULTS.keys + SKILL_DEFAULT_FORMS.keys
    changed = false
    for a in targets
      next if done[a] == true or $data_actors[a] == nil
      typ = SKILL_DEFAULTS[a] || SKILL_DEFAULTS[SKILL_DEFAULT_FORMS[a]]
      next if typ == nil
      $cha_typical_skill[a] = typ.dup
      $cha_add_skill[a] = ADD_DEFAULT.dup
      $cha_add_skill_set_num[a] = 3
      skill_mark(a, typ + ADD_DEFAULT, n)
      done[a] = true
      changed = true
    end
    if changed
      $game_party.instance_variable_set(:@kad_skill_def, done)
      log("固有／追加技能預設已套用") rescue nil
    end
  rescue StandardError
  end

  class << self
    alias_method :kad_enh_enforce_skilldef, :enforce unless method_defined?(:kad_enh_enforce_skilldef)
    def enforce
      kad_enh_enforce_skilldef
      begin
        if $scene != nil and $scene.class.to_s == "Scene_Map" and $game_party != nil
          @sd_tick = (@sd_tick == nil ? 0 : @sd_tick) + 1
          if @sd_tick >= 30
            @sd_tick = 0
            d = $game_party.instance_variable_get(:@kad_skill_def)
            apply_skill_defaults unless d.is_a?(Hash) and d.size >= SKILL_DEFAULTS.size + SKILL_DEFAULT_FORMS.size
          end
        end
      rescue StandardError
      end
    end
  end
end

#==============================================================================
# ■ 加強版：我方變身前後 HP、KI 等比例
#   超賽、超2、大猿、超賽大猿、撒旦超人／大超人、比克／青年巨大化，變身與變回時，
#   目前值依「變身前的 目前值／上限」比例換算到新上限（例：100/100 → 300/300；270/300 → 90/100）。
#   戰鬥不能（HP 0）維持 0。
#==============================================================================
module KAD_ENH
  def self.form_sig(id)
    [stat_rate(id, :maxhp), stat_rate(id, :maxmp)]
  rescue StandardError
    nil
  end

  def self.scale_value(cur, oldmax, newmax)
    return cur unless cur.is_a?(Numeric) and oldmax.is_a?(Numeric) and newmax.is_a?(Numeric)
    return 0 if cur <= 0
    return newmax if oldmax <= 0
    v = (cur * newmax.to_f / oldmax).round
    v = 1 if v < 1
    v = newmax if v > newmax
    v
  end

  # 每格畫面：倍率改變（變身／變回）時，用上一格的 目前值／上限 換算
  def self.hp_ratio_track
    return unless $partyc.is_a?(Array) and $game_actors != nil
    @hp_snap = {} if @hp_snap == nil
    seen = {}
    for id in $partyc
      next unless id.is_a?(Integer)
      a = $game_actors[id]
      next if a == nil
      seen[id] = true
      sig = form_sig(id)
      mh = a.maxhp; mm = a.maxmp
      prev = @hp_snap[id]
      if prev != nil and sig != nil and prev[0] != sig
        nh = scale_value(prev[1], prev[2], mh)
        nm = scale_value(prev[3], prev[4], mm)
        a.hp = nh
        a.mp = nm
        log("變身等比例 角色" + id.to_s + " HP " + prev[1].to_s + "/" + prev[2].to_s + "→" + nh.to_s + "/" + mh.to_s) rescue nil
      end
      @hp_snap[id] = [sig, a.hp, mh, a.mp, mm]
    end
    @hp_snap.keys.each { |k| @hp_snap.delete(k) unless seen[k] }
  rescue StandardError
  end

  class << self
    alias_method :kad_enh_enforce_hpratio, :enforce unless method_defined?(:kad_enh_enforce_hpratio)
    def enforce
      kad_enh_enforce_hpratio
      hp_ratio_track
    end
  end
end

# 超賽是換成另一個角色編號：原版把 HP／KI 原數值照搬，這裡改為等比例
module Share
  if (method_defined?(:on_off_super_saiyazin) or private_method_defined?(:on_off_super_saiyazin)) and !(method_defined?(:kad_enh_onoff_ssj_ratio) or private_method_defined?(:kad_enh_onoff_ssj_ratio))
    alias_method :kad_enh_onoff_ssj_ratio, :on_off_super_saiyazin
  end
  if method_defined?(:kad_enh_onoff_ssj_ratio) or private_method_defined?(:kad_enh_onoff_ssj_ratio)
    def on_off_super_saiyazin(no, on_off = 1)
      pair = {1 => [3, 14], 2 => [5, 18], 3 => [12, 19], 4 => [17, 20], 6 => [25, 26], 7 => [16, 32]}[no]
      before = nil
      if pair != nil
        begin
          src = (on_off == 0 ? pair[0] : pair[1])
          a = $game_actors[src]
          before = [a.hp, a.maxhp, a.mp, a.maxmp] if a != nil and $partyc.is_a?(Array) and $partyc.include?(src)
        rescue StandardError
          before = nil
        end
      end
      r = kad_enh_onoff_ssj_ratio(no, on_off)
      if before != nil
        begin
          dst = (on_off == 0 ? pair[1] : pair[0])
          if $partyc.include?(dst)
            b = $game_actors[dst]
            b.hp = KAD_ENH.scale_value(before[0], before[1], b.maxhp)
            b.mp = KAD_ENH.scale_value(before[2], before[3], b.maxmp)
            snap = KAD_ENH.instance_variable_get(:@hp_snap)
            snap.delete(dst) if snap.is_a?(Hash)
          end
        rescue StandardError
        end
      end
      r
    end
  end
end

# BOSS 強制變身：待命中的敵人下一次行動改用原版變身招式；每格畫面檢查變身是否完成
class Scene_Db_Battle_Anime
  if (method_defined?(:ene_action_set) or private_method_defined?(:ene_action_set)) and !(method_defined?(:kad_enh_ene_action_force) or private_method_defined?(:kad_enh_ene_action_force))
    alias_method :kad_enh_ene_action_force, :ene_action_set
  end
  if method_defined?(:kad_enh_ene_action_force) or private_method_defined?(:kad_enh_ene_action_force)
    def ene_action_set(*args)
      r = kad_enh_ene_action_force(*args)
      begin
        n = (@attackcourse == 1 ? KAD_ENH.force_action(@enenum, @ene_set_action) : @ene_set_action)
        if n != @ene_set_action
          KAD_ENH.log("強制變身：位置" + @enenum.to_s + " 使用變身招式 " + n.to_s) rescue nil
          @ene_set_action = n
        end
      rescue StandardError
      end
      r
    end
  end
end

module KAD_ENH
  class << self
    alias_method :kad_enh_enforce_forcewatch, :enforce unless method_defined?(:kad_enh_enforce_forcewatch)
    def enforce
      kad_enh_enforce_forcewatch
      force_watch
    end
  end
end

#==============================================================================
# ■ 加強版：敵人「切尾巴」效果（招式屬性 25）
#   原版只處理托馬一行與悟飯的大猿（解除大猿）；其他被打中的角色只會被改回一般尺寸圖。
#   - 撒旦大超人、比克／青年巨大化：沒有尾巴，不受影響（維持巨大圖）。
#   - 加強版新增的大猿（悟空、貝吉塔、特蘭克斯、巴達克、未來悟飯，含超賽／超2大猿）：照原版大猿解除大猿。
#==============================================================================
class Scene_Db_Battle_Anime
  if (method_defined?(:chk_battle_damage) or private_method_defined?(:chk_battle_damage)) and !(method_defined?(:kad_enh_cbd_tail) or private_method_defined?(:kad_enh_cbd_tail))
    alias_method :kad_enh_cbd_tail, :chk_battle_damage
  end
  if method_defined?(:kad_enh_cbd_tail) or private_method_defined?(:kad_enh_cbd_tail)
    def chk_battle_damage(*args)
      pre = nil
      begin
        if @attackcourse == 1 and @ene_set_action.is_a?(Integer) and @ene_set_action > 10 and $cha_bigsize_on.is_a?(Array)
          sk = $data_skills[@ene_set_action - 10]
          if sk != nil and sk.element_set.include?(25)
            i = @chanum.to_i
            pre = [i, $partyc[i]] if $cha_bigsize_on[i] == true
          end
        end
      rescue StandardError
        pre = nil
      end
      r = kad_enh_cbd_tail(*args)
      begin
        if pre != nil and $cha_bigsize_on[pre[0]] != true and $partyc[pre[0]] == pre[1]
          id = pre[1]
          if (id == KAD_ENH::SATAN and KAD_ENH.satan_stage == 2) or (KAD_ENH::GIANT[id] != nil and KAD_ENH.giant?(id))
            $cha_bigsize_on[pre[0]] = true
            KAD_ENH.log("切尾巴：角色" + id.to_s + " 巨大化不受影響") rescue nil
          elsif KAD_ENH::OOZ_NEW[id] != nil and KAD_ENH.oozaru?(id)
            on_off_oozaru(KAD_ENH::OOZ_NEW[id], 1)
            $cha_bigsize_on[pre[0]] = false
            KAD_ENH.log("切尾巴：角色" + id.to_s + " 解除大猿") rescue nil
          end
        end
      rescue StandardError
      end
      r
    end
  end
end

#==============================================================================
# ■ 加強版：全員必殺技「瞬擊全體」（技能 298，KI 0）
#   能開必殺技清單時（必卡或同流派卡）就能選；對每個活著的敵人各做一次普通攻擊
#   （演出、傷害都照普通攻擊，傷害 100%）。所有我方角色與變身型態都有，作戰自動時電腦也會選用。
#==============================================================================
module KAD_ENH
  ALL_ATK_SKILL = 298
  ALL_ATK_NAME = "一瞬八方"
  LEVEL_IDS.push(ALL_ATK_SKILL) unless LEVEL_IDS.include?(ALL_ATK_SKILL)
  MENU_SKILL_TW[ALL_ATK_SKILL] = ALL_ATK_NAME

  def self.install_all_atk
    return if $data_skills == nil or @allatk_inst.equal?($data_skills)
    src = $data_skills[1]
    return if src == nil
    sk = Marshal.load(Marshal.dump(src))
    sk.id = ALL_ATK_SKILL
    sk.name = ALL_ATK_NAME
    sk.description = ALL_ATK_NAME
    sk.mp_cost = 0
    sk.base_damage = 0
    sk.scope = 2
    sk.element_set = [27]
    $data_skills[ALL_ATK_SKILL] = sk
    @allatk_inst = $data_skills
  rescue StandardError
  end

  def self.grant_all_atk
    return if $game_actors == nil or $data_actors == nil or $data_skills == nil or $data_skills[ALL_ATK_SKILL] == nil
    for a in 3..32
      next if $data_actors[a] == nil
      ac = $game_actors[a]
      next if ac == nil
      ac.learn_skill(ALL_ATK_SKILL) unless ac.skill_learn?($data_skills[ALL_ATK_SKILL])
    end
  rescue StandardError
  end

  class << self
    alias_method :kad_enh_enforce_allatk, :enforce unless method_defined?(:kad_enh_enforce_allatk)
    def enforce
      kad_enh_enforce_allatk
      begin
        install_all_atk
        @aa_tick = (@aa_tick == nil ? 0 : @aa_tick) + 1
        if @aa_tick >= 30 or @aa_key != ($game_actors == nil ? 0 : $game_actors.object_id)
          @aa_tick = 0
          @aa_key = ($game_actors == nil ? 0 : $game_actors.object_id)
          grant_all_atk
        end
      rescue StandardError
      end
    end

    alias_method :kad_enh_after_skill_event_allatk, :after_skill_event unless method_defined?(:kad_enh_after_skill_event_allatk)
    def after_skill_event
      kad_enh_after_skill_event_allatk
      install_all_atk
      grant_all_atk
    end
  end
end

class Scene_Db_Battle_Anime
  # 對每個敵人演出前，暫時把行動改成普通攻擊（動作、傷害都照普通攻擊）；傷害處理完再改回
  alias_method :kad_enh_battle_start_allatk, :battle_start unless method_defined?(:kad_enh_battle_start_allatk) or private_method_defined?(:kad_enh_battle_start_allatk)
  def battle_start(*args)
    @kad_allatk = nil
    begin
      if @attackcourse == 0 and @scombo_flag != true and $cha_set_action.is_a?(Array) and
         $cha_set_action[@chanum.to_i] == KAD_ENH::ALL_ATK_SKILL + 10
        @kad_allatk = @chanum.to_i
        $cha_set_action[@kad_allatk] = 1
      end
    rescue StandardError
      @kad_allatk = nil
    end
    ok = false
    begin
      r = kad_enh_battle_start_allatk(*args)
      ok = true
      r
    ensure
      # 演出出錯時立即改回；正常時等傷害處理完（chk_battle_damage）再改回
      if !ok and @kad_allatk != nil
        $cha_set_action[@kad_allatk] = KAD_ENH::ALL_ATK_SKILL + 10 rescue nil
        @kad_allatk = nil
      end
    end
  end

  alias_method :kad_enh_cbd_allatk, :chk_battle_damage unless method_defined?(:kad_enh_cbd_allatk) or private_method_defined?(:kad_enh_cbd_allatk)
  def chk_battle_damage(*args)
    kad_enh_cbd_allatk(*args)
  ensure
    if @kad_allatk != nil
      $cha_set_action[@kad_allatk] = KAD_ENH::ALL_ATK_SKILL + 10 rescue nil
      @kad_allatk = nil
    end
  end
end

# 「一瞬八方」的作戰自動規則：
#   作戰設為「任意」或「KI不消耗」時：存活敵人 3 以上 → 自動選一瞬八方；
#   存活敵人 2 以下 → 從角色自己 KI 0 的單體攻擊必殺技隨機選一招，沒有的話選 KI 消耗最低的單體攻擊必殺技。
#   其他作戰（小技、大技、指定）維持原樣，一瞬八方不被自動選到；作戰指定的技若是它，暫時改指定第一招。
module KAD_ENH
  def self.alive_enemies
    return 0 unless $enedead.is_a?(Array)
    # 第三十五次：敵人從第 0 格開始（原本從第 1 格數，3 個敵人只算到 2 個）
    n = 0
    for x in 0...$enedead.size
      n += 1 if $enedead[x] == false
    end
    n
  end

  def self.single_attack_skill?(sk)
    return false if sk == nil or sk.id == ALL_ATK_SKILL
    return false unless sk.scope == 1
    el = sk.element_set
    return false if el.include?(10) or el.include?(26) or el.include?(33)
    return false unless el.include?(27) or el.include?(28)
    sk.base_damage.is_a?(Integer) and sk.base_damage > 1
  end

  # 回傳 true 表示已設好行動
  def self.auto_isshun(scene, chano, orderno)
    return false unless $cha_tactics.is_a?(Array) and $cha_tactics[1].is_a?(Array)
    tac = $cha_tactics[1][chano]
    tac = 0 if tac == nil
    return false unless tac == 0 or tac == 1
    a = $game_actors[chano]
    sk98 = $data_skills[ALL_ATK_SKILL]
    return false if a == nil or sk98 == nil or !a.skill_learn?(sk98)
    if alive_enemies >= 3
      $cha_set_action[orderno] = ALL_ATK_SKILL + 10
      return true
    end
    cand = []
    for sk in a.skills
      next unless single_attack_skill?(sk)
      cand.push(sk)
    end
    return false if cand.empty?
    zero = cand.select { |sk| scene.get_mp_cost(chano, sk.id) == 0 }
    if zero.empty?
      aff = cand.select { |sk| scene.get_mp_cost(chano, sk.id) <= a.mp }
      return false if aff.empty?
      low = aff.map { |sk| scene.get_mp_cost(chano, sk.id) }.min
      zero = aff.select { |sk| scene.get_mp_cost(chano, sk.id) == low }
    end
    pick = zero[rand(zero.size)]
    $cha_set_action[orderno] = pick.id + 10
    true
  rescue StandardError
    false
  end
end

class Scene_Db_Battle
  if (method_defined?(:set_auto_tec) or private_method_defined?(:set_auto_tec)) and !(method_defined?(:kad_enh_set_auto_tec_allatk) or private_method_defined?(:kad_enh_set_auto_tec_allatk))
    alias_method :kad_enh_set_auto_tec_allatk, :set_auto_tec
  end
  if method_defined?(:kad_enh_set_auto_tec_allatk) or private_method_defined?(:kad_enh_set_auto_tec_allatk)
    def set_auto_tec(chano, orderno)
      done = false
      begin
        done = KAD_ENH.auto_isshun(self, chano, orderno)
      rescue StandardError
        done = false
      end
      return if done
      a = nil
      had = false
      keep_tac = nil
      begin
        sid = KAD_ENH::ALL_ATK_SKILL
        a = $game_actors[chano]
        if a != nil and $data_skills[sid] != nil and a.skill_learn?($data_skills[sid])
          had = true
          a.forget_skill(sid)
          if $cha_tactics.is_a?(Array) and $cha_tactics[7].is_a?(Array) and $cha_tactics[7][chano] == sid
            keep_tac = sid
            $cha_tactics[7][chano] = (a.skills.size > 0 ? a.skills[0].id : 0)
          end
        end
      rescue StandardError
      end
      begin
        kad_enh_set_auto_tec_allatk(chano, orderno)
      ensure
        begin
          a.learn_skill(KAD_ENH::ALL_ATK_SKILL) if had and a != nil
          $cha_tactics[7][chano] = keep_tac if keep_tac != nil
        rescue StandardError
        end
      end
    end
  end
end

#==============================================================================
# ■ 加強版：撒旦（超人／大超人）學習指定單招，及 Z3 演出的撒旦圖替換
#   只有「Z3 演出風格」＋「撒旦本人出招（非組合技）」＋「超人／大超人狀態」＋「出招為下列學習招式」時生效。
#   1. 傷害：只有撒旦使用時基礎傷害 +5（暫時修改，演算後還原；原角色不受影響）。
#   2. 影格：演出程式要求的原角色影格，改畫撒旦對應影格（一般圖／必殺技圖／正面圖／S4 放大圖）。
#   3. 寫死的大圖：以撒旦圖取代（大小與原圖相同；念力為 114×151，由 102.rb 配合）。
#==============================================================================
module KAD_ENH
  SAT_LEARN = [5, 6, 7, 32, 33, 34, 35, 36, 39, 46, 47, 48, 52, 62, 63, 64, 72, 73, 82, 83,
               91, 92, 93, 94, 101, 102, 103, 104, 124, 226, 228, 229, 230]
  SAT_PLUS = 5
  SAT_OWN_ANIM = [291]
  # 2026/10/21 第九次：一般狀態也可使用；新增的招式（演出替換用，不加 +5）
  SAT_EXTRA = [26, 33, 34, 41, 53, 54, 65, 74, 75, 84, 95, 107, 125, 130, 146, 151, 152, 155, 176, 198, 215, 216,
               241, 242, 250, 260, 269, 277]
  SAT_PLUS_IDS = SAT_LEARN + [41, 216]
  SAT_GROUP = {}
  { :goku => [5, 6, 7, 72], :gohan => [46, 47, 48, 52], :krillin => [62, 63, 64],
    :tien => [82, 83], :chiao => [91, 92, 93, 94], :roshi => [226, 228, 229, 230],
    :piccolo => [32, 33, 34, 35, 36, 39, 41], :chichi => [101, 102, 103, 104], :vegeta => [124] }.each do |g, ids|
    ids.each { |i| SAT_GROUP[i] = g }
  end
  # 原角色影格 => [圖種, 撒旦影格]；圖種 :S 必殺技圖、:N 一般圖、:F 正面圖、:B 放大的 S4
  SAT_MAPS = {
    :krillin => {0 => [:S, 0], 1 => [:S, 1], 2 => [:S, 0], 3 => [:S, 1], 4 => [:S, 11], 5 => [:S, 11], 6 => [:S, 1], 7 => [:S, 11], 8 => [:S, 2]},
    :tien    => {0 => [:S, 0], 2 => [:S, 2], 3 => [:F]},
    :chiao   => {0 => [:S, 0], 1 => [:S, 1], 2 => [:F], 3 => [:S, 1], 6 => [:S, 0], 7 => [:S, 11]},
    :roshi   => {0 => [:S, 0], 1 => [:S, 1], 2 => [:S, 0], 3 => [:S, 2], 4 => [:F], 5 => [:S, 2], 6 => [:F]},
    :piccolo => {2 => [:S, 0], 3 => [:S, 1], 4 => [:S, 11], 5 => [:S, 0], 13 => [:N, 8], 14 => [:S, 2]},
    :chichi  => {1 => [:S, 2], 2 => [:S, 11], 3 => [:S, 7], 4 => [:N, 15], 5 => [:S, 12]},
    :goku    => {0 => [:S, 0], 2 => [:F], 3 => [:S, 2], 4 => [:F]},
    :gohan   => {0 => [:S, 0], 1 => [:S, 1], 2 => [:S, 0], 3 => [:S, 2], 4 => [:F], 12 => [:S, 8], 17 => [:N, 9], 18 => [:B]},
    :vegeta  => {1 => [:S, 1], 5 => [:S, 0], 6 => [:S, 2]}
  }
  # 各招式個別指定（蓋過流派表）：招式編號 => {原影格 => [圖種, 影格]}
  S0 = [:S, 0]; S1 = [:S, 1]; S2 = [:S, 2]; N8 = [:N, 8]
  SAT_SKILL_MAPS = {
    5 => {3 => S2}, 72 => {3 => S2}, 7 => {3 => S2}, 62 => {3 => S0}, 48 => {12 => S0},
    33 => {4 => S0}, 34 => {4 => S2}, 36 => {5 => [:N, 2]}, 41 => {5 => [:N, 2]},
    75 => {3 => S2}, 93 => {0 => [:S, 3]}, 102 => {4 => S0}, 103 => {3 => S2}, 104 => {2 => S0, 3 => S2},
    107 => {5 => S0}, 124 => {5 => S0, 6 => S2}, 226 => {3 => S1}, 228 => {4 => S0, 5 => S2},
    242 => {4 => N8}, 151 => {4 => N8}, 152 => {4 => N8}, 155 => {4 => S0}, 215 => {4 => N8}, 216 => {4 => N8}
  }
  # 只在串接的第幾段才套用：招式編號 => {原影格 => 段落}（全功率地獄閃光：第 3 段才是地獄閃光）
  SAT_CHAIN_ONLY = {216 => {4 => 2}}
  # 第四十一次：爆裂沖擊（52）原本的 S4 大圖改為一般圖第 2 格
  SAT_SKILL_MAPS[52] = {18 => [:N, 2]}
  # 第四十一次：正面圖水平位移（向氣的中央靠近）：招式編號 => 點數（負＝往左）
  SAT_F_DX = {6 => -10, 230 => -20}
  # 寫死大圖：原檔名 => 撒旦圖
  SAT_BIGPIC = {
    "FC風_GBZ1 戦闘_ピッコロ_爆裂波"  => "加強版_撒旦_爆裂波大圖A",
    "FC風_GBZ1 戦闘_ピッコロ_爆裂波2" => "加強版_撒旦_爆裂波大圖B",
    "Z3_必殺技_カットイン_魔貫光殺砲(ピッコロ)" => "加強版_撒旦_魔貫光殺炮切入",
    "Z3_必殺技_魔貫光殺砲(ピッコロ)" => "加強版_撒旦_魔貫光殺炮大圖",
    "Z3_必殺技_激烈光弾(ピッコロ)"   => "加強版_撒旦_激烈光彈大圖",
    "Z3_必殺技_魔閃光(ゴハン)"       => "加強版_撒旦_魔閃光大圖",
    "Z3_必殺技_魔閃光(ゴハン：戦闘服)" => "加強版_撒旦_魔閃光大圖",
    "Z3_必殺技_気円斬(クリリン)"     => "加強版_撒旦_氣圓斬大圖",
    "Z3_必殺技_気功砲(テンシンハン)" => {84 => "加強版_撒旦特寫_氣功砲D", :def => "加強版_撒旦_氣功砲大圖"},
    "Z3_必殺技_気功砲(テンシンハン)_反転" => {84 => "加強版_撒旦特寫_氣功砲D反轉"},
    "Z3_必殺技_超能力(チャオズ)"     => "加強版_撒旦_念力大圖",
    "DB3_亀仙人カメハメは"           => "加強版_撒旦_MAX龜派大圖",
    "Z3_戦闘_必殺技_魔封波(亀仙人_普段着)" => "加強版_撒旦_魔封波大圖",
    "Z3_戦闘_必殺技_魔封波(亀仙人_黒道着)" => "加強版_撒旦_魔封波大圖",
    # 第九次：各角色大特寫改為公仔頭＋眼部特寫
    "Z3_必殺技_気円烈斬(クリリン)" => "加強版_撒旦特寫_氣圓烈斬",
    "Z3_必殺技_繰気弾(ヤムチャ)" => "加強版_撒旦特寫_操氣彈",
    "FC風_ZSSD_必殺技_繰気弾(ヤムチャ)2" => "加強版_撒旦特寫_操氣彈2",
    "Z3_必殺技_どどん波(チャオズ1)" => "加強版_撒旦特寫_洞洞波",
    "Z3_必殺技_芭蕉扇(チチ)" => "加強版_撒旦特寫_芭蕉扇",
    "Z3_必殺技_ビッグバンアタック(ベジータ)" => "加強版_撒旦特寫_大爆炸",
    "Z3_必殺技_ビッグバンアタック(超ベジータ)" => "加強版_撒旦特寫_大爆炸超",
    "ZG_必殺技_ファイナルフラッシュ(溜め)_ベジータ" => "加強版_撒旦特寫_FF溜め",
    "ZG_必殺技_ファイナルフラッシュ(溜め)_ベジータ(気)" => "加強版_撒旦特寫_FF溜め",
    "ZG_必殺技_ファイナルフラッシュ(発動)_ベジータ" => "加強版_撒旦特寫_FF發動",
    "ZG_必殺技_激烈魔閃光1(悟飯)" => "加強版_撒旦特寫_激烈魔閃光",
    "ZG_必殺技_激烈魔閃光1(悟飯)_赤道着" => "加強版_撒旦特寫_激烈魔閃光",
    "ZG_必殺技_激烈魔閃光2(悟飯)" => "加強版_撒旦特寫_激烈魔閃光",
    "ZG_必殺技_激烈魔閃光2(悟飯)_赤道着" => "加強版_撒旦特寫_激烈魔閃光",
    "Z3_必殺技_親子カメハメ波(ゴハンのみ)" => "加強版_撒旦特寫_親子龜派",
    "Z3_必殺技_親子カメハメ波(ゴハンのみ)_赤道着" => "加強版_撒旦特寫_親子龜派",
    "Z3_必殺技_超カメハメ波(悟空)" => "加強版_撒旦特寫_超龜派悟空",
    "Z3_必殺技_超カメハメ波(悟空_ボロボロ)" => "加強版_撒旦特寫_超龜派悟空",
    "Z3_必殺技_超カメハメ波(悟空_さらにボロボロ)" => "加強版_撒旦特寫_超龜派悟空",
    "Z3_必殺技_超カメハメ波(悟空_バトルスーツ)" => "加強版_撒旦特寫_超龜派悟空",
    "Z3_必殺技_超カメハメ波(未来悟飯)" => "加強版_撒旦特寫_超龜派未來悟飯",
    "Z3_必殺技_超カメハメ波(未来悟飯超)" => "加強版_撒旦特寫_超龜派未來悟飯",
    "Z3_必殺技_ミスティックフラッシャー(若者)" => "加強版_撒旦特寫_神秘閃光",
    "Z3_必殺技_バーニングアタック(トランクス)" => "加強版_撒旦特寫_烈焰攻擊",
    "Z3_必殺技_バーニングアタック(超トランクス)" => "加強版_撒旦特寫_烈焰攻擊",
    "Z3_必殺技_バーニングアタック(トランクス(剣持ち長髪))" => "加強版_撒旦特寫_烈焰攻擊",
    "Z3_必殺技_バーニングアタック(超トランクス(剣持ち長髪))" => "加強版_撒旦特寫_烈焰攻擊",
    "Z3_必殺技_18号エネルギーウェイブ" => "加強版_撒旦特寫_十八號",
    "Z3_必殺技_18号エネルギーウェイブ(着替)" => "加強版_撒旦特寫_十八號",
    "Z3_必殺技_ヘルズフラッシュ(16号)" => "加強版_撒旦特寫_十六號",
    "Z3_必殺技_フレイムバレット(トーマ)" => "加強版_撒旦特寫_多馬",
    "Z3_必殺技_ハンティングアロー(セリパ)" => "加強版_撒旦特寫_莎莉巴",
    "Z3_必殺技_アングリーランチャー(トテッポ)" => "加強版_撒旦特寫_多達布",
    "Z3_必殺技_マッシブカタパルト(パンブーキン)" => "加強版_撒旦特寫_普普堅"
  }
  # ZG 烈焰攻擊的寬幅特寫（名稱後面接 1～4）
  SAT_BURN_RE = /\AZG_必殺技_バーニングアタック_.*[1-4]\z/
  SAT_FOUR = "Z3_戦闘_必殺技_テンシンハン"

  class << self
    attr_accessor :sat_sid, :cur_scene
  end

  def self.sat_suffix
    st = satan_stage
    st == 1 ? "(超人)" : (st == 2 ? "(銀河)" : "(巨大)")   # 一般狀態用無光圈的版本（正面、S4大、四身拳沒有一般版圖檔）
  end

  # 此刻是否為「撒旦本人出招」的情況，回傳招式編號（否則 nil）
  def self.sat_active_sid(scene)
    return nil unless scene.instance_variable_get(:@attackcourse) == 0
    return nil if scene.instance_variable_get(:@scombo_flag) == true
    # 第二十六次：不限 Z3 章節（撒旦招式一律播 Z3 版演出，見 anim_progress）
    i = scene.instance_variable_get(:@chanum).to_i
    return nil unless $partyc.is_a?(Array) and $partyc[i] == SATAN
    act = $cha_set_action[i]
    return nil unless act.is_a?(Integer) and act >= 11
    sid = act - 10
    return sid if SAT_OWN_ANIM.include?(sid)   # 撒旦自己的招式中也要逐格替換的（爆發波）
    satan_gain?(sid) ? sid : nil
  rescue StandardError
    nil
  end

  # 影格替換：回傳 [圖種(0一般/1必殺技/nil＝指定圖名), 圖名, 影格]
  def self.sat_override(scene, mode, cha_chg_no)
    sid = @sat_sid
    return nil if sid == nil or cha_chg_no != 0
    return nil unless scene.instance_variable_get(:@attackcourse) == 0
    i = scene.instance_variable_get(:@chanum).to_i
    return nil if $cha_bigsize_on.is_a?(Array) and $cha_bigsize_on[i] == true
    rect = scene.instance_variable_get(:@charect)
    return nil if rect.nil? or rect.width != 96 or rect.height != 96
    g = SAT_GROUP[sid]
    fr = rect.y / 96
    v = nil
    v = SAT_SKILL_MAPS[sid][fr] if SAT_SKILL_MAPS[sid] != nil
    if v == nil and g != nil and SAT_MAPS[g] != nil
      v = SAT_MAPS[g][fr]
    end
    return nil if v == nil
    lim = (SAT_CHAIN_ONLY[sid] == nil ? nil : SAT_CHAIN_ONLY[sid][fr])
    if lim != nil
      cs = scene.instance_variable_get(:@kad_chain_stage)
      return nil unless cs == lim
    end
    sfx = sat_suffix
    case v[0]
    when :S then [1, nil, v[1]]
    when :N then [0, nil, v[1]]
    when :F
      nm = "加強版_戦闘_サタン正面" + sfx
      satan_pic_ok?(nm) ? [nil, nm, 0] : nil
    when :B
      nm = "加強版_戦闘_サタンS4大" + sfx
      satan_pic_ok?(nm) ? [nil, nm, 0] : nil
    else
      nil
    end
  rescue StandardError
    nil
  end
end

# 演出：記錄撒旦出招編號；影格替換
class Scene_Db_Battle_Anime
  alias_method :kad_enh_battle_start_sat3, :battle_start unless method_defined?(:kad_enh_battle_start_sat3) or private_method_defined?(:kad_enh_battle_start_sat3)
  def battle_start(*args)
    prev = KAD_ENH.sat_sid
    prev_sc = KAD_ENH.cur_scene
    begin
      KAD_ENH.sat_sid = KAD_ENH.sat_active_sid(self)
    rescue StandardError
      KAD_ENH.sat_sid = nil
    end
    KAD_ENH.cur_scene = self
    begin
      kad_enh_battle_start_sat3(*args)
    ensure
      KAD_ENH.sat_sid = prev
      KAD_ENH.cur_scene = prev_sc
    end
  end

  alias_method :kad_enh_output_battle_anime_sat3, :output_battle_anime unless method_defined?(:kad_enh_output_battle_anime_sat3) or private_method_defined?(:kad_enh_output_battle_anime_sat3)
  def output_battle_anime(n = 0, y = 0, cha_chg_no = 0)
    ov = nil
    keep = nil
    shifted = nil
    begin
      ov = KAD_ENH.sat_override(self, n, cha_chg_no)
      if ov != nil
        keep = @charect
        @charect = Rect.new(0, 96 * ov[2], 96, 96)
        @kad_sat_force = ov
        # 第四十一次：正面圖在氣（火焰）中的水平位置微調（界王拳、魔封波）
        if ov[1].is_a?(String) and ov[1].include?("正面")
          dx = KAD_ENH::SAT_F_DX[KAD_ENH.sat_sid]
          if dx.is_a?(Integer) and dx != 0 and @chax.is_a?(Numeric)
            @chax += dx
            shifted = dx
          end
        end
      end
    rescue StandardError
      ov = nil
    end
    begin
      kad_enh_output_battle_anime_sat3(n, y, cha_chg_no)
    ensure
      @chax -= shifted if shifted.is_a?(Integer)
      if ov != nil
        @charect = keep
        @kad_sat_force = nil
      end
    end
  end

  # 傷害：撒旦使用學習招式時基礎傷害 +5（暫時修改）
  alias_method :kad_enh_damage_calculation_sat3, :damage_calculation unless method_defined?(:kad_enh_damage_calculation_sat3) or private_method_defined?(:kad_enh_damage_calculation_sat3)
  def damage_calculation(*args)
    sk = nil
    keep = nil
    begin
      sid = KAD_ENH.sat_active_sid(self)
      sk = $data_skills[sid] if sid != nil
      if sk != nil and KAD_ENH::SAT_PLUS_IDS.include?(sk.id) and sk.base_damage.is_a?(Integer)
        keep = sk.base_damage
        sk.base_damage = keep + KAD_ENH::SAT_PLUS
      else
        sk = nil
      end
    rescue StandardError
      sk = nil
    end
    begin
      kad_enh_damage_calculation_sat3(*args)
    ensure
      sk.base_damage = keep if sk != nil and keep != nil
    end
  end
end

# 人物圖：影格替換時改用指定的圖種／圖名
module Share
  alias_method :kad_enh_sbcn_sat3, :set_battle_character_name unless method_defined?(:kad_enh_sbcn_sat3) or private_method_defined?(:kad_enh_sbcn_sat3)
  def set_battle_character_name(cha_no, pic_mode = 0)
    f = nil
    begin
      f = instance_variable_get(:@kad_sat_force)
      f = nil unless f.is_a?(Array) and cha_no == KAD_ENH::SATAN
    rescue StandardError
      f = nil
    end
    if f != nil and f[1] == nil
      pic_mode = f[0]
    end
    r = kad_enh_sbcn_sat3(cha_no, pic_mode)
    r = f[1] if f != nil and f[1] != nil
    r
  end
end

# 寫死大圖／四身拳分身表：撒旦出招時改讀撒旦圖
class << Cache
  alias_method :kad_enh_picture_sat3, :picture unless method_defined?(:kad_enh_picture_sat3) or private_method_defined?(:kad_enh_picture_sat3)
  def picture(filename)
    begin
      sid = KAD_ENH.sat_sid
      begin
        sc = KAD_ENH.cur_scene
        sid = KAD_ENH.sat_chain_key(sc, sid) if sid != nil and sc != nil
      rescue StandardError
      end
      if sid != nil and filename.is_a?(String)
        nm = KAD_ENH::SAT_BIGPIC[filename]
        nm = (nm[sid] || nm[:def]) if nm.is_a?(Hash)
        nm = (nm[KAD_ENH.satan_stage] || nm[:def]) if nm.is_a?(Hash)
        if nm == nil and filename =~ KAD_ENH::SAT_BURN_RE
          nm = (defined?(KAD_ENH::SAT_BURN_WIDE) ? KAD_ENH::SAT_BURN_WIDE[KAD_ENH.satan_stage] : nil) || "加強版_撒旦特寫_烈焰攻擊寬"
        end
        nm = "加強版_撒旦四身拳" + KAD_ENH.sat_suffix if (sid == 82 or sid == 84) and filename == KAD_ENH::SAT_FOUR   # 四身拳／四身拳氣功炮的分身飛升
        if nm != nil and KAD_ENH.satan_pic_ok?(nm)
          return kad_enh_picture_sat3(nm)
        end
      end
    rescue StandardError
    end
    kad_enh_picture_sat3(filename)
  end
end

# 診斷：撒旦當隊長時，記錄隊長事件實際顯示的圖（寫進 kad_party_log，同一組內容只記一次）
class Game_Event
  alias_method :kad_enh_refresh_diag31, :refresh unless method_defined?(:kad_enh_refresh_diag31) or private_method_defined?(:kad_enh_refresh_diag31)
  def refresh
    begin
      # 開局全解鎖會跳過「時之間」事件（原本由它打開地圖小人顯示開關 471~473），
      # 三個開關全關時，所有隊長小人都不會顯示；這裡照原事件的規則補上（var40=0→472+473、1→471+473、>=2→471+472）
      if $game_switches != nil and $game_variables != nil and KAD_ENH.leader_event?(self) and
         !$game_switches[471] and !$game_switches[472] and !$game_switches[473]
        v40 = $game_variables[40].to_i
        $game_switches[471] = (v40 != 0)
        $game_switches[472] = (v40 != 1)
        $game_switches[473] = (v40 < 2)
        KAD_ENH.log("補開地圖小人顯示開關 var40=" + v40.to_s + " -> 471~473=" + [471, 472, 473].map { |i| $game_switches[i] }.inspect)
      end
    rescue StandardError
    end
    kad_enh_refresh_diag31
    begin
      lid = ($game_variables == nil ? nil : $game_variables[KAD_ENH::LEADER_VAR])
      # 撒旦：這個事件目前沒有顯示任何圖，但同一狀態下改當悟空（隊長編號 3）就會顯示的話，就借悟空的頁面再換成撒旦圖
      # （不依賴開關判斷；悟空本來也不顯示的事件，例如飛行用的隱藏頁，維持不顯示）
      if lid == KAD_ENH::SATAN and KAD_ENH.leader_event?(self) and @character_name.to_s == "" and !(@page != nil and KAD_ENH.hide_page?(@page))
        data = $game_variables.instance_variable_get(:@data)
        old = data[KAD_ENH::LEADER_VAR]
        shown = false
        begin
          data[KAD_ENH::LEADER_VAR] = 3
          kad_enh_refresh_diag31
          shown = (@character_name.to_s != "")
        ensure
          data[KAD_ENH::LEADER_VAR] = old
        end
        if shown
          KAD_ENH.apply_leader_gfx(self, KAD_ENH::SATAN)
        else
          kad_enh_refresh_diag31
        end
      end
      if lid == KAD_ENH::SATAN and KAD_ENH.leader_event?(self)
        pg = @page
        sig = [$game_map == nil ? nil : $game_map.map_id, @id, @character_name, @character_index, @kad_gfx_over,
               (pg == nil ? nil : pg.graphic.character_name), KAD_ENH.satan_stage, $game_switches == nil ? nil : $game_switches[19]]
        @kad_diag31 = [] if @kad_diag31 == nil
        unless @kad_diag31.include?(sig)
          @kad_diag31.push(sig)
          @kad_diag31.shift if @kad_diag31.size > 6
          KAD_ENH.log("撒旦隊長事件 地圖=" + sig[0].inspect + " 事件=" + sig[1].inspect + " 目前圖=" + sig[2].inspect + "/" + sig[3].inspect +
                      " 蓋圖=" + sig[4].inspect + " 頁面圖=" + sig[5].inspect + " 狀態=" + sig[6].inspect + " 飛行開關=" + sig[7].inspect +
                      " 代用=" + (KAD_ENH.leader_substitute(self).inspect) +
                      " 開關471~473=" + [471, 472, 473].map { |i| $game_switches[i] }.inspect +
                      " 成立頁面隊長值=" + KAD_ENH.leader_active_vals(self).inspect)
        end
      end
    rescue StandardError
    end
  end
end

#==============================================================================
# ■ 加強版修正（2026/10/21 第十三次：撒旦招式逐格替換 — 依「演出段落＋一般圖／特殊圖＋格號」）
#==============================================================================
module KAD_ENH
  # 招式編號 => { [演出 pattern, 圖種(0一般/1特殊), 原格] => [:S/:N, 撒旦格] }
  SAT_FRAME_MAPS = {
    93 => {[31, 0, 5] => [:N, 8], [31, 1, 0] => [:S, 0], [32, 1, 0] => [:S, 0], [193, 1, 0] => [:S, 0]},
    95 => {[31, 0, 5] => [:N, 8], [31, 1, 0] => [:S, 0], [32, 1, 0] => [:S, 0], [2195, 1, 0] => [:S, 0], [2195, 1, 7] => [:S, 11]},
    102 => {[31, 0, 5] => [:N, 8], [31, 1, 0] => [:S, 0], [32, 1, 0] => [:S, 0], [1202, 1, 4] => [:S, 11]},
    103 => {[31, 0, 5] => [:N, 8], [31, 1, 0] => [:S, 0], [32, 1, 0] => [:S, 0], [1203, 1, 2] => [:S, 11], [1203, 1, 3] => [:S, 12]},
    104 => {[31, 0, 5] => [:N, 8], [31, 1, 0] => [:S, 0], [32, 1, 0] => [:S, 0], [1204, 1, 5] => [:N, 8], [1204, 1, 2] => [:S, 11], [1204, 1, 3] => [:S, 12]},
    107 => {[31, 0, 5] => [:N, 8], [31, 1, 0] => [:S, 0], [32, 1, 0] => [:S, 0], [2207, 1, 5] => [:N, 8], [2207, 1, 9] => [:S, 9], [2207, 1, 10] => [:S, 10], [2207, 1, 11] => [:S, 11]},
    125 => {[31, 0, 5] => [:S, 0], [31, 1, 0] => [:N, 16], [32, 1, 0] => [:N, 16], [2225, 1, 0] => [:N, 16]},
    130 => {[31, 0, 5] => [:S, 7], [31, 1, 0] => [:N, 16], [32, 1, 0] => [:N, 16], [2230, 1, 12] => [:S, 2]},
    146 => {[31, 0, 5] => [:N, 8], [31, 1, 0] => [:S, 0], [32, 1, 0] => [:S, 0], [2246, 1, 11] => [:S, 11], [2246, 1, 10] => [:N, 15], [2246, 0, 4] => [:N, 4], [2246, 0, 3] => [:S, 13], [2246, 0, 16] => [:N, 16], [2246, 0, 1] => [:S, 1], [2246, 1, 27] => [:S, 15], [2246, 1, 28] => [:S, 3]},
    151 => {[31, 0, 5] => [:N, 8], [1251, 1, 3] => [:S, 13], [1251, 1, 7] => [:S, 8], [1251, 1, 2] => [:S, 12]},
    152 => {[31, 0, 5] => [:N, 8], [1252, 1, 6] => [:S, 11], [1252, 1, 2] => [:S, 12]},
    155 => {[31, 0, 5] => [:N, 8], [2255, 1, 12] => [:S, 8], [2255, 1, 13] => [:S, 9], [2255, 1, 3] => [:S, 7], [2255, 1, 11] => [:S, 8], [2255, 1, 14] => [:S, 9], [2255, 1, 10] => [:S, 10], [2255, 1, 6] => [:S, 11]},
    176 => {[31, 0, 5] => [:N, 5]},
    198 => {[31, 0, 5] => [:N, 8], [31, 1, 0] => [:S, 0], [32, 1, 0] => [:S, 0], [2298, 1, 2] => [:N, 2], [2298, 1, 10] => [:S, 2]},
    215 => {[31, 0, 5] => [:N, 8], [31, 1, 0] => [:S, 0], [32, 1, 0] => [:S, 11], [2315, 1, 4] => [:S, 12]},
    226 => {[31, 0, 5] => [:N, 8], [31, 1, 0] => [:S, 0], [32, 1, 0] => [:S, 0], [1326, 1, 2] => [:S, 11], [1326, 1, 3] => [:S, 12]},
    228 => {[31, 0, 5] => [:N, 8], [31, 1, 0] => [:S, 0], [32, 1, 0] => [:S, 0], [1328, 1, 4] => [:S, 1], [1328, 1, 5] => [:S, 2]},
    242 => {[31, 0, 5] => [:N, 8], [31, 1, 0] => [:S, 0], [32, 1, 0] => [:S, 0], [2342, 1, 4] => [:S, 11], [2342, 1, 7] => [:S, 12], [2342, 1, 11] => [:S, 13], [2342, 1, 10] => [:S, 17], [2342, 1, 15] => [:S, 18], [2342, 1, 17] => [:S, 3], [2342, 1, 16] => [:S, 7], [2342, 1, 18] => [:S, 11], [2342, 1, 20] => [:S, 12], [2342, 1, 29] => [:S, 11], [2342, 1, 5] => [:S, 2], [2342, 1, 2] => [:S, 12]},
    250 => {[31, 0, 5] => [:N, 16]},
    260 => {[31, 0, 5] => [:S, 12]},
    269 => {[31, 0, 5] => [:S, 11]},
    277 => {[31, 0, 5] => [:S, 6]}
  }
  SAT_SKILL_MAPS.delete(216)
  SAT_CHAIN_ONLY.delete(216)
  SAT_FULL_HELL_CHAIN = [161, 162, 225]   # 復仇標槍(151)、靈魂加農(152)、地獄閃光(215) 的演出編號
  # 寫死大圖（撒旦出招時）；值可依招式編號、再依狀態（0一般/1超人/2大超人）指定
  BIG6 = "加強版_撒旦備用_"
  { "Z3_必殺技_芭蕉扇(チチ)" => {107 => BIG6 + "芭蕉扇"},
    "Z3_必殺技_ビッグバンアタック(ベジータ)" => {125 => BIG6 + "大爆炸"},
    "Z3_必殺技_ビッグバンアタック(超ベジータ)" => {125 => BIG6 + "大爆炸超"},
    "ZG_必殺技_ファイナルフラッシュ(溜め)_ベジータ" => {130 => BIG6 + "FF公仔頭"},
    "ZG_必殺技_ファイナルフラッシュ(溜め)_ベジータ(気)" => {130 => BIG6 + "FF眼部"},
    "ZG_必殺技_ファイナルフラッシュ(発動)_ベジータ" => {130 => BIG6 + "FF發動"},
    "Z3_必殺技_ミスティックフラッシャー(若者)" => {146 => BIG6 + "神秘閃光"},
    "Z3_必殺技_スピリッツキャノン(バーダック超)スカウター有り" => {155 => BIG6 + "超級復仇標槍偵察器"},
    "Z3_必殺技_スピリッツキャノン(バーダック超)" => {155 => BIG6 + "超級復仇標槍"},
    "Z3_必殺技_18号エネルギーウェイブ" => {198 => BIG6 + "十八號"},
    "Z3_必殺技_18号エネルギーウェイブ(着替)" => {198 => BIG6 + "十八號"},
    "Z3_必殺技_フレイムバレット(トーマ)" => {250 => BIG6 + "多馬"},
    "Z3_必殺技_ハンティングアロー(セリパ)" => {260 => BIG6 + "莎莉巴"},
    "Z3_必殺技_アングリーランチャー(トテッポ)" => {269 => BIG6 + "多達布"},
    "Z3_必殺技_マッシブカタパルト(パンブーキン)" => {277 => BIG6 + "普普堅"}
  }.each do |k, v|
    old = SAT_BIGPIC[k]
    nv = (old.is_a?(Hash) ? old.dup : (old == nil ? {} : {:def => old}))
    v.each { |s, n| nv[s] = n }
    SAT_BIGPIC[k] = nv
  end
  ["Z3_必殺技_バーニングアタック(トランクス)", "Z3_必殺技_バーニングアタック(超トランクス)",
   "Z3_必殺技_バーニングアタック(トランクス(剣持ち長髪))", "Z3_必殺技_バーニングアタック(超トランクス(剣持ち長髪))"].each do |k|
    SAT_BIGPIC[k] = {176 => {0 => BIG6 + "烈焰攻擊", 1 => "加強版_撒旦特寫_烈焰攻擊", 2 => "加強版_撒旦特寫_烈焰攻擊"}}
  end
  # 第十八次：四身拳氣功炮的天津飯特寫改用備用大特寫
  # 第十九次：撒旦從天津飯學來的招式（氣功炮 83、四身拳氣功炮 84、新氣功炮 85），天津飯特寫全改用備用全身圖
  { "Z3_必殺技_気功砲(テンシンハン)" => {83 => BIG6 + "全身氣功炮", 84 => BIG6 + "全身氣功炮"},
    "Z3_必殺技_気功砲(テンシンハン)_反転" => {83 => BIG6 + "全身氣功炮反轉", 84 => BIG6 + "全身氣功炮反轉"},
    "Z3_必殺技_新気功砲(テンシンハン)" => {85 => BIG6 + "全身新氣功炮"},
    "Z3_必殺技_新気功砲(テンシンハン・服あり)" => {85 => BIG6 + "全身新氣功炮服"} }.each do |k, v|
    old = SAT_BIGPIC[k]
    nv = (old.is_a?(Hash) ? old.dup : (old == nil ? {} : {:def => old}))
    v.each { |sd, n| nv[sd] = n }
    SAT_BIGPIC[k] = nv
  end
  SAT_BURN_WIDE = {0 => BIG6 + "烈焰攻擊寬", 1 => "加強版_撒旦特寫_烈焰攻擊寬", 2 => "加強版_撒旦特寫_烈焰攻擊寬"}

  class << self
    alias_method :kad_enh_sat_override6, :sat_override unless method_defined?(:kad_enh_sat_override6)
    def sat_override(scene, mode, cha_chg_no)
      v = nil
      begin
        sid = @sat_sid
        if sid != nil and cha_chg_no == 0 and scene.instance_variable_get(:@attackcourse) == 0
          i = scene.instance_variable_get(:@chanum).to_i
          big = ($cha_bigsize_on.is_a?(Array) and $cha_bigsize_on[i] == true)
          rect = scene.instance_variable_get(:@charect)
          if !big and !rect.nil? and rect.width == 96 and rect.height == 96
            key = sat_chain_key(scene, sid)
            pat = scene.instance_variable_get(:@kad_cur_pat)
            if defined?(SAT_FRAME_RANGE) and SAT_FRAME_RANGE[key] != nil and SAT_FRAME_RANGE[key][pat] != nil
              f = scene.instance_variable_get(:@battle_anime_frame).to_i
              md0 = (mode == 1 ? 1 : 0); fr0 = rect.y / 96
              SAT_FRAME_RANGE[key][pat].each do |a, b, md, rw, tg|
                if f >= a and f < b and md == md0 and rw == fr0
                  v = tg
                  break
                end
              end
            end
            m = SAT_FRAME_MAPS[key]
            if m != nil and v == nil
              v = m[[pat, (mode == 1 ? 1 : 0), rect.y / 96]]
            end
          end
        end
      rescue StandardError
        v = nil
      end
      if v != nil
        return(v[0] == :S ? [1, nil, v[1]] : [0, nil, v[1]])
      end
      # 串接段落沒逐格指定時，沿用該段招式原本的替換設定
      k2 = nil
      begin
        k2 = sat_chain_key(scene, @sat_sid)
      rescue StandardError
        k2 = nil
      end
      if k2 != nil and k2 != @sat_sid
        keep = @sat_sid
        begin
          @sat_sid = k2
          return kad_enh_sat_override6(scene, mode, cha_chg_no)
        ensure
          @sat_sid = keep
        end
      end
      kad_enh_sat_override6(scene, mode, cha_chg_no)
    end

    # 全功率地獄閃光（撒旦）：第 1 段＝撒旦版復仇標槍、第 2 段＝撒旦版靈魂加農、第 3 段＝撒旦版地獄閃光
    def sat_chain_key(scene, sid)
      sid = SAT_SID_ALIAS[sid] || sid if defined?(SAT_SID_ALIAS)
      if sid == 41
        st = scene.instance_variable_get(:@kad_chain_stage)
        return [39, 36][st] || 41 if st.is_a?(Integer)   # 全功率魔貫光殺炮：第 1 段＝撒旦版激烈光彈、第 2 段＝撒旦版魔貫光殺炮
        return 41
      end
      return sid unless sid == 216
      st = scene.instance_variable_get(:@kad_chain_stage)
      if scene.instance_variable_get(:@kad_sat_chain) == true
        return [151, 152, 215][st] || 216 if st.is_a?(Integer)
        return 216
      end
      st == 2 ? 215 : 216
    end

    alias_method :kad_enh_chain_label6, :chain_label unless method_defined?(:kad_enh_chain_label6)
    def chain_label(scene, label)
      if label == 226 and scene.instance_variable_get(:@kad_chain) == nil
        sat = false
        begin
          sat = (sat_active_sid(scene) == 216)
        rescue StandardError
          sat = false
        end
        scene.instance_variable_set(:@kad_sat_chain, sat)
        if sat
          orig = CHAIN_ANIM[226]
          begin
            CHAIN_ANIM[226] = SAT_FULL_HELL_CHAIN
            return kad_enh_chain_label6(scene, label)
          ensure
            CHAIN_ANIM[226] = orig
          end
        end
      end
      kad_enh_chain_label6(scene, label)
    end
  end
end

# 記錄目前播放的演出段落（pattern 編號），供逐格替換判斷
class Scene_Db_Battle_Anime
  alias_method :kad_enh_anime_pattern_sat6, :anime_pattern unless method_defined?(:kad_enh_anime_pattern_sat6) or private_method_defined?(:kad_enh_anime_pattern_sat6)
  def anime_pattern(n, *args)
    @kad_cur_pat = n
    kad_enh_anime_pattern_sat6(n, *args)
  end
end

# 第十四次：撒旦出招時，凡最後顯示為特殊圖格4（S4）的，一律改用 S0
module KAD_ENH
  class << self
    alias_method :kad_enh_sat_override7, :sat_override unless method_defined?(:kad_enh_sat_override7)
    def sat_override(scene, mode, cha_chg_no)
      r = kad_enh_sat_override7(scene, mode, cha_chg_no)
      begin
        if r.is_a?(Array)
          return [1, nil, 0] if r[0] == 1 and r[1] == nil and r[2] == 4
          return r
        end
        return r unless @sat_sid != nil and cha_chg_no == 0 and mode == 1
        return r unless scene.instance_variable_get(:@attackcourse) == 0
        i = scene.instance_variable_get(:@chanum).to_i
        return r if $cha_bigsize_on.is_a?(Array) and $cha_bigsize_on[i] == true
        rect = scene.instance_variable_get(:@charect)
        return r if rect.nil? or rect.width != 96 or rect.height != 96
        return [1, nil, 2] if rect.y / 96 == 4   # 第三十一次：未指定的 S4 依整體對應改 S2
      rescue StandardError
      end
      r
    end
  end
end

# 第十五次：只要畫面上畫的是撒旦的特殊圖格4（只有頭的姿勢），不論招式／樣式／巨大與否，一律改畫格0
#           （已逐格指定的格照指定；指定的結果本身不會是 S4）
class Scene_Db_Battle_Anime
  alias_method :kad_enh_output_battle_anime_s4, :output_battle_anime unless method_defined?(:kad_enh_output_battle_anime_s4) or private_method_defined?(:kad_enh_output_battle_anime_s4)
  def output_battle_anime(n = 0, y = 0, cha_chg_no = 0)
    keep = nil
    begin
      who = (cha_chg_no == 0 ? ($partyc.is_a?(Array) ? $partyc[@chanum.to_i] : nil) : cha_chg_no)
      sp = KAD_ENH.swap_pic
      who = sp[who] if sp.is_a?(Hash) and sp[who] != nil
      if false and who == KAD_ENH::SATAN and n == 1 and @attackcourse == 0 and @charect != nil   # 第二十五次起改由貼圖層處理 and @charect.height > 0 and @charect.y / @charect.height == 4
        if KAD_ENH.sat_override(self, n, cha_chg_no) == nil
          keep = @charect
          @charect = Rect.new(@charect.x, 0, @charect.width, @charect.height)
          sig = [KAD_ENH.sat_sid, ($cha_set_action.is_a?(Array) ? $cha_set_action[@chanum.to_i] : nil), $btl_top_file_name, keep.width]
          @kad_s4_logged = [] if @kad_s4_logged == nil
          unless @kad_s4_logged.include?(sig)
            @kad_s4_logged.push(sig)
            KAD_ENH.log("撒旦S4改S0 招式=" + sig[0].inspect + " 動作=" + sig[1].inspect + " 樣式=" + sig[2].inspect + " 格寬=" + sig[3].inspect)
          end
        end
      end
    rescue StandardError
      keep = nil if keep == nil
    end
    begin
      kad_enh_output_battle_anime_s4(n, y, cha_chg_no)
    ensure
      @charect = keep unless keep.nil?
    end
  end
end

# 第十六次：直接在「貼圖」這一步攔截。只要來源是撒旦的必殺技人物圖（任何樣式／狀態／巨大），
#           且貼的是第 4 格（只有頭的姿勢），一律改貼第 0 格。
#           （招式演出裡有些段落不經過 output_battle_anime，自己指定格數貼圖，例如精神攻擊的飛行畫面）
module KAD_ENH
  SAT_SP_RE = /戦闘_必殺技_(サタン|撒旦)/
  # 撒旦必殺技圖：貼圖時一律換掉的怪姿勢格 => 改貼的格（第十七次加入 S3→S2，含先前指定成 S3 的格）
  SAT_SP_SWAP = {4 => 0, 3 => 2}
  class << self
    attr_accessor :s4_bypass
  end
end
class << Cache
  alias_method :kad_enh_picture_s4, :picture unless method_defined?(:kad_enh_picture_s4)
  def picture(filename)
    bmp = kad_enh_picture_s4(filename)
    begin
      if filename.is_a?(String) and filename =~ KAD_ENH::SAT_SP_RE and filename !~ /敵/
        bmp.instance_variable_set(:@kad_satan_sp, true)
      end
    rescue StandardError
    end
    bmp
  end
end
class Bitmap
  alias_method :kad_enh_blt_s4, :blt unless method_defined?(:kad_enh_blt_s4)
  def blt(x, y, src_bitmap, src_rect, *args)
    begin
      if src_bitmap.instance_variable_get(:@kad_satan_sp) == true and src_rect.is_a?(Rect) and src_rect.x == 0 and KAD_ENH.s4_bypass != true
        h = src_rect.height
        unit = (h >= 192 ? 192 : 96)
        to = KAD_ENH::SAT_SP_SWAP[src_rect.y / unit] if src_rect.y % unit == 0
        if to != nil and (h == 96 or h == 112 or h == 192)
          r = Rect.new(0, unit * to, src_rect.width, h)
          @kad_s4_note = {} unless @kad_s4_note.is_a?(Hash)
          unless @kad_s4_note[to]
            @kad_s4_note[to] = true
            KAD_ENH.log("撒旦S" + (src_rect.y / unit).to_s + "改S" + to.to_s + "（貼圖） 招式=" + KAD_ENH.sat_sid.inspect + " 樣式=" + $btl_top_file_name.inspect + " 格高=" + h.to_s) rescue nil
          end
          return kad_enh_blt_s4(x, y, src_bitmap, r, *args)
        end
      end
    rescue StandardError
    end
    kad_enh_blt_s4(x, y, src_bitmap, src_rect, *args)
  end
end

# 第二十次：撒旦必殺技中仍是其他角色的特寫，改用備用圖（直長構圖用全身、方形用上半身）
module KAD_ENH
  sat20 = {}
  ["Z3_必殺技_超元気玉(ゴクウ)", "Z3_必殺技_超元気玉(ゴクウ：ボロボロ)", "Z3_必殺技_超元気玉(ゴクウ：戦闘服)"].each { |k| sat20[k] = {19 => BIG6 + "超元氣彈"} }
  ["1", "2"].each do |a|
    ["悟空", "悟空_さらにボロボロ", "悟空_バトルスーツ", "悟空_ボロボロ"].each { |b| sat20["ZG_必殺技_超カメハメ波" + a + "(" + b + ")"] = {27 => BIG6 + "瞬移龜派"} }
  end
  sat20["DB3_ヤムチャ(Z3化)"] = {75 => BIG6 + "狼牙臉"}
  sat20["Z3_必殺技_カットイン_魔貫光殺砲(若者)"] = {145 => "加強版_撒旦_魔貫光殺炮切入"}
  sat20["Z2_必殺技_スピリッツキャノン(バーダック)スカウター有り"] = {152 => BIG6 + "靈魂加農", 216 => BIG6 + "靈魂加農"}
  sat20["Z3_必殺技_シャイニングソードアタック"] = {177 => BIG6 + "閃耀劍擊"}
  sat20["Z3_必殺技_シャイニングソードアタック(フリーザ付)"] = {177 => BIG6 + "閃耀劍擊"}
  sat20["ZG_必殺技_ヒートドームアタック_超トランクス(タンクトップ)"] = {178 => BIG6 + "烈弧攻擊"}
  sat20["ZG_必殺技_ヒートドームアタック_超トランクス(バトルスーツ)"] = {178 => BIG6 + "烈弧攻擊"}
  sat20["ZG_必殺技_ヒートドームアタック_超トランクス(剣なし・タンクトップ・長髪)"] = {178 => BIG6 + "烈弧攻擊282"}
  sat20.each do |k, v|
    old = SAT_BIGPIC[k]
    nv = (old.is_a?(Hash) ? old.dup : (old == nil ? {} : {:def => old}))
    v.each { |sd, n| nv[sd] = n }
    SAT_BIGPIC[k] = nv
  end
  # 閃耀劍擊（177）中段的烈焰攻擊特寫：比照烈焰攻擊（176）
  ["Z3_必殺技_バーニングアタック(トランクス)", "Z3_必殺技_バーニングアタック(超トランクス)",
   "Z3_必殺技_バーニングアタック(トランクス(剣持ち長髪))", "Z3_必殺技_バーニングアタック(超トランクス(剣持ち長髪))"].each do |k|
    SAT_BIGPIC[k][177] = SAT_BIGPIC[k][176] if SAT_BIGPIC[k].is_a?(Hash)
  end
end

#==============================================================================
# ■ 第二十一次：撒旦用「學會的招式」也能發動原角色的組合技（解除角色限制）
#   以原版組合技表為底：成員中只要有人用的招式撒旦也會（學會的招式），就新增一列
#   「該成員換成撒旦、招式不變」的組合技列。不受 SATAN_COMBO_DEP（演出寫死角色圖）限制。
#   熟練度需求歸 0，卡片星數需求與被替換成員相同；演出時撒旦暫代被替換成員（沿用既有機制）。
#==============================================================================
module KAD_ENH
  def self.add_satan_learned_combos
    return unless $scombo_no.is_a?(Array) and $scombo_cha.is_a?(Array) and $scombo_count.is_a?(Integer)
    @satan_combo_rows = {} unless @satan_combo_rows.is_a?(Hash)
    gain = satan_gain_ids
    return if gain == nil or gain.empty?
    n0 = $scombo_count
    seen = {}
    for x in 0..n0
      mem = $scombo_cha[x]; tec = $scombo_flag_tec[x]
      next if mem == nil or tec == nil
      mem = arr(mem).map { |v| v.to_i }; tec = arr(tec).map { |v| v.to_i }
      next if mem.size != tec.size
      seen[[$scombo_no[x].to_i, mem.zip(tec).sort.inspect]] = true
    end
    added = 0
    combos = {}
    # 同名招式視為同一招（例：撒旦學的是悟飯的魔光炮，也能頂替比克的魔光炮）
    byname = {}
    gain.each do |g|
      sk = $data_skills[g]
      next if sk == nil
      nmk = sk.name.to_s
      byname[nmk] = g if byname[nmk] == nil or $data_skills[byname[nmk]].base_damage.to_i < sk.base_damage.to_i
    end
    for x in 0..n0
      no = $scombo_no[x].to_i
      mem = arr($scombo_cha[x]).map { |v| v.to_i }
      tec0 = arr($scombo_flag_tec[x]).map { |v| v.to_i }
      next if mem.size != tec0.size or mem.include?(SATAN) or mem.size < 2
      for p in 0...mem.size
        tec = tec0.dup
        unless gain.include?(tec[p])
          sk = $data_skills[tec[p]]
          eq = (sk == nil ? nil : byname[sk.name.to_s])
          next if eq == nil
          tec[p] = eq
        end
        nm = mem.dup; nm[p] = SATAN
        sig = [no, nm.zip(tec).sort.inspect]   # 比照原版：不同組合技可共用同一組成員＋招式
        next if seen[sig]
        seen[sig] = true
        lv = arr($scombo_skill_level_num[x]).map { |v| v.to_i }; lv[p] = 0 if lv.size > p
        $scombo_count += 1
        i = $scombo_count
        $scombo_no[i] = no
        $scombo_get_flag[i] = $scombo_get_flag[x]
        $scombo_new_flag[i] = $scombo_new_flag[x]
        $scombo_cha_count[i] = $scombo_cha_count[x]
        $scombo_cha[i] = nm
        $scombo_flag_tec[i] = tec.dup
        $scombo_skill_level_num[i] = lv
        $scombo_card_attack_num[i] = arr($scombo_card_attack_num[x]).map { |v| v.to_i }
        $scombo_card_gard_num[i] = arr($scombo_card_gard_num[x]).map { |v| v.to_i }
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
        @satan_combo_rows[[no, nm]] = mem[p] unless @satan_combo_rows.has_key?([no, nm])
        combos[no] = true
        added += 1
      end
    end
    # 連番：原版最後多一筆（＝原列數），之後附加的列也要「第 x 列＝x」，否則條件會讀到隔壁列
    $scombo_renban = (0..($scombo_count + 1)).to_a if $scombo_renban.is_a?(Array)
    log("撒旦學會招式組合技列已加入 " + added.to_s + " 列（" + combos.size.to_s + " 種組合技）") rescue nil
  rescue StandardError => e
    log("撒旦學會招式組合技列加入失敗 " + e.message.to_s) rescue nil
  end
end

module Share
  alias_method :kad_enh_set_scombo_satan21, :set_scombo unless method_defined?(:kad_enh_set_scombo_satan21) or private_method_defined?(:kad_enh_set_scombo_satan21)
  def set_scombo(*args)
    r = kad_enh_set_scombo_satan21(*args)
    KAD_ENH.add_satan_learned_combos
    r
  end
end

# 自訂組合技排序（變數358＝1）時，排序表沒有的新列（撒旦列）暫時補在最後，避免被排除
class Scene_Db_Battle
  alias_method :kad_enh_get_tec_scombo21, :get_tec_scombo unless method_defined?(:kad_enh_get_tec_scombo21) or private_method_defined?(:kad_enh_get_tec_scombo21)
  def get_tec_scombo(*args)
    c = nil; keep = nil
    begin
      if $game_variables[358] == 1 and ($player_scombo_priority.is_a?(Array) or $player_scombo_priority.is_a?(Hash))
        c = $partyc[@@battle_cha_cursor_state]
        lst = $player_scombo_priority[c]
        if lst.is_a?(Array)
          extra = []
          for x in 0..$scombo_count
            m = $scombo_cha[x]
            next unless m.is_a?(Array) and m.include?(c) and m.include?(KAD_ENH::SATAN)
            extra.push(x) unless lst.include?(x)
          end
          if !extra.empty?
            keep = lst
            $player_scombo_priority[c] = lst + extra
          end
        end
      end
    rescue StandardError
      keep = nil
    end
    begin
      kad_enh_get_tec_scombo21(*args)
    ensure
      $player_scombo_priority[c] = keep if keep != nil
    end
  end
end

# 第二十三次：撒旦在隊伍中時，組合技只能在「成員本人」的回合發動／列出。
#   （撒旦與其他人會用同一招時，避免在撒旦回合發動不含撒旦的組合技，或在別人回合發動含撒旦的組合技）
class Scene_Db_Battle_Anime
  alias_method :kad_enh_chk_scombo_flag23, :chk_scombo_flag unless method_defined?(:kad_enh_chk_scombo_flag23) or private_method_defined?(:kad_enh_chk_scombo_flag23)
  def chk_scombo_flag(*args)
    begin
      if @attackcourse == 0 and $partyc.is_a?(Array) and $partyc.include?(KAD_ENH::SATAN) and @btl_ani_scombo_cha.is_a?(Array)
        return false unless @btl_ani_scombo_cha.include?($partyc[@chanum.to_i])
      end
    rescue StandardError
    end
    kad_enh_chk_scombo_flag23(*args)
  end
end
class Scene_Db_Battle
  alias_method :kad_enh_get_scombo_flag23, :get_scombo_flag unless method_defined?(:kad_enh_get_scombo_flag23) or private_method_defined?(:kad_enh_get_scombo_flag23)
  def get_scombo_flag(*args)
    begin
      if $partyc.is_a?(Array) and $partyc.include?(KAD_ENH::SATAN) and @btl_ani_scombo_cha.is_a?(Array)
        return 4 unless @btl_ani_scombo_cha.include?($partyc[@@battle_cha_cursor_state])
      end
    rescue StandardError
    end
    kad_enh_get_scombo_flag23(*args)
  end
end

#==============================================================================
# ■ 第二十四次：原角色組合技優先（撒旦列不得搶走原組合技的發動資格）
#   撒旦列判定時，若撒旦列裡的任一隊友，此刻還能參加某個原版組合技（不含撒旦；成員都在隊伍、未行動、正在用對應招式、卡片等條件都符合），
#   撒旦列就讓位（不成立），讓原組合技在成員自己的回合發動；撒旦這回合照常單獨出招。
#==============================================================================
module KAD_ENH
  SATAN_COMBO_YIELD = true   # true：撒旦列讓位給原版組合技
  def self.scombo_rows_by_no
    if @scombo_by_no == nil or @scombo_by_no_n != $scombo_count
      h = {}
      for x in 0..$scombo_count
        (h[$scombo_no[x].to_i] ||= []).push(x)
      end
      @scombo_by_no = h
      @scombo_by_no_n = $scombo_count
    end
    @scombo_by_no
  end

  # 撒旦列對應的原版列（撒旦的位置換成隊伍中其他角色、其餘成員相同）
  def self.satan_row_originals(no, mem)
    p = mem.index(SATAN)
    return [] if p == nil
    out = []
    (scombo_rows_by_no[no.to_i] || []).each do |x|
      m2 = arr($scombo_cha[x]).map { |v| v.to_i }
      next if m2.size != mem.size or m2.include?(SATAN)
      ok = true
      mem.each_index { |i| next if i == p; ok = false if m2[i] != mem[i] }
      out.push(x) if ok
    end
    out
  end
end

class Scene_Db_Battle_Anime
  alias_method :kad_enh_chk_scombo_flag24, :chk_scombo_flag unless method_defined?(:kad_enh_chk_scombo_flag24) or private_method_defined?(:kad_enh_chk_scombo_flag24)
  def chk_scombo_flag(*args)
    r = kad_enh_chk_scombo_flag24(*args)
    return r unless r == true
    begin
      mem = @btl_ani_scombo_cha
      if KAD_ENH::SATAN_COMBO_YIELD and @attackcourse == 0 and mem.is_a?(Array) and mem.include?(KAD_ENH::SATAN)
        keys = [:@btl_ani_scombo_cha_count, :@btl_ani_scombo_cha, :@btl_ani_scombo_flag_tec, :@btl_ani_scombo_skill_level_num,
                :@btl_ani_scombo_card_attack_num, :@btl_ani_scombo_card_gard_num, :@btl_ani_scombo_chk_flag_oozaru_put, :@btl_ani_scombo_tec_no]
        saved = keys.map { |k| instance_variable_get(k) }
        begin
          partners = mem.map { |v| v.to_i } - [KAD_ENH::SATAN]
          sa = args[0]
          for x in 0..$scombo_count
            m2 = $scombo_cha[x]
            next unless m2.is_a?(Array) and !m2.include?(KAD_ENH::SATAN) and m2.size >= 2
            m2 = m2.map { |v| v.to_i }
            next unless (m2 & partners).size > 0
            next unless m2.all? { |c| $partyc.include?(c) }
            @btl_ani_scombo_cha_count = $scombo_cha_count[x]
            @btl_ani_scombo_cha = m2
            @btl_ani_scombo_flag_tec = KAD_ENH.arr($scombo_flag_tec[x]).map { |v| v.to_i }
            @btl_ani_scombo_skill_level_num = KAD_ENH.arr($scombo_skill_level_num[x]).map { |v| v.to_i }
            @btl_ani_scombo_card_attack_num = KAD_ENH.arr($scombo_card_attack_num[x]).map { |v| v.to_i }
            @btl_ani_scombo_card_gard_num = KAD_ENH.arr($scombo_card_gard_num[x]).map { |v| v.to_i }
            @btl_ani_scombo_chk_flag_oozaru_put = $scombo_chk_flag_oozaru_put[x]
            @btl_ani_scombo_tec_no = ($scombo_renban.is_a?(Array) ? $scombo_renban[x] : x)
            # 原版組合技（不含撒旦）此刻也成立，且用到撒旦列的隊友 → 撒旦列讓位
            if kad_enh_chk_scombo_flag23(sa, false) == true or kad_enh_chk_scombo_flag23(sa, true) == true
              r = false
              break
            end
          end
        ensure
          keys.each_with_index { |k, i| instance_variable_set(k, saved[i]) }
        end
      end
    rescue StandardError
    end
    r
  end
end

# 自訂組合技排序（變數358＝1）時，戰鬥中判定也把排序表沒有的撒旦列暫時補在最後
class Scene_Db_Battle_Anime
  alias_method :kad_enh_chk_scombo_flag_num24, :chk_scombo_flag_num unless method_defined?(:kad_enh_chk_scombo_flag_num24) or private_method_defined?(:kad_enh_chk_scombo_flag_num24)
  def chk_scombo_flag_num(*args)
    c = nil; keep = nil
    begin
      if $game_variables[358] == 1 and ($player_scombo_priority.is_a?(Array) or $player_scombo_priority.is_a?(Hash))
        c = $partyc[@chanum]
        lst = $player_scombo_priority[c]
        if lst.is_a?(Array)
          extra = []
          for x in 0..$scombo_count
            m = $scombo_cha[x]
            next unless m.is_a?(Array) and m.include?(c) and m.include?(KAD_ENH::SATAN)
            extra.push(x) unless lst.include?(x)
          end
          if !extra.empty?
            keep = lst
            $player_scombo_priority[c] = lst + extra
          end
        end
      end
    rescue StandardError
      keep = nil
    end
    begin
      kad_enh_chk_scombo_flag_num24(*args)
    ensure
      $player_scombo_priority[c] = keep if keep != nil
    end
  end
end

#==============================================================================
# ■ 第二十五次：撒旦演出改在「貼圖」這一步統一替換（一般／超人／大超人、大圖格、各種演出路徑都生效）
#   順序：逐格查表 → 招式個別的顯示替換 → 一般狀態橘色小人格改用同姿勢撒旦版 → （內層）S4→S0、S3→S2
#==============================================================================
module KAD_ENH
  SAT_SID_ALIAS = {145 => 36}   # 魔貫光殺炮（年輕人版）比照撒旦版魔貫光殺炮
  # 第二十五次的逐格設定（覆蓋同鍵）
  { 107 => {[2207, 1, 5] => [:S, 0]},
    104 => {[1204, 1, 5] => [:S, 0]},
    124 => {[1224, 1, 5] => [:S, 1]},
    228 => {[1328, 1, 5] => [:S, 1]},
    198 => {[2298, 1, 10] => [:S, 1]},
    39  => {[2139, 1, 13] => [:N, 8], [2139, 1, 14] => [:N, 8]},
    229 => {[31, 0, 5] => [:S, 1], [31, 0, 0] => [:S, 1], [2329, 1, 6] => [:S, 1]},
    291 => {[1249, 1, 5] => [:S, 1]} }.each do |sid, h|
    SAT_FRAME_MAPS[sid] = (SAT_FRAME_MAPS[sid] || {}).merge(h)
  end
  # 招式個別：最後顯示為某格時再換（[圖種, 格] => [:S/:N, 格]）
  SAT_DISP_SWAP = {104 => {[1, 5] => [:S, 0]}, 107 => {[1, 5] => [:S, 0]},
                   124 => {[1, 5] => [:S, 1]}, 228 => {[1, 5] => [:S, 1]}}
  SAT_DISP_ALL = {230 => [:S, 0]}   # 魔封波：撒旦人物圖一律 S0（魔封波大圖不受影響）
  # 放大：[演出, 圖種, 格] => 放大圖名（後面接狀態字尾），只用在一般尺寸圖格
  SAT_ENLARGE = {178 => {[2278, 1, 13] => "加強版_撒旦S11放大"}}
  # 一般狀態圖檔中原本是橘色小人的格 → 改用大超人（無光圈）圖的同一格
  SAT_ORANGE_S = [13, 14, 15, 16, 18]
  SAT_ORANGE_N = [12, 13, 14, 15, 18]
  SAT_SHEET_RE = /\A(?:Z3_|加強版_)戦闘_(必殺技_)?(?:サタン|撒旦)(\(超人\)|\(巨大\)|\(銀河\))?(96×96)?\z/

  def self.sat_stage_sfx(st)
    st == 1 ? "(超人)" : (st == 2 ? "(銀河)" : "")
  end

  def self.sat_sheet_name(special, st, big)
    "加強版_戦闘_" + (special ? "必殺技_" : "") + "サタン" + sat_stage_sfx(st) + (big ? "96×96" : "")
  end

  # 逐格查表（不檢查圖格尺寸；回傳 [:S/:N, 格] 或 nil）
  def self.sat_lookup(scene, mode, fr)
    sid = @sat_sid
    return nil if sid == nil or scene == nil
    return nil unless scene.instance_variable_get(:@attackcourse) == 0
    key = sat_chain_key(scene, sid)
    pat = scene.instance_variable_get(:@kad_cur_pat)
    if defined?(SAT_FRAME_RANGE) and SAT_FRAME_RANGE[key] != nil and SAT_FRAME_RANGE[key][pat] != nil
      f = scene.instance_variable_get(:@battle_anime_frame).to_i
      SAT_FRAME_RANGE[key][pat].each do |a, b, md, rw, tg|
        return tg if f >= a and f < b and md == mode and rw == fr
      end
    end
    m = SAT_FRAME_MAPS[key]
    v = (m == nil ? nil : m[[pat, (mode == 1 ? 1 : 0), fr]])
    if v == nil
      v = SAT_SKILL_MAPS[key][fr] if SAT_SKILL_MAPS[key] != nil
      g = SAT_GROUP[key]
      v = SAT_MAPS[g][fr] if v == nil and g != nil and SAT_MAPS[g] != nil
      lim = (SAT_CHAIN_ONLY[key] == nil ? nil : SAT_CHAIN_ONLY[key][fr])
      v = nil if lim != nil and scene.instance_variable_get(:@kad_chain_stage) != lim
    end
    return nil if v == nil or !(v[0] == :S or v[0] == :N) or !v[1].is_a?(Integer)
    v
  rescue StandardError
    nil
  end
end

class << Cache
  alias_method :kad_enh_picture_s25, :picture unless method_defined?(:kad_enh_picture_s25)
  def picture(filename)
    bmp = kad_enh_picture_s25(filename)
    begin
      if filename.is_a?(String) and filename =~ KAD_ENH::SAT_SHEET_RE
        st = ($2 == "(超人)" ? 1 : (($2 == "(巨大)" or $2 == "(銀河)") ? 2 : 0))
        bmp.instance_variable_set(:@kad_sat_info, [$1 != nil, st, $3 != nil])
      end
    rescue StandardError
    end
    bmp
  end
end

class Bitmap
  alias_method :kad_enh_blt_s25, :blt unless method_defined?(:kad_enh_blt_s25)
  def blt(x, y, src_bitmap, src_rect, *args)
    begin
      info = src_bitmap.instance_variable_get(:@kad_sat_info)
      if info.is_a?(Array) and src_rect.is_a?(Rect) and src_rect.x == 0
        big = info[2]
        unit = (big ? 192 : 96)
        h = src_rect.height
        if src_rect.y % unit == 0 and (big ? h == 192 : (h == 96 or h == 112))
          special = info[0]; st = info[1]
          row0 = src_rect.y / unit; row = row0; sp = special
          sid = KAD_ENH.sat_sid
          sc = KAD_ENH.cur_scene
          key = nil
          expl = false
          if sid != nil and sc != nil and sc.instance_variable_get(:@attackcourse) == 0
            key = KAD_ENH.sat_chain_key(sc, sid)
            forced = sc.instance_variable_get(:@kad_sat_force)
            expl = true if forced != nil
            if forced == nil
              en = KAD_ENH::SAT_ENLARGE[key]
              en = en[[sc.instance_variable_get(:@kad_cur_pat), (sp ? 1 : 0), row]] if en != nil
              if en != nil and !big
                nm = en + KAD_ENH.sat_stage_sfx(st)
                if KAD_ENH.satan_pic_ok?(nm)
                  return kad_enh_blt_s25(x - 48, y - 96, Cache.picture(nm), Rect.new(0, 0, 192, 192), *args)
                end
              end
              v = KAD_ENH.sat_lookup(sc, (sp ? 1 : 0), row)
              if v != nil
                sp = (v[0] == :S); row = v[1]
                expl = true
              end
            end
            ds = KAD_ENH::SAT_DISP_SWAP[key]
            d = (ds == nil ? nil : ds[[(sp ? 1 : 0), row]])
            d = KAD_ENH::SAT_DISP_ALL[key] if KAD_ENH::SAT_DISP_ALL[key] != nil
            if d != nil
              sp = (d[0] == :S); row = d[1]
              expl = true
            end
          end
          # 第三十六次：撒旦被敵人攻擊時的受擊姿勢（一般圖格 16／17）：有扣血＝N17，沒扣血＝N16（不套整體對應）
          dmgfix = false
          if !sp and (row == 16 or row == 17) and sc != nil and sc.instance_variable_get(:@attackcourse) == 1
            row = (sc.instance_variable_get(:@battledamage).to_i > 0 ? 17 : 16)
            dmgfix = true
          elsif !sp and row == 11 and sc != nil and sc.instance_variable_get(:@attackcourse) == 1
            # 被必殺技炸飛到遠方的「小人」（一般圖格 11，撒旦此格幾乎空白）→ 必殺技圖 S4（捲身姿勢）
            sp = true; row = 4
            dmgfix = true
          end
          # 第三十一次：未逐格指定的格，套用撒旦圖檔整體對應（取代 S4→S0、S3→S2、橘色改大超人）
          if !expl and !dmgfix
            rm = KAD_ENH::SAT_ROW_REMAP[[(sp ? 1 : 0), row]]
            if rm != nil
              sp = (rm[0] == 1); row = rm[1]
            end
          end
          # 第三十二次：一般狀態圖檔中的橘色小人格已直接換成撒旦圖，改畫一般圖（不再借用大超人圖）
          fixo = (expl and st == 0 and !big and (sp ? KAD_ENH::SAT_ORANGE_S.include?(row) : KAD_ENH::SAT_ORANGE_N.include?(row)))
          if sp != special or fixo or row != row0
            nm = KAD_ENH.sat_sheet_name(sp, st, big)
            if KAD_ENH.satan_pic_ok?(nm)
              if dmgfix and sp and row == 4
                # 第三十六次：這一格刻意要 S4，不讓「S4 一律改 S0」的貼圖替換改掉
                begin
                  KAD_ENH.s4_bypass = true
                  return kad_enh_blt_s25(x, y, Cache.picture(nm), Rect.new(0, row * unit, src_rect.width, h), *args)
                ensure
                  KAD_ENH.s4_bypass = false
                end
              end
              return kad_enh_blt_s25(x, y, Cache.picture(nm), Rect.new(0, row * unit, src_rect.width, h), *args)
            end
          end
        end
      end
    rescue StandardError
    end
    kad_enh_blt_s25(x, y, src_bitmap, src_rect, *args)
  end
end

# 魔貫光殺炮（年輕人版，145）：撒旦出招時改播撒旦版魔貫光殺炮（36）的演出；威力等數值不變
module KAD_ENH
  class << self
    alias_method :kad_enh_chain_label25, :chain_label unless method_defined?(:kad_enh_chain_label25)
    def chain_label(scene, label)
      if label == 155
        begin
          return kad_enh_chain_label25(scene, 46) if sat_active_sid(scene) == 145
        rescue StandardError
        end
      end
      kad_enh_chain_label25(scene, label)
    end
  end

  # 寫死大圖：改用上傳的撒旦正面全身圖（等比例縮放置中）
  FULL25 = "加強版_撒旦全身_"
  sat25 = {}
  ["悟空", "悟空_ボロボロ", "悟空_さらにボロボロ", "悟空_バトルスーツ"].each { |b| sat25["Z3_必殺技_超カメハメ波(" + b + ")"] = {26 => FULL25 + "超龜派悟空"} }
  sat25["FC風_GBZ1 戦闘_ピッコロ_爆裂波"] = {32 => FULL25 + "爆裂波A"}
  sat25["FC風_GBZ1 戦闘_ピッコロ_爆裂波2"] = {32 => FULL25 + "爆裂波B"}
  sat25["Z3_必殺技_激烈光弾(ピッコロ)"] = {39 => FULL25 + "激烈光彈"}
  ["ZG_必殺技_激烈魔閃光1(悟飯)", "ZG_必殺技_激烈魔閃光1(悟飯)_赤道着", "ZG_必殺技_激烈魔閃光2(悟飯)", "ZG_必殺技_激烈魔閃光2(悟飯)_赤道着"].each { |k| sat25[k] = {53 => FULL25 + "激烈魔閃光"} }
  ["Z3_必殺技_親子カメハメ波(ゴハンのみ)", "Z3_必殺技_親子カメハメ波(ゴハンのみ)_赤道着"].each { |k| sat25[k] = {54 => FULL25 + "親子龜派"} }
  sat25["Z3_必殺技_気円烈斬(クリリン)"] = {65 => FULL25 + "氣圓烈斬"}
  sat25["Z3_必殺技_繰気弾(ヤムチャ)"] = {73 => FULL25 + "操氣彈"}
  sat25["FC風_ZSSD_必殺技_繰気弾(ヤムチャ)2"] = {74 => FULL25 + "操氣彈2"}
  sat25["Z3_必殺技_超能力(チャオズ)"] = {94 => FULL25 + "念力"}
  sat25["Z3_必殺技_ヘルズフラッシュ(16号)"] = {215 => FULL25 + "十六號", 216 => FULL25 + "十六號"}
  sat25["DB3_亀仙人カメハメは"] = {229 => FULL25 + "MAX龜派"}
  ["Z3_必殺技_超カメハメ波(未来悟飯)", "Z3_必殺技_超カメハメ波(未来悟飯超)"].each { |k| sat25[k] = {241 => FULL25 + "超龜派未來悟飯"} }
  # 界王拳：火焰光圈中的悟空 → 撒旦（依狀態）
  ["Z3_戦闘_必殺技_界王拳", "Z3_戦闘_必殺技_界王拳(超悟空)"].each { |k| sat25[k] = {6 => {0 => "加強版_撒旦界王拳", 1 => "加強版_撒旦界王拳(超人)", 2 => "加強版_撒旦界王拳(銀河)"}} }
  sat25.each do |k, v|
    old = SAT_BIGPIC[k]
    nv = (old.is_a?(Hash) ? old.dup : (old == nil ? {} : {:def => old}))
    v.each { |sd, n| nv[sd] = n }
    SAT_BIGPIC[k] = nv
  end
end

#==============================================================================
# ■ 第二十六次：撒旦招式在任何章節都播「Z3 版」演出（撒旦的所有替換都做在 Z3 版上；
#   Z1／Z2／ZG 章節原本會改播該章節的原角色演出與圖）；
#   復仇標槍的「巴達克衝刺圖」、界王拳綠色衝刺圖改為撒旦版
#==============================================================================
module KAD_ENH
  class << self
    alias_method :kad_enh_anim_progress26, :anim_progress unless method_defined?(:kad_enh_anim_progress26)
    def anim_progress(p, label)
      begin
        sc = cur_scene
        if sc != nil and @sat_sid != nil and sc.instance_variable_get(:@attackcourse) == 0 and
           sc.instance_variable_get(:@scombo_flag) != true and ANIM_LABELS[2][label]
          return 2
        end
      rescue StandardError
      end
      kad_enh_anim_progress26(p, label)
    end
  end

  sat26 = {}
  ["Z3_戦闘_必殺技_ファイナルリベンジャー", "Z3_戦闘_必殺技_ファイナルリベンジャー_超"].each do |k|
    sat26[k] = {151 => {0 => "加強版_撒旦復仇標槍", 1 => "加強版_撒旦復仇標槍(超人)", 2 => "加強版_撒旦復仇標槍(銀河)"}}
  end
  sat26["Z3_戦闘_必殺技_スピードアタック"] = {6 => {0 => "加強版_撒旦界王拳綠", 1 => "加強版_撒旦界王拳綠(超人)", 2 => "加強版_撒旦界王拳綠(銀河)"}}
  sat26.each do |k, v|
    old = SAT_BIGPIC[k]
    nv = (old.is_a?(Hash) ? old.dup : (old == nil ? {} : {:def => old}))
    v.each { |sd, n| nv[sd] = n }
    SAT_BIGPIC[k] = nv
  end
end


#==============================================================================
# ■ 第二十七次：有撒旦的組合技，比照撒旦必殺技的標準處理「撒旦所在位置」的圖
#   ・有撒旦的組合技一律播 Z3 版演出
#   ・被撒旦替換的那位隊員，其戰鬥圖／特寫／切入條／小人圖改為撒旦版
#     （直條特寫→全身、方框→上半身、切入條→眼部特寫、合體圖→撒旦全身＋隊友單人圖並排；
#       已有撒旦必殺技用圖的，沿用同一張）
#   ・其他隊員的圖不動
#==============================================================================
module KAD_ENH
  SAT_COMBO_GRP = {3 => "goku", 14 => "goku", 5 => "gohan", 18 => "gohan", 16 => "bardock", 32 => "bardock",
                   12 => "vegeta", 19 => "vegeta", 4 => "piccolo", 6 => "krillin", 7 => "yamcha", 8 => "tien",
                   9 => "chiao", 10 => "chichi", 15 => "nail", 21 => "c18", 22 => "c17", 23 => "c16",
                   24 => "roshi", 25 => "fgohan", 26 => "fgohan"}
  SAT_COMBO_PIC = {
    "DB3_ヤムチャ(Z3化)" => {"yamcha" => "加強版_撒旦備用_狼牙臉"},
    "DB3_亀仙人カメハメは" => {"roshi" => "加強版_撒旦組合_001"},
    "FC風_GBZ1 戦闘_ゴクウ_カメハメは" => {"goku" => "加強版_撒旦組合_002"},
    "FC風_GBZ1 戦闘_ベジータ_ギャリック砲" => {"vegeta" => "加強版_撒旦組合_003"},
    "FC風_GBZ2 超元気弾発動" => {"goku" => "加強版_撒旦組合_004"},
    "FC風_GBZ2 超元気弾発動(ゴクウ：ボロボロ)" => {"goku" => "加強版_撒旦組合_005"},
    "FC風_GBZ2 超元気弾発動(悟空_バトルスーツ)" => {"goku" => "加強版_撒旦組合_006"},
    "FC風_ZSSD_必殺技_繰気弾(ヤムチャ)2" => {"yamcha" => "加強版_撒旦全身_操氣彈2"},
    "Z3_必殺技_18号エネルギーウェイブ" => {"c18" => "加強版_撒旦備用_十八號"},
    "Z3_必殺技_18号エネルギーウェイブ(着替)" => {"c18" => "加強版_撒旦備用_十八號"},
    "Z3_必殺技_どどん波(チャオズ1)" => {"chiao" => "加強版_撒旦特寫_洞洞波"},
    "Z3_必殺技_アンドロイドストライク(17号)" => {"c17" => "加強版_撒旦組合_011"},
    "Z3_必殺技_アンドロイドストライク(18号 着せ替え)" => {"c18" => "加強版_撒旦組合_012"},
    "Z3_必殺技_アンドロイドストライク(18号)" => {"c18" => "加強版_撒旦組合_013"},
    "Z3_必殺技_カットイン_魔貫光殺砲(ピッコロ)" => {"piccolo" => "加強版_撒旦組合_014"},
    "Z3_必殺技_カットイン_魔貫光殺砲(未来ゴハン)" => {"fgohan" => "加強版_撒旦組合_015"},
    "Z3_必殺技_カットイン_魔貫光殺砲(未来超ゴハン)" => {"fgohan" => "加強版_撒旦組合_016"},
    "Z3_必殺技_カットイン_魔貫光殺砲(若者)" => {"nail" => "加強版_撒旦組合_017"},
    "Z3_必殺技_スピリッツキャノン(バーダック超)" => {"bardock" => "加強版_撒旦備用_超級復仇標槍"},
    "Z3_必殺技_スピリッツキャノン(バーダック超)スカウター有り" => {"bardock" => "加強版_撒旦備用_超級復仇標槍偵察器"},
    "Z3_必殺技_ヘルズフラッシュ(16号)" => {"c16" => "加強版_撒旦全身_十六號"},
    "Z3_必殺技_新気功砲(テンシンハン・服あり)" => {"tien" => "加強版_撒旦備用_全身新氣功炮服"},
    "Z3_必殺技_気円烈斬(クリリン)" => {"krillin" => "加強版_撒旦全身_氣圓烈斬"},
    "Z3_必殺技_激烈光弾(ピッコロ)" => {"piccolo" => "加強版_撒旦全身_激烈光彈"},
    "Z3_必殺技_芭蕉扇(チチ)" => {"chichi" => "加強版_撒旦備用_芭蕉扇"},
    "Z3_必殺技_親子カメハメ波" => {"gohan" => "加強版_撒旦組合_025", "goku" => "加強版_撒旦組合_026"},
    "Z3_必殺技_親子カメハメ波(ゴハンのみ)" => {"gohan" => "加強版_撒旦全身_親子龜派"},
    "Z3_必殺技_親子カメハメ波(ゴハンのみ)_赤道着" => {"gohan" => "加強版_撒旦全身_親子龜派"},
    "Z3_必殺技_親子カメハメ波_悟空さらにボロ、悟飯赤" => {"gohan" => "加強版_撒旦組合_029", "goku" => "加強版_撒旦組合_030"},
    "Z3_必殺技_親子カメハメ波_悟空さらにボロ、悟飯通常" => {"gohan" => "加強版_撒旦組合_031", "goku" => "加強版_撒旦組合_032"},
    "Z3_必殺技_親子カメハメ波_悟空バトル、悟飯赤" => {"gohan" => "加強版_撒旦組合_033", "goku" => "加強版_撒旦組合_034"},
    "Z3_必殺技_親子カメハメ波_悟空バトル、悟飯通常" => {"gohan" => "加強版_撒旦組合_035", "goku" => "加強版_撒旦組合_036"},
    "Z3_必殺技_親子カメハメ波_悟空ボロ、悟飯赤" => {"gohan" => "加強版_撒旦組合_037", "goku" => "加強版_撒旦組合_038"},
    "Z3_必殺技_親子カメハメ波_悟空ボロ、悟飯通常" => {"gohan" => "加強版_撒旦組合_039", "goku" => "加強版_撒旦組合_040"},
    "Z3_必殺技_親子カメハメ波_悟空通常、バーダック" => {"bardock" => "加強版_撒旦組合_041", "goku" => "加強版_撒旦組合_042"},
    "Z3_必殺技_親子カメハメ波_悟空通常、悟飯赤" => {"gohan" => "加強版_撒旦組合_043", "goku" => "加強版_撒旦組合_044"},
    "Z3_必殺技_超元気玉(ゴクウ)" => {"goku" => "加強版_撒旦備用_超元氣彈"},
    "Z3_必殺技_超元気玉(ゴクウ：さらにボロボロ)" => {"goku" => "加強版_撒旦組合_046"},
    "Z3_必殺技_超元気玉(ゴクウ：ボロボロ)" => {"goku" => "加強版_撒旦備用_超元氣彈"},
    "Z3_必殺技_超元気玉(ゴクウ：戦闘服)" => {"goku" => "加強版_撒旦備用_超元氣彈"},
    "Z3_必殺技_超元気玉(超ゴクウ)" => {"goku" => "加強版_撒旦組合_049"},
    "Z3_必殺技_超元気玉(超ゴクウ：さらにボロボロ)" => {"goku" => "加強版_撒旦組合_050"},
    "Z3_必殺技_超元気玉(超ゴクウ：ボロボロ)" => {"goku" => "加強版_撒旦組合_051"},
    "Z3_必殺技_超元気玉(超ゴクウ：戦闘服)" => {"goku" => "加強版_撒旦組合_052"},
    "Z3_必殺技_電撃地獄玉(17号)" => {"c17" => "加強版_撒旦組合_053"},
    "Z3_戦闘_16号" => {"c16" => :sheet_n},
    "Z3_戦闘_17号" => {"c17" => :sheet_n},
    "Z3_戦闘_18号" => {"c18" => :sheet_n},
    "Z3_戦闘_かめせんにん" => {"roshi" => :sheet_n},
    "Z3_戦闘_わかもの" => {"nail" => :sheet_n},
    "Z3_戦闘_クリリン" => {"krillin" => :sheet_n},
    "Z3_戦闘_ゴクウ" => {"goku" => :sheet_n},
    "Z3_戦闘_ゴクウ(超)" => {"goku" => :sheet_n},
    "Z3_戦闘_ゴクウ(超)元気玉吸収" => {"goku" => :sheet_n},
    "Z3_戦闘_ゴハン" => {"gohan" => :sheet_n},
    "Z3_戦闘_ゴハン(未来)" => {"fgohan" => :sheet_n},
    "Z3_戦闘_ゴハン(未来超)" => {"fgohan" => :sheet_n},
    "Z3_戦闘_チチ" => {"chichi" => :sheet_n},
    "Z3_戦闘_チャオズ" => {"chiao" => :sheet_n},
    "Z3_戦闘_テンシンハン" => {"tien" => :sheet_n},
    "Z3_戦闘_トランクス" => {"trunks" => :sheet_n},
    "Z3_戦闘_トランクス(超)" => {"trunks" => :sheet_n},
    "Z3_戦闘_バーダック" => {"bardock" => :sheet_n},
    "Z3_戦闘_バーダック(超)" => {"bardock" => :sheet_n},
    "Z3_戦闘_ピッコロ" => {"piccolo" => :sheet_n},
    "Z3_戦闘_ベジータ" => {"vegeta" => :sheet_n},
    "Z3_戦闘_ベジータ(超)" => {"vegeta" => :sheet_n},
    "Z3_戦闘_ヤムチャ" => {"yamcha" => :sheet_n},
    "Z3_戦闘_必殺技_16号" => {"c16" => :sheet_s},
    "Z3_戦闘_必殺技_17号" => {"c17" => :sheet_s},
    "Z3_戦闘_必殺技_18号" => {"c18" => :sheet_s},
    "Z3_戦闘_必殺技_かめせんにん" => {"roshi" => :sheet_s},
    "Z3_戦闘_必殺技_わかもの" => {"nail" => :sheet_s},
    "Z3_戦闘_必殺技_クリリン" => {"krillin" => :sheet_s},
    "Z3_戦闘_必殺技_ゴクウ" => {"goku" => :sheet_s},
    "Z3_戦闘_必殺技_ゴクウ(超)" => {"goku" => :sheet_s},
    "Z3_戦闘_必殺技_ゴクウ(超)元気玉吸収" => {"goku" => :sheet_s},
    "Z3_戦闘_必殺技_ゴハン" => {"gohan" => :sheet_s},
    "Z3_戦闘_必殺技_ゴハン(未来)" => {"fgohan" => :sheet_s},
    "Z3_戦闘_必殺技_ゴハン(未来超)" => {"fgohan" => :sheet_s},
    "Z3_戦闘_必殺技_チチ" => {"chichi" => :sheet_s},
    "Z3_戦闘_必殺技_チャオズ" => {"chiao" => :sheet_s},
    "Z3_戦闘_必殺技_テンシンハン" => {"tien" => :sheet_s},
    "Z3_戦闘_必殺技_トランクス" => {"trunks" => :sheet_s},
    "Z3_戦闘_必殺技_トランクス(超)" => {"trunks" => :sheet_s},
    "Z3_戦闘_必殺技_バーダック" => {"bardock" => :sheet_s},
    "Z3_戦闘_必殺技_バーダック(超)" => {"bardock" => :sheet_s},
    "Z3_戦闘_必殺技_ピッコロ" => {"piccolo" => :sheet_s},
    "Z3_戦闘_必殺技_ベジータ" => {"vegeta" => :sheet_s},
    "Z3_戦闘_必殺技_ベジータ(超)" => {"vegeta" => :sheet_s},
    "Z3_戦闘_必殺技_ヤムチャ" => {"yamcha" => :sheet_s},
    "Z3_戦闘_必殺技_界王拳" => {"goku" => {0 => "加強版_撒旦界王拳", 1 => "加強版_撒旦界王拳(超人)", 2 => "加強版_撒旦界王拳(銀河)"}},
    "Z3_戦闘_必殺技_界王拳(超悟空)" => {"goku" => {0 => "加強版_撒旦界王拳", 1 => "加強版_撒旦界王拳(超人)", 2 => "加強版_撒旦界王拳(銀河)"}},
    "ZG_必殺技_ファイナルフラッシュ(溜め)_ベジータ" => {"vegeta" => "加強版_撒旦備用_FF公仔頭"},
    "ZG_必殺技_ファイナルフラッシュ(溜め)_ベジータ(気)" => {"vegeta" => "加強版_撒旦備用_FF眼部"},
    "ZG_必殺技_ファイナルフラッシュ(発動)_ベジータ" => {"vegeta" => "加強版_撒旦備用_FF發動"},
    "ZG_必殺技_激烈魔閃光1(悟飯)" => {"gohan" => "加強版_撒旦全身_激烈魔閃光"},
    "ZG_必殺技_激烈魔閃光1(悟飯)_赤道着" => {"gohan" => "加強版_撒旦全身_激烈魔閃光"},
    "ZG_必殺技_超カメハメ波1(悟空)" => {"goku" => "加強版_撒旦備用_瞬移龜派"},
    "ZG_必殺技_超カメハメ波1(悟空_さらにボロボロ)" => {"goku" => "加強版_撒旦備用_瞬移龜派"},
    "ZG_必殺技_超カメハメ波1(悟空_バトルスーツ)" => {"goku" => "加強版_撒旦備用_瞬移龜派"},
    "ZG_必殺技_超カメハメ波1(悟空_ボロボロ)" => {"goku" => "加強版_撒旦備用_瞬移龜派"},
    "ZG_必殺技_超カメハメ波2(悟空)" => {"goku" => "加強版_撒旦備用_瞬移龜派"},
    "ZG_必殺技_超カメハメ波2(悟空_さらにボロボロ)" => {"goku" => "加強版_撒旦備用_瞬移龜派"},
    "ZG_必殺技_超カメハメ波2(悟空_バトルスーツ)" => {"goku" => "加強版_撒旦備用_瞬移龜派"},
    "ZG_必殺技_超カメハメ波2(悟空_ボロボロ)" => {"goku" => "加強版_撒旦備用_瞬移龜派"},
    "ZG_戦闘_ゴハン(超)" => {"gohan" => :sheet_n},
    "ZG_戦闘_必殺技_ゴハン(超)" => {"gohan" => :sheet_s}
  }

  # 組合技中，此圖名若屬於被撒旦替換的隊員，回傳撒旦版圖名（否則 nil）
  def self.sat_combo_pic(filename)
    map = SAT_COMBO_PIC[filename]
    return nil if map == nil
    sc = cur_scene
    return nil if sc == nil
    m = satan_combo_member(sc)
    return nil if m == nil
    v = map[SAT_COMBO_GRP[m.to_i]]
    return nil if v == nil
    st = satan_stage
    v = sat_sheet_name(true, st, false) if v == :sheet_s
    v = sat_sheet_name(false, st, false) if v == :sheet_n
    v = (v[st] || v[0]) if v.is_a?(Hash)
    v.is_a?(String) ? v : nil
  rescue StandardError
    nil
  end

  class << self
    alias_method :kad_enh_anim_progress27, :anim_progress unless method_defined?(:kad_enh_anim_progress27)
    def anim_progress(p, label)
      begin
        sc = cur_scene
        if sc != nil and sc.instance_variable_get(:@scombo_flag) == true and ANIM_LABELS[2][label] and
           satan_combo_member(sc) != nil
          return 2
        end
      rescue StandardError
      end
      kad_enh_anim_progress27(p, label)
    end
  end
end

class << Cache
  alias_method :kad_enh_picture_s27, :picture unless method_defined?(:kad_enh_picture_s27)
  def picture(filename)
    begin
      if filename.is_a?(String) and KAD_ENH::SAT_COMBO_PIC.has_key?(filename)
        nm = KAD_ENH.sat_combo_pic(filename)
        if nm != nil and nm != filename and KAD_ENH.satan_pic_ok?(nm)
          return picture(nm)
        end
      end
    rescue StandardError
    end
    kad_enh_picture_s27(filename)
  end
end

class Bitmap
  # 撒旦戰鬥圖格數比部分角色少：超出範圍的格改取第 0 格，避免空白
  alias_method :kad_enh_blt_s27, :blt unless method_defined?(:kad_enh_blt_s27)
  def blt(x, y, src_bitmap, src_rect, *args)
    begin
      if src_rect.is_a?(Rect) and src_bitmap.instance_variable_get(:@kad_sat_info).is_a?(Array) and
         src_rect.y > 0 and src_rect.y + src_rect.height > src_bitmap.height
        return kad_enh_blt_s27(x, y, src_bitmap, Rect.new(src_rect.x, 0, src_rect.width, src_rect.height), *args)
      end
    rescue StandardError
    end
    kad_enh_blt_s27(x, y, src_bitmap, src_rect, *args)
  end
end

#==============================================================================
# ■ 第二十八次：組合技發動判定改為「人數多的優先」（我方，所有角色適用）
#   同一時刻有多個組合技成立時：
#   1. 人數多的優先；成立的組合技若有任一成員能參加「人數更多」的組合技，它就讓位
#      （人數相同時，原版組合技優先於撒旦版）。
#   2. 人數相同時照原本順序（表順序，或玩家自訂的優先順序）。
#   3. 成員與招式完全相同、但屬於不同組合技的（例如 747／771、820／826），每次發動輪流。
#   取代第二十四次的「撒旦列一律讓位」。敵方組合技不變。出錯時改走原本判定。
#==============================================================================
module KAD_ENH
  COMBO_BIG_FIRST = true
  remove_const(:SATAN_COMBO_YIELD) if const_defined?(:SATAN_COMBO_YIELD)
  SATAN_COMBO_YIELD = false
  @combo_rot = {}
  class << self
    attr_accessor :combo_rot
  end

  def self.combo_size(x)
    arr($scombo_cha[x]).size
  end

  def self.combo_satan_row?(x)
    arr($scombo_cha[x]).map { |v| v.to_i }.include?(SATAN)
  end

  # 成員＋招式的簽名（不分順序）
  def self.combo_sig(x)
    m = arr($scombo_cha[x]); t = arr($scombo_flag_tec[x])
    l = []
    m.each_index { |i| l.push([m[i].to_i, t[i].to_i]) }
    l.sort.inspect
  end

  # 候選列 [列, 順序] 中選出要發動的列；ok_any 判斷某列「此刻成立」（讓位用），party 為隊伍
  # 回傳 [列, 輪流用簽名或 nil] 或 nil
  def self.combo_pick(cands, party, ok_any)
    return nil if cands.empty?
    # 第三十二次：整體分配——把此刻所有成立的組合技排序（人數多→原版優先→原順序，完全相同的輪流），
    # 依序選取成員未被占用的組合技；出手者若在被選中的組合技裡就發動它。
    posof = {}
    cands.each { |x, pos| posof[x] = pos }
    live = []
    for y in 0..$scombo_count
      m2 = $scombo_cha[y]
      next unless m2.is_a?(Array) and m2.size >= 2
      m2 = m2.map { |v| v.to_i }
      next unless m2.all? { |c| party.include?(c) }
      if posof.has_key?(y) or ok_any.call(y)
        live.push(y)
      end
    end
    cands.each { |x, pos| live.push(x) unless live.include?(x) }
    key = lambda { |x| [-combo_size(x), (combo_satan_row?(x) ? 1 : 0), (posof.has_key?(x) ? posof[x] : 100000 + x)] }
    order = live.sort_by { |x| key.call(x) }
    # 完全相同（成員＋招式）但不同組合技：依輪流計數調整先後
    groups = {}
    order.each { |x| (groups[combo_sig(x)] ||= []).push(x) }
    rotsig = {}
    groups.each do |sg, xs|
      nos = xs.map { |x| $scombo_no[x].to_i }.uniq
      next if nos.size <= 1
      firsts = []
      seen = {}
      xs.each { |x| n = $scombo_no[x].to_i; next if seen[n]; seen[n] = true; firsts.push(x) }
      r = @combo_rot[sg].to_i % firsts.size
      rot = firsts[r..-1] + firsts[0...r]
      slots = []   # 第五十次：RGSS2（Ruby 1.8.1）沒有不帶區塊的 each_index，改為逐一檢查
      order.each_index { |i| slots.push(i) if firsts.include?(order[i]) }
      slots.each_with_index { |si, k| order[si] = rot[k] }
      firsts.each { |x| rotsig[x] = sg }
    end
    used = {}
    chosen = []
    order.each do |x|
      mm = arr($scombo_cha[x]).map { |v| v.to_i }
      next if mm.any? { |c| used[c] }
      mm.each { |c| used[c] = true }
      chosen.push(x)
    end
    cset = {}
    cands.each { |x, pos| cset[x] = true }
    w = chosen.find { |x| cset[x] }
    return nil if w == nil
    [w, rotsig[w]]
  end
end

class Scene_Db_Battle_Anime
  KAD28_KEYS = [:@btl_ani_scombo_cha_count, :@btl_ani_scombo_get_flag, :@btl_ani_scombo_new_flag, :@btl_ani_scombo_no,
                :@btl_ani_scombo_cha, :@btl_ani_scombo_flag_tec, :@btl_ani_scombo_skill_level_num, :@btl_ani_scombo_card_attack_num,
                :@btl_ani_scombo_card_gard_num, :@btl_ani_scombo_chk_flag_oozaru_put, :@btl_ani_scombo_tec_no]

  def kad28_load_row(x)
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
    @btl_ani_scombo_tec_no = ($scombo_renban.is_a?(Array) and $scombo_renban[x] != nil) ? $scombo_renban[x] : x
  end

  # 原版條件判定（不含撒旦回合限制）
  def kad28_ok?(x, newonly)
    kad28_load_row(x)
    kad_enh_chk_scombo_flag23(@btl_ani_scombo_no, newonly) == true
  rescue StandardError
    false
  end

  def kad28_order
    base = nil
    if $game_variables[358] == 1 and ($player_scombo_priority.is_a?(Array) or $player_scombo_priority.is_a?(Hash))
      l = $player_scombo_priority[$partyc[@chanum]]
      base = l.select { |v| v.is_a?(Integer) and v >= 0 and v <= $scombo_count } if l.is_a?(Array)
    end
    return (0..$scombo_count).to_a if base == nil
    h = {}
    base.each { |v| h[v] = true }
    base + (0..$scombo_count).to_a.reject { |v| h[v] }
  end

  def kad28_pick(sa, newonly)
    actor = $partyc[@chanum].to_i
    satan_in = $partyc.include?(KAD_ENH::SATAN)
    cands = []
    kad28_order.each_with_index do |x, pos|
      t = $scombo_flag_tec[x]
      next unless t.is_a?(Array) and t.include?(sa)
      m = KAD_ENH.arr($scombo_cha[x]).map { |v| v.to_i }
      next if m.size < 2
      next if satan_in and !m.include?(actor)    # 第二十三次：有撒旦時只在成員本人的回合
      cands.push([x, pos]) if kad28_ok?(x, newonly)
    end
    KAD_ENH.combo_pick(cands, $partyc.map { |v| v.to_i }, lambda { |y| kad28_ok?(y, false) or kad28_ok?(y, true) })
  end

  alias_method :kad_enh_chk_scombo_flag_num28, :chk_scombo_flag_num unless method_defined?(:kad_enh_chk_scombo_flag_num28)
  def chk_scombo_flag_num(*args)
    pick = :orig
    begin
      if KAD_ENH::COMBO_BIG_FIRST and @attackcourse == 0 and $partyc.is_a?(Array) and $scombo_flag_tec.is_a?(Array)
        snap = KAD28_KEYS.map { |k| instance_variable_get(k) }
        begin
          pick = kad28_pick(args[0].to_i, args[1])
        ensure
          KAD28_KEYS.each_with_index { |k, i| instance_variable_set(k, snap[i]) }
        end
      end
    rescue StandardError => e
      KAD_ENH.log("組合技判定（人數多優先）出錯，改用原判定：" + e.message.to_s) rescue nil
      pick = :orig
    end
    return kad_enh_chk_scombo_flag_num28(*args) if pick == :orig
    return nil if pick == nil
    w = pick[0]
    c = $partyc[@chanum]
    sv = $game_variables[358]
    $player_scombo_priority = [] unless $player_scombo_priority.is_a?(Array) or $player_scombo_priority.is_a?(Hash)
    keep = $player_scombo_priority[c]
    begin
      $game_variables[358] = 1
      $player_scombo_priority[c] = [w]
      kad_enh_chk_scombo_flag_num28(*args)
    ensure
      $game_variables[358] = sv
      $player_scombo_priority[c] = keep
    end
    if pick[1] != nil and @scombo_flag == true
      KAD_ENH.combo_rot[pick[1]] = KAD_ENH.combo_rot[pick[1]].to_i + 1
    end
    nil
  end
end

# 選招時的組合技預告，也用同一規則（只預覽，不輪流前進）
class Scene_Db_Battle
  def kad28_card_ok?(x)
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
    return false unless $game_switches[@btl_ani_scombo_get_flag] == true
    chk_scombo_flag(@btl_ani_scombo_no) == true
  rescue StandardError
    false
  end

  if method_defined?(:chk_scombo_flag_num) and !method_defined?(:kad_enh_chk_scombo_flag_num28c)
    alias_method :kad_enh_chk_scombo_flag_num28c, :chk_scombo_flag_num
  end
  def chk_scombo_flag_num(*args)
    r = (respond_to?(:kad_enh_chk_scombo_flag_num28c) ? kad_enh_chk_scombo_flag_num28c(*args) : nil)
    begin
      if KAD_ENH::COMBO_BIG_FIRST and $partyc.is_a?(Array) and $scombo_flag_tec.is_a?(Array)
        sa = args[0].to_i
        actor = $partyc[@@battle_cha_cursor_state].to_i
        satan_in = $partyc.include?(KAD_ENH::SATAN)
        cands = []
        for x in KAD_ENH.scombo_rows70($scombo_flag_tec, $scombo_count, sa)
          t = $scombo_flag_tec[x]
          next unless t.is_a?(Array) and t.include?(sa)
          m = KAD_ENH.arr($scombo_cha[x]).map { |v| v.to_i }
          next if m.size < 2
          next if satan_in and !m.include?(actor)
          cands.push([x, x]) if kad28_card_ok?(x)
        end
        pick = KAD_ENH.combo_pick(cands, $partyc.map { |v| v.to_i }, lambda { |y| kad28_card_ok?(y) })
        if pick == nil
          @scombo_flag = false
        else
          kad28_card_ok?(pick[0])
          @scombo_flag = true
        end
      end
    rescue StandardError => e
      KAD_ENH.log("選招組合技預告（人數多優先）出錯：" + e.message.to_s) rescue nil
    end
    r
  end
end

#==============================================================================
# ■ 第二十九次：撒旦的「同名招式」都能頂替組合技
#   撒旦學會的招式中有同名的多個版本（龜派氣功 4 個、魔貫光殺炮 2 個、超級龜派氣功 3 個），
#   原本每個撒旦組合技列只接受其中一個編號，選到另一個同名招式時，選招畫面顯示橘色、實際卻不發動。
#   1. 每個撒旦組合技列，為撒旦會的每個同名版本各補一列（成員、星數、條件相同）。
#   2. 選招畫面的組合技清單：本人在該組合技中的招式與所選招式不同的列不列出（原本會誤列為橘色），
#      同一組合技只列一次。
#==============================================================================
module KAD_ENH
  # 撒旦自己的招式（285～292）以「資料來源招式」的日文名判斷（例：撒旦的能量波＝エネルギー波）
  def self.skill_jp(s)
    d = SATAN_SKILLS[s]
    s = d[0] if d != nil and SATAN_BASE.include?(s)
    sk = $data_skills[s]
    sk == nil ? "" : sk.name.to_s
  end

  def self.skill_tw(s)
    MENU_SKILL_TW[s]
  end

  # 兩個招式是否為「同一招」（日文名相同，或中文顯示名相同）
  def self.skill_same?(a, b)
    return true if a == b
    ja = skill_jp(a); jb = skill_jp(b)
    return true if ja != "" and ja == jb
    ta = skill_tw(a); tb = skill_tw(b)
    return true if ta != nil and ta != "" and ta == tb
    false
  end

  def self.satan_owned_ids
    (satan_gain_ids + SATAN_BASE).uniq.select { |s| $data_skills[s] != nil }
  end

  def self.add_satan_variant_rows
    return unless $scombo_no.is_a?(Array) and $scombo_cha.is_a?(Array) and $scombo_count.is_a?(Integer)
    own = satan_owned_ids
    return if own.empty?
    @satan_combo_rows = {} unless @satan_combo_rows.is_a?(Hash)
    n0 = $scombo_count
    seen = {}      # [組合技, 簽名] 已有
    bysig = {}     # 簽名 => 用到它的組合技
    for x in 0..n0
      mem = arr($scombo_cha[x]).map { |v| v.to_i }; tec = arr($scombo_flag_tec[x]).map { |v| v.to_i }
      next if mem.size != tec.size
      sg = mem.zip(tec).sort.inspect
      seen[[$scombo_no[x].to_i, sg]] = true
      (bysig[sg] ||= {})[$scombo_no[x].to_i] = true
    end
    added = 0
    for x in 0..n0
      mem = arr($scombo_cha[x]).map { |v| v.to_i }
      tec0 = arr($scombo_flag_tec[x]).map { |v| v.to_i }
      next if mem.size != tec0.size or mem.size < 2 or mem.include?(SATAN)
      no = $scombo_no[x].to_i
      for p in 0...mem.size
        own.each do |o|
          next unless skill_same?(o, tec0[p])
          nm = mem.dup; nm[p] = SATAN
          tec = tec0.dup; tec[p] = o
          sg = nm.zip(tec).sort.inspect
          next if seen[[no, sg]]
          # 與別的組合技寫法完全相同時照樣加入（發動時依第二十八次規則輪流）
          seen[[no, sg]] = true
          (bysig[sg] ||= {})[no] = true
          lv = arr($scombo_skill_level_num[x]).map { |v| v.to_i }; lv[p] = 0 if lv.size > p
          $scombo_count += 1
          i = $scombo_count
          $scombo_no[i] = $scombo_no[x]
          $scombo_get_flag[i] = $scombo_get_flag[x]
          $scombo_new_flag[i] = $scombo_new_flag[x]
          $scombo_cha_count[i] = $scombo_cha_count[x]
          $scombo_cha[i] = nm
          $scombo_flag_tec[i] = tec
          $scombo_skill_level_num[i] = lv
          $scombo_card_attack_num[i] = arr($scombo_card_attack_num[x]).map { |v| v.to_i }
          $scombo_card_gard_num[i] = arr($scombo_card_gard_num[x]).map { |v| v.to_i }
          $scombo_chk_flag[i] = $scombo_chk_flag[x]
          $scombo_chk_flag_no[i] = $scombo_chk_flag_no[x]
          $scombo_chk_flag_process[i] = $scombo_chk_flag_process[x]
          $scombo_chk_flag_value[i] = $scombo_chk_flag_value[x]
          $scombo_chk_flag_ssaiya[i] = $scombo_chk_flag_ssaiya[x] if $scombo_chk_flag_ssaiya.is_a?(Array)
          $scombo_chk_flag_ssaiya_cha[i] = $scombo_chk_flag_ssaiya_cha[x] if $scombo_chk_flag_ssaiya_cha.is_a?(Array)
          $scombo_chk_flag_ssaiya_put[i] = $scombo_chk_flag_ssaiya_put[x] if $scombo_chk_flag_ssaiya_put.is_a?(Array)
          $scombo_chk_flag_oozaru_put[i] = $scombo_chk_flag_oozaru_put[x]
          $scombo_chk_scenario_progress[i] = $scombo_chk_scenario_progress[x]
          @satan_combo_rows[[no, nm]] = mem[p] unless @satan_combo_rows.has_key?([no, nm])
          added += 1
        end
      end
    end
    $scombo_renban = (0..($scombo_count + 1)).to_a if $scombo_renban.is_a?(Array)
    log("撒旦同名招式組合技列已補 " + added.to_s + " 列") rescue nil
  rescue StandardError => e
    log("撒旦同名招式組合技列補列失敗 " + e.message.to_s) rescue nil
  end
end

module Share
  alias_method :kad_enh_set_scombo_satan29, :set_scombo unless method_defined?(:kad_enh_set_scombo_satan29) or private_method_defined?(:kad_enh_set_scombo_satan29)
  def set_scombo(*args)
    r = kad_enh_set_scombo_satan29(*args)
    KAD_ENH.add_satan_variant_rows
    r
  end
end

class Scene_Db_Battle
  if method_defined?(:get_tec_scombo) and !method_defined?(:kad_enh_get_tec_scombo29)
    alias_method :kad_enh_get_tec_scombo29, :get_tec_scombo
  end
  def get_tec_scombo(*args)
    return nil unless respond_to?(:kad_enh_get_tec_scombo29)
    r = kad_enh_get_tec_scombo29(*args)
    begin
      nos, res, rows = r
      return r unless nos.is_a?(Array) and res.is_a?(Array) and rows.is_a?(Array)
      sa = args[0].to_i
      actor = $partyc[@@battle_cha_cursor_state].to_i
      rank = {1 => 0, 9 => 1, 7 => 2, 8 => 3}
      keep = {}; order = []
      for i in 0...nos.size
        row = rows[i]
        m = KAD_ENH.arr($scombo_cha[row]).map { |v| v.to_i }
        t = KAD_ENH.arr($scombo_flag_tec[row]).map { |v| v.to_i }
        k = m.index(actor)
        next if k != nil and t[k] != sa       # 本人在這列用的不是所選招式 → 不會發動
        no = nos[i].to_i
        if keep[no] == nil
          keep[no] = i; order.push(no)
        elsif rank[res[i]].to_i < rank[res[keep[no]]].to_i
          keep[no] = i
        end
      end
      idx = order.map { |no| keep[no] }
      nos2 = idx.map { |i| nos[i] }; res2 = idx.map { |i| res[i] }; rows2 = idx.map { |i| rows[i] }
      # 「人數多的優先」：同時可發動（橘色）的，只有實際會發動的那個維持橘色，其餘改白色（他人條件）
      if KAD_ENH::COMBO_BIG_FIRST and res2.select { |v| v == 1 }.size >= 1
        ai = $partyc.index(actor)
        old_act = $cha_set_action[ai]
        snap = [@btl_ani_scombo_cha_count, @btl_ani_scombo_get_flag, @btl_ani_scombo_new_flag, @btl_ani_scombo_no, @btl_ani_scombo_cha,
                @btl_ani_scombo_flag_tec, @btl_ani_scombo_skill_level_num, @btl_ani_scombo_card_attack_num, @btl_ani_scombo_card_gard_num,
                @btl_ani_scombo_chk_flag_oozaru_put, @btl_ani_scombo_tec_no]
        win = nil
        begin
          $cha_set_action[ai] = sa + 10
          cands = []
          for x in 0..$scombo_count
            t = $scombo_flag_tec[x]
            next unless t.is_a?(Array) and t.include?(sa)
            m = KAD_ENH.arr($scombo_cha[x]).map { |v| v.to_i }
            next if m.size < 2 or !m.include?(actor)
            k = m.index(actor)
            next if t[k].to_i != sa
            cands.push([x, x]) if kad28_card_ok?(x)
          end
          pk = KAD_ENH.combo_pick(cands, $partyc.map { |v| v.to_i }, lambda { |y| kad28_card_ok?(y) })
          win = $scombo_no[pk[0]].to_i if pk != nil
        ensure
          $cha_set_action[ai] = old_act
          @btl_ani_scombo_cha_count, @btl_ani_scombo_get_flag, @btl_ani_scombo_new_flag, @btl_ani_scombo_no, @btl_ani_scombo_cha,
            @btl_ani_scombo_flag_tec, @btl_ani_scombo_skill_level_num, @btl_ani_scombo_card_attack_num, @btl_ani_scombo_card_gard_num,
            @btl_ani_scombo_chk_flag_oozaru_put, @btl_ani_scombo_tec_no = snap
        end
        res2.each_index { |i| res2[i] = 7 if res2[i] == 1 and nos2[i].to_i != win }
      end
      return [nos2, res2, rows2]
    rescue StandardError => e
      KAD_ENH.log("組合技清單整理出錯：" + e.message.to_s) rescue nil
    end
    r
  end
end

# 第二十九次：撒旦（大超人）頂替 742「強襲サイヤ人」中的大猿成員時，大猿圖改用撒旦大超人圖
module KAD_ENH
  {27 => "toma", 28 => "celipa", 29 => "toteppo", 30 => "pumpkin"}.each { |c, g| SAT_COMBO_GRP[c] = g }
  {"トーマ" => "toma", "セリパ" => "celipa", "トテッポ" => "toteppo", "パンブーキン" => "pumpkin"}.each do |nm, g|
    SAT_COMBO_PIC["Z3_戦闘_必殺技_" + nm + "(大猿)96×96"] = {g => "加強版_戦闘_必殺技_サタン(銀河)96×96"}
    SAT_COMBO_PIC["Z3_戦闘_" + nm + "(大猿)96×96"] = {g => "加強版_戦闘_サタン(銀河)96×96"}
  end
end

#==============================================================================
# ■ 第三十次：撒旦另學 8 招（組合技需要、原本因傷害未超過 200 而沒學）
#   元氣彈(18)、火箭飛拳(214)、火焰狙擊(249)、巨型彈射(276)、歇斯底裡的塞亞女士(259)、
#   憤怒攻擊(268)、劍擊(172)、超爆波(238)。演出比照其他學會招式改為撒旦圖。
#==============================================================================
module KAD_ENH
  SAT_NEW30 = [18, 214, 249, 276, 259, 268, 172, 238]
  SAT_NEW30.each { |s| SAT_EXTRA.push(s) unless SAT_EXTRA.include?(s) }
  @satan_gain = nil
end
module KAD_ENH
  # 火箭飛拳的飛拳（16 號綠色護臂）改為撒旦衣袖顏色
  SAT_BIGPIC["Z3_戦闘_必殺技_ロケットパンチ"] = {214 => "加強版_撒旦火箭拳"}
end
module KAD_ENH
  # 第三十次：組合技中撒旦頂替 16 號時，火箭飛拳特寫（方框）改撒旦上半身
  SAT_COMBO_PIC["Z3_必殺技_ロケットパンチ(16号・左手)"] = {"c16" => "加強版_撒旦組合_066"}
  SAT_COMBO_PIC["Z3_必殺技_ロケットパンチ(16号・右手)"] = {"c16" => "加強版_撒旦組合_067"}
  # 單人出招若用到同一特寫，也改撒旦上半身
  SAT_BIGPIC["Z3_必殺技_ロケットパンチ(16号・左手)"] = {214 => "加強版_撒旦組合_066"}
  SAT_BIGPIC["Z3_必殺技_ロケットパンチ(16号・右手)"] = {214 => "加強版_撒旦組合_067"}
end

#==============================================================================
# ■ 第三十次：組合技中撒旦的姿勢補正（撒旦圖檔中過小／不合的格）
#   原角色在這些格是完整姿勢，撒旦圖檔卻是很小的圖或遠景小人：
#   S5 → 舉手類（悟空、16 號、巴達克）用 N5（單手高舉），其他用 S0
#   S9 → S2、S10 → S11、N7 → N10（遠景小人）
#   只在「有撒旦的組合技、撒旦頂替他人」時作用；撒旦單人招式不受影響（另有逐格設定）。
#==============================================================================
module KAD_ENH
  SAT_COMBO_POSE = {[1, 9] => [1, 2], [1, 10] => [1, 11], [0, 7] => [0, 10]}
  SAT_COMBO_UP = [3, 14, 23, 16, 32]
  # 個別組合技：原角色在該格是遠景小人 → 撒旦也用遠景小人
  SAT_COMBO_POSE_NO = {787 => {[1, 11] => [0, 10]}}
end

class Bitmap
  alias_method :kad_enh_blt_s30, :blt unless method_defined?(:kad_enh_blt_s30)
  def blt(x, y, src_bitmap, src_rect, *args)
    begin
      info = src_bitmap.instance_variable_get(:@kad_sat_info)
      if info.is_a?(Array) and src_rect.is_a?(Rect) and src_rect.x == 0 and KAD_ENH.sat_sid == nil
        sc = KAD_ENH.cur_scene
        m = (sc == nil ? nil : KAD_ENH.satan_combo_member(sc))
        if m != nil
          big = info[2]; unit = (big ? 192 : 96); h = src_rect.height
          if src_rect.y % unit == 0 and (big ? h == 192 : (h == 96 or h == 112))
            sp = (info[0] ? 1 : 0); row = src_rect.y / unit
            to = KAD_ENH::SAT_COMBO_POSE[[sp, row]]
            no = $cha_set_action[sc.instance_variable_get(:@chanum).to_i].to_i - 10 rescue 0
            ch = KAD_ENH::SAT_COMBO_CHAR[m.to_i]
            to = ch[[sp, row]] if ch != nil and ch.has_key?([sp, row])
            o2 = KAD_ENH::SAT_COMBO_POSE_NO[no]
            to = o2[[sp, row]] if o2 != nil and o2.has_key?([sp, row])
            o3 = KAD_ENH::SAT_COMBO_POSE_NM[[no, m.to_i]]
            to = o3[[sp, row]] if o3 != nil and o3.has_key?([sp, row])
            if to != nil
              nm = KAD_ENH.sat_sheet_name(to[0] == 1, info[1], big)
              if KAD_ENH.satan_pic_ok?(nm)
                return kad_enh_blt_s30(x, y, Cache.picture(nm), Rect.new(0, to[1] * unit, src_rect.width, h), *args)
              end
            end
          end
        end
      end
    rescue StandardError
    end
    kad_enh_blt_s30(x, y, src_bitmap, src_rect, *args)
  end
end

#==============================================================================
# ■ 第三十一次：依使用者標註修正撒旦圖格
#   1. 撒旦圖檔整體對應（未逐格指定的格；所有招式與組合技、三種狀態）：
#      S3→S1、S4→S2、S5→N3、S13→S8、S14→S9、S15→S0、S16→S1、S17→S2、S18→N3、
#      N11→S8、N12→S9、N13→S10、N14→S7、N15→S0、N16→S1、N17→S2、N18→N3。
#      取代先前「S4→S0、S3→S2」與「一般狀態橘色格改用大超人同格」；先前逐格指定過的格維持原樣。
#   2. 新學 8 招的逐格指定；組合技中被頂替角色的對應（同一邏輯）。
#==============================================================================
module KAD_ENH
  SAT_ROW_REMAP = {
    [1, 3] => [1, 1], [1, 4] => [1, 2], [1, 5] => [0, 3],
    [1, 13] => [1, 8], [1, 14] => [1, 9], [1, 15] => [1, 0], [1, 16] => [1, 1], [1, 17] => [1, 2], [1, 18] => [0, 3],
    [0, 11] => [1, 8], [0, 12] => [1, 9], [0, 13] => [1, 10], [0, 14] => [1, 7],
    [0, 15] => [1, 0], [0, 16] => [1, 1], [0, 17] => [1, 2], [0, 18] => [0, 3]
  }
  # 新學招式：演出編號、圖種(0一般/1必殺技)、原角色格 => 撒旦格
  N8 = [:N, 8]
  { 18  => {[2118, 1, 5] => N8},                                   # 元氣彈 雙手高舉
    238 => {[2338, 1, 8] => N8},                                   # 超爆波 舉手蓄力
    249 => {[1349, 0, 4] => [:S, 8], [1349, 1, 3] => [:S, 11], [1349, 1, 5] => [:S, 11],
            [1349, 1, 1] => [:S, 12], [1349, 0, 2] => [:S, 2]},    # 火焰狙擊
    259 => {[1359, 1, 6] => [:N, 3], [1359, 1, 2] => [:S, 1], [1359, 1, 7] => [:S, 8]},   # 歇斯底裡的塞亞女士
    268 => {[1368, 1, 4] => [:S, 8]},                              # 憤怒攻擊
    276 => {[1376, 0, 2] => [:S, 2]}                               # 巨型彈射
  }.each { |sid, h| SAT_FRAME_MAPS[sid] = (SAT_FRAME_MAPS[sid] || {}).merge(h) }
  # 逐格（依演出中的格數區間）：招式 => 演出 => [[起, 迄(不含), 圖種, 原格, 撒旦格]]
  SAT_FRAME_RANGE = {
    259 => {1359 => [[1, 57, 1, 6, [:S, 8]], [57, 69, 1, 2, [:S, 7]], [69, 81, 1, 3, [:N, 1]], [81, 93, 1, 2, [:N, 4]],
                     [93, 105, 1, 3, [:N, 3]], [105, 117, 1, 2, [:S, 2]], [117, 129, 1, 3, [:S, 1]], [129, 151, 1, 2, [:S, 0]],
                     [151, 169, 1, 6, [:N, 3]], [169, 170, 1, 7, [:S, 8]]]},
    249 => {1349 => [[340, 431, 1, 3, [:S, 11]], [431, 551, 1, 5, [:N, 8]], [551, 570, 1, 1, [:S, 12]]]}
  }
  # 註：畫面繪製時的格數比演出切換姿勢的格數少 1，區間已依此對齊
  # 組合技：被頂替角色 => {[圖種, 原格] => [圖種, 撒旦格]}（同新學招式的修正邏輯）
  SAT_COMBO_CHAR = {
    3 => {[1, 5] => [0, 8]}, 14 => {[1, 5] => [0, 8]},            # 悟空 雙手高舉
    23 => {[1, 5] => [0, 8]}, 16 => {[1, 5] => [0, 8]}, 32 => {[1, 5] => [0, 8]},   # 16 號、巴達克 雙手高舉
    25 => {[1, 8] => [0, 8]}, 26 => {[1, 8] => [0, 8]},           # 未來悟飯 舉手蓄力
    27 => {[0, 4] => [1, 8], [1, 3] => [1, 11], [1, 5] => [1, 11], [1, 1] => [1, 12], [0, 2] => [1, 2]},   # 多馬
    28 => {[1, 6] => [0, 3], [1, 2] => [1, 1], [1, 7] => [1, 8]}, # 莎莉巴
    29 => {[1, 4] => [1, 8]},                                     # 多達布
    30 => {[0, 2] => [1, 2]},                                     # 普普堅
    4 => {[1, 14] => [1, 1]}, 15 => {[1, 14] => [1, 1]}           # 比克、若者 S14
  }
  # 個別組合技＋被頂替角色
  SAT_COMBO_POSE_NM = {[708, 3] => {[1, 6] => [1, 2], [1, 13] => [1, 2]}, [708, 14] => {[1, 6] => [1, 2], [1, 13] => [1, 2]},
                       [739, 3] => {[1, 6] => [1, 2], [1, 13] => [1, 2]}, [739, 14] => {[1, 6] => [1, 2], [1, 13] => [1, 2]}}
end

#==============================================================================
# ■ 第三十二次：組合技「每回合整體分配」
#   此刻所有成立的組合技（含不含出招者），依「人數多→原版先於撒旦版→出招者自己的→原本順序」排序，
#   完全相同寫法的不同組合技依輪流挑一個；再從最前面依序選，成員已被選走的就跳過。
#   出招者若在選中的組合技裡就發動它；被搶走搭檔的人，仍可和其他人組成別的組合技。
#   729、812、878 補上名稱。
#==============================================================================
module KAD_ENH
  { 729 => "龜派四身拳", 812 => "超激烈戰合擊！！！", 878 => "魔．狼．鶴" }.each do |k, v|
    COMBO_TW[k] = v
    MENU_SKILL_TW[k] = v
  end
  @combo_tw_inst = nil

  def self.combo_pick(cands, party, ok_any)
    return nil if cands.empty?
    cpos = {}
    cands.each { |x, pos| cpos[x] = pos }
    rows = []
    for y in 0..$scombo_count
      m2 = $scombo_cha[y]
      next unless m2.is_a?(Array) and m2.size >= 2
      m2 = m2.map { |v| v.to_i }
      next unless m2.all? { |c| party.include?(c) }
      ok = cpos.has_key?(y) ? true : ok_any.call(y)
      next unless ok
      rows.push([y, m2, (cpos.has_key?(y) ? cpos[y] : y)])
    end
    return nil if rows.empty?
    # 完全相同寫法（成員＋招式）的不同組合技：依輪流只留一個
    groups = {}
    rows.each do |y, m2, pos|
      g = [m2.size, (m2.include?(SATAN) ? 1 : 0), combo_sig(y)]
      (groups[g] ||= []).push(y)
    end
    keep = {}; sigof = {}
    groups.each do |g, ys|
      ys = ys.sort_by { |y| y }
      seen = {}; uniq = []
      ys.each { |y| no = $scombo_no[y].to_i; next if seen[no]; seen[no] = true; uniq.push(y) }
      if uniq.size <= 1
        keep[ys[0]] = true
      else
        pick = uniq[@combo_rot[g[2]].to_i % uniq.size]
        keep[pick] = true
        sigof[pick] = g[2]
      end
    end
    rows = rows.select { |y, m2, pos| keep[y] }
    # 先依「同人數時出招者自己的優先（同原版）」分配；若換個起頭能讓更多組合技同時成立，就用成立數最多的
    # （被搶走搭檔的人可以改和別人組）
    sel = lambda do |list|
      used = {}; out = []
      list.each do |y, m2, pos|
        next if m2.any? { |c| used[c] }
        m2.each { |c| used[c] = true }
        out.push(y)
      end
      out
    end
    la = rows.sort_by { |y, m2, pos| [-m2.size, (m2.include?(SATAN) ? 1 : 0), (cpos.has_key?(y) ? 0 : 1), pos] }
    lb = rows.sort_by { |y, m2, pos| [-m2.size, (m2.include?(SATAN) ? 1 : 0), pos] }
    score = lambda do |list|
      # 依人數由大到小比較（人數多的優先），再比成立的組合技數
      list.map { |y| arr($scombo_cha[y]).size }.sort.reverse
    end
    better = lambda do |a, b|
      sa = score.call(a); sb = score.call(b)
      n = [sa.size, sb.size].max
      r = 0
      for i in 0...n
        x = sa[i].to_i; z = sb[i].to_i
        if x != z
          r = (x > z ? 1 : -1)
          break
        end
      end
      r > 0
    end
    chosen = sel.call(la)
    tries = [lb]
    la.first(40).each { |r| tries.push([r] + (la - [r])) }   # 從不同組合技起頭各試一次
    tries.each do |lst|
      c = sel.call(lst)
      chosen = c if better.call(c, chosen)
    end
    chosen.each { |y| return [y, sigof[y]] if cpos.has_key?(y) }
    nil
  rescue StandardError
    nil
  end
end

# 第三十二次：選單中沒有名稱的 3 個組合技（名稱由使用者指定）
module KAD_ENH
  {729 => "龜派四身拳", 812 => "超激烈戰合擊！！！", 878 => "魔．狼．鶴。"}.each do |no, nm|
    COMBO_TW[no] = nm
    MENU_SKILL_TW[no] = nm
  end
end


#==============================================================================
# ■ 第三十七次：賽魯遊戲最後一戰後當機（TypeError: no implicit conversion from nil to integer）
#   kad_party_log 追蹤：戰鬥結束 terminate → createcardval → chk_itikabatikarun → chk_skill_learn。
#   劇情把隊伍設成 [18,18]，加強版的「移除重複角色」把它刪成 [5]，但戰鬥的卡片仍記得第 2 人，
#   $partyc[1] 是 nil → chk_skill_learn(618, nil) 當機。
#   修正：1. 整隊同一人時不刪（見 dedupe_party）；2. 角色編號是 nil 時一律視為「沒學會」，不再當機。
#==============================================================================
module Share
  if (method_defined?(:chk_skill_learn) or private_method_defined?(:chk_skill_learn)) and !(method_defined?(:kad_enh_chk_skill_learn37) or private_method_defined?(:kad_enh_chk_skill_learn37))
    alias_method :kad_enh_chk_skill_learn37, :chk_skill_learn
    def chk_skill_learn(skillno, cha_no = 0)
      if cha_no == nil or !cha_no.is_a?(Integer)
        KAD_ENH.log("技能檢查角色編號空白，視為沒學會 技能=" + skillno.inspect) rescue nil
        return false, 0
      end
      kad_enh_chk_skill_learn37(skillno, cha_no)
    end
  end
end


#==============================================================================
# ■ 第三十八次：巨大／大猿的畫面比例
#   1. 我方巨大／大猿 對上 敵方巨大／大猿（普通攻擊）：雙方大小一致（以敵方大猿約 160～170 點為準）
#      ※ 敵方只認巨大格（192）的巨大／大猿；卡里克巨大化、達列斯(大猿)70、史拉格(巨大化)71 等用一般尺寸圖的敵人維持原版
#      - 我方大猿、巨大化（比克／青年）、銀河超人撒旦普通攻擊時：中／小圖放大 2 倍（原本大猿 1 倍、巨大化 1.5 倍）
#      - 敵方攻擊時：我方巨大化／銀河超人的大圖不再額外放大 1.5 倍
#      - （已取消）用一般尺寸圖的巨大敵人維持原版設定
#   2. 組合技：我方巨大／大猿成員一律畫成一般角色的 2 倍（大猿原本 1 倍、巨大化原本 1.5 倍）
#      同場的一般成員縮成 0.4 倍（第四十次起；只限組合技、且有巨大／大猿成員時）
#   3. 正在對打的敵人本身是巨大／大猿時，不再把敵人的圖縮成 25%（例：貝吉塔大猿能量波的正面臉）
#==============================================================================
module KAD_ENH
  ZOOM_G192_RE = /\A加強版_(Z[123]_)?戦闘_(必殺技_)?((ピッコロ|わかもの|サタン)\(巨大\)|サタン\(銀河\))96×96\z/
  ZOOM_G96_RE  = /\A加強版_(Z[123]_)?戦闘_(必殺技_)?((ピッコロ|わかもの|サタン)\(巨大\)|サタン\(銀河\))\z/
  ZOOM_APE_RE  = /\A加強版_戦闘_(必殺技_)?.+大猿\)(_未来)?\z/
  BIG_ENEMY_RE = /巨大化|大猿/
  # 組合技有巨大／大猿成員時，同場一般成員的縮小倍率
  COMBO_NORMAL_RATE = 0.4   # 第四十次：0.5 → 0.4
  ZOOM_PARTY_RE = /\A(加強版_)?(Z[123G]_)?戦闘_(必殺技_)?(ゴクウ|ピッコロ|ゴハン|クリリン|ヤムチャ|テンシンハン|チャオズ|チチ|かめせんにん|ベジータ|トランクス|超トランクス|1[678]号|わかもの|バーダック|トーマ|セリパ|トテッポ|パンブーキン|サタン|ネイル)/
  @zoom_kind = {}

  def self.zoom_register(name, bmp)
    return if bmp == nil or !name.is_a?(String)
    k = nil
    if name =~ ZOOM_G192_RE
      k = :g192
    elsif name =~ ZOOM_G96_RE
      k = :g96
    elsif name =~ ZOOM_APE_RE
      k = :ape
    elsif name.include?("_敵_") and !name.include?("背景")
      k = :enemy
    elsif name =~ ZOOM_PARTY_RE and !name.include?("96×96") and name !~ /S4大|正面/
      k = :party
    end
    # 第四十次：同一張圖可能先以實際檔名（大猿／巨大圖）登錄，再被外層以「替換前的原檔名」（一般角色名）登錄；
    # 已登錄為巨大／大猿的圖不再被改成一般角色或取消，避免大猿在組合技中被誤縮成 0.5 倍
    old = @zoom_kind[bmp.object_id]
    if old != nil and old[0].equal?(bmp) and [:g192, :g96, :ape].include?(old[1]) and ![:g192, :g96, :ape].include?(k)
      return
    end
    @zoom_kind[bmp.object_id] = [bmp, k, name] if k != nil
  rescue StandardError
  end

  def self.cur_enemy(sc)
    i = sc.instance_variable_get(:@enedatenum)
    (i.is_a?(Integer) and $data_enemies != nil) ? $data_enemies[i] : nil
  rescue StandardError
    nil
  end

  # 正在對打的敵人是巨大化／大猿（巨大格的敵人，或名稱有「巨大化」「大猿」）
  def self.enemy_big_form?(sc = $scene)
    return false unless sc != nil and sc.class.to_s == "Scene_Db_Battle_Anime"
    e = cur_enemy(sc)
    return false if e == nil
    # 只認巨大格（192）的敵人；用一般尺寸圖的巨大化／大猿敵人（卡里克巨大化等）維持原樣
    e.element_ranks[23] == 1
  rescue StandardError
    false
  end

  def self.enemy_giant_cell?(sc)
    e = cur_enemy(sc)
    e != nil and e.element_ranks[23] == 1
  rescue StandardError
    false
  end

  class << self
    alias_method :kad_enh_enemy_small38, :enemy_small? unless method_defined?(:kad_enh_enemy_small38)
    # 我方演出中的角色有巨大／大猿（不看敵人）
    def party_big_on_screen?
      return true if kad_enh_enemy_small38
      # 第四十次：撒旦頂替成員的組合技，演出期間 $partyc 會暫時換成被頂替的角色，
      # 用 $partyc 反查會找不到撒旦；組合技改為直接看成員本身是否為巨大／大猿
      sc = $scene
      return false unless sc != nil and sc.class.to_s == "Scene_Db_Battle_Anime"
      return false unless sc.instance_variable_get(:@attackcourse) == 0 and sc.instance_variable_get(:@scombo_flag) == true
      mem = sc.instance_variable_get(:@btl_ani_scombo_cha)
      return false unless mem.is_a?(Array)
      sp = swap_pic rescue nil
      mem.any? { |c| c.is_a?(Integer) and (big_form?(c) or (sp.is_a?(Hash) and sp[c].is_a?(Integer) and big_form?(sp[c]))) }
    rescue StandardError
      false
    end
    def enemy_small?
      return false if enemy_big_form?
      kad_enh_enemy_small38
    end
  end

  def self.zoom_for(src, rect)
    return nil if src.nil? or rect.nil?   # 第四十一次：Rect 不可與 nil 用 == 比較（RGSS2 會丟 TypeError）
    ent = @zoom_kind[src.object_id]
    return nil unless ent != nil and ent[0].equal?(src)
    w = rect.width
    return nil unless w == rect.height and (w == 96 or w == 192)
    sc = $scene
    return nil unless sc != nil and sc.class.to_s == "Scene_Db_Battle_Anime"
    combo = (sc.instance_variable_get(:@scombo_flag) == true)
    vsbig = enemy_big_form?(sc)
    i = sc.instance_variable_get(:@chanum).to_i
    normal_atk = (!combo and sc.instance_variable_get(:@attackcourse) == 0 and $cha_set_action.is_a?(Array) and $cha_set_action[i] == 1)
    case ent[1]
    when :g192
      return nil if vsbig and !combo
      return GIANT_ZOOM
    when :g96
      return 2.0 if w == 96 and (combo or (vsbig and normal_atk))
      return GIANT_ZOOM
    when :ape
      return nil unless w == 96
      return nil if combo and ape_only_combo?(sc)
      return 2.0 if combo or (vsbig and normal_atk)
      return nil
    when :enemy
      return nil unless w == 96 and vsbig and !enemy_giant_cell?(sc)
      e = cur_enemy(sc)
      return nil if e == nil or !ent[2].include?(e.name.to_s)
      return 2.0 if party_big_on_screen?
      return nil
    when :party
      return nil unless w == 96 and combo
      return nil if ape_only_combo?(sc)
      return COMBO_NORMAL_RATE if party_big_on_screen?
      return nil
    end
    nil
  rescue StandardError
    nil
  end
end

# 登錄放大對象：在最底層（實際讀檔的名稱）登錄，讓大猿小圖等替換後的圖也能被辨識
class << Cache
  if method_defined?(:kad_enh_picture) and !method_defined?(:kad_enh_picture_raw38)
    alias_method :kad_enh_picture_raw38, :kad_enh_picture
    def kad_enh_picture(filename)
      bmp = kad_enh_picture_raw38(filename)
      KAD_ENH.zoom_register(filename, bmp)
      bmp
    end
  end
end

#==============================================================================
# ■ 第三十八次：組合技「魔．狼．鶴」（878：比克爆裂魔光炮＋飲茶操氣彈＋天津飯四身拳氣功炮）新演出
#   原版沒有這招的專屬演出。改為：
#   前半：依序播放 比克 爆裂魔光炮、飲茶 操氣彈、天津飯 四身拳氣功炮 各自發射前的動作（集氣、操氣、分身）；
#   後半：三招的氣功波分上（爆裂魔光炮）、中（操氣彈）、下（四身拳氣功炮）同時飛向敵人，接爆炸傷害。
#   撒旦頂替其中一人時，該段由撒旦演出。
#==============================================================================
module KAD_ENH
  MLT_COMBO = 878
  MLT_LABEL = MLT_COMBO + 10
  MLT_CUT = {1135 => 90, 2173 => 200, 2184 => 370}   # 各招只播到這一格（發射前）
  MLT_FINAL_FRAMES = 27     # 比照原版氣功波命中段（效果 207）的 27 格
  MLT_HIT_RIGHT = 348       # 氣功波前端最後停的位置＝原版爆裂魔光炮命中時氣功彈的右緣（敵人 x 304～400）
  CHAIN_ANIM[MLT_LABEL] = [45, 83, 94, 45]
  CHAIN_ACTOR[MLT_LABEL] = [4, 7, 8, 0]

  class << self
    alias_method :kad_enh_chain_label38, :chain_label unless method_defined?(:kad_enh_chain_label38)
    # 撒旦頂替時，該段改由撒旦演出（成員順序＝比克、飲茶、天津飯）
    def chain_label(scene, label)
      r = kad_enh_chain_label38(scene, label)
      begin
        if scene.instance_variable_get(:@kad_chain_src) == MLT_LABEL
          st = scene.instance_variable_get(:@kad_chain_stage).to_i
          mem = scene.instance_variable_get(:@btl_ani_scombo_cha)
          if st <= 2 and mem.is_a?(Array) and mem[st].is_a?(Integer)
            scene.instance_variable_set(:@btl_ani_cha_chg_no, mem[st])
          end
          # 撒旦演出的段落：比照撒旦自己使用該招（特寫、逐格姿勢都換成撒旦版）
          sid = [35, 73, 84][st]
          if st <= 2 and mem.is_a?(Array) and mem[st] == SATAN and satan_gain?(sid)
            self.sat_sid = sid
          elsif st <= 3
            self.sat_sid = nil
          end
        end
      rescue StandardError
      end
      r
    end
  end
end

class Scene_Db_Battle_Anime
  alias_method :kad_enh_anime_pattern_mlt, :anime_pattern unless method_defined?(:kad_enh_anime_pattern_mlt) or private_method_defined?(:kad_enh_anime_pattern_mlt)
  def anime_pattern(n)
    if @kad_chain_src == KAD_ENH::MLT_LABEL and @kad_chain != nil
      st = @kad_chain_stage.to_i
      begin
        if st <= 2
          cut = KAD_ENH::MLT_CUT[n]
          if cut != nil and @battle_anime_frame >= cut
            @tec_output_back = false
            @ray_anime_type = 0
            @ray_anime_frame = 0
            # 這一段的眼部特寫到此結束，下一位成員飛入時不提前顯示
            @chr_cutin = false
            @chr_cutin_flag = false
            anime_pattern_fromat
            return @battle_anime_result + 1
          end
        else
          if n == 31 or n == 32
            set_chr_display_out   # 第五十三次：最後一段開頭不閃過發動者（原版這兩格會畫出發動者）
            @chr_cutin = false
            @chr_cutin_flag = false
            @tec_output_back = false
            anime_pattern_fromat
            return @battle_anime_result + 1
          end
          return kad_mlt_final if n == 1135
        end
      rescue StandardError => e
        KAD_ENH.log("魔狼鶴演出出錯：" + e.message.to_s) rescue nil
      end
    end
    kad_enh_anime_pattern_mlt(n)
  end

  # 第三十八次修正：前半三段的眼部特寫（切入圖）改用該段出招的成員，不再固定用發動組合技的人
  def set_battle_cutin_name(cha_no)
    begin
      if @kad_chain_src == KAD_ENH::MLT_LABEL and @kad_chain != nil and $partyc.is_a?(Array) and cha_no == $partyc[@chanum.to_i]
        st = @kad_chain_stage.to_i
        mem = @btl_ani_scombo_cha
        cha_no = mem[st] if st <= 2 and mem.is_a?(Array) and mem[st].is_a?(Integer)
      end
    rescue StandardError
    end
    super(cha_no)
  end

  # 三招的氣功波分上中下同時飛向敵人
  def kad_mlt_final
    f = @battle_anime_frame
    if f == 0
      @tec_output_back = false
      @chr_cutin_flag = false
      @chr_cutin = false
      set_chr_display_out
      Audio.se_play("Audio/SE/" + "Z1 エネルギー波2")
      Audio.se_play("Audio/SE/" + "Z3 エネルギー波")
    end
    output_battle_anime(@output_anime_type, @output_anime_type_y, @btl_ani_cha_chg_no) if f <= KAD_ENH::MLT_FINAL_FRAMES
    if f >= 1 and f <= KAD_ENH::MLT_FINAL_FRAMES
      # 前端（x＋400）從畫面左邊推進，最後停在敵人身前，接著由原版傷害演出爆炸
      x = KAD_ENH::MLT_HIT_RIGHT - 400 - (KAD_ENH::MLT_FINAL_FRAMES - f) * RAY_SPEED
      # 下：四身拳氣功炮（四道細氣功波）
      pic = Cache.picture("Z3_戦闘_必殺技_エネルギー波")
      rect = Rect.new(0, 0, 400, 28)
      for k in 0..3
        @back_window.contents.blt(x, 184 + 14 * k, pic, rect)
      end
      # 上：爆裂魔光炮（綠色大氣功波）
      pic = Cache.picture("Z3_戦闘_必殺技_エネルギー波_大(緑)")
      @back_window.contents.blt(x, 86, pic, Rect.new(0, 0, 400, 92))
      # 中：操氣彈
      pic = Cache.picture("Z3_戦闘_必殺技_繰気弾")
      @back_window.contents.blt(x + 272, 120, pic, Rect.new(256, 0, 128, 128))
    end
    if f > KAD_ENH::MLT_FINAL_FRAMES
      anime_pattern_fromat
      return @battle_anime_result + 1
    end
    @battle_anime_result
  end
end

#==============================================================================
# ■ 第三十八次：Z2 達列斯(大猿) 70、史拉格(巨大化) 71 原版破圖修正
#   兩者的戰鬥圖是巨大格（192），但 Enemies 資料沒有勾「巨大敵キャラ」（屬性 23），
#   原版戰鬥時用 96 格去切 192 的圖，只畫出左上角一塊。
#   比照 ZG 版 222／223，在遊戲中（記憶體）補上屬性 23＝A，不改 Enemies 資料檔。
#   屬性 23 只當「巨大敵人」判斷用，沒有任何招式帶這個屬性，不影響傷害。
#==============================================================================
module KAD_ENH
  BIG_FIX_ENEMIES = [70, 71]
  def self.fix_big_enemies(list)
    return unless list.is_a?(Array)
    BIG_FIX_ENEMIES.each { |id|
      e = list[id]
      next if e == nil
      next unless e.name.to_s =~ /大猿|巨大化/
      r = e.element_ranks
      next if r == nil
      sz = r.respond_to?(:xsize) ? r.xsize : r.size
      next if sz <= 23
      r[23] = 1 if r[23] != 1
    }
  rescue StandardError
  end
  def self.fix_big_enemies_all
    fix_big_enemies($data_enemies)
    fix_big_enemies($temp_data_enemies)
  end
end

if defined?(Scene_Title)
  class Scene_Title < Scene_Base
    if (method_defined?(:load_database) or private_method_defined?(:load_database)) and !(method_defined?(:kad_enh_load_database38) or private_method_defined?(:kad_enh_load_database38))
      alias_method :kad_enh_load_database38, :load_database
      def load_database
        kad_enh_load_database38
        KAD_ENH.fix_big_enemies_all
      end
    end
  end
end

if defined?(KGC::LimitBreak)
  module KGC::LimitBreak
    class << self
      if method_defined?(:revise_enemy_parameters) and !method_defined?(:kad_enh_revise_enemy38)
        alias_method :kad_enh_revise_enemy38, :revise_enemy_parameters
        def revise_enemy_parameters
          kad_enh_revise_enemy38
          KAD_ENH.fix_big_enemies_all
        end
      end
    end
  end
end

#==============================================================================
# ■ 第三十八次：Z2 達列斯(大猿) 70 的能量波（圖樣 1474，效果 227）光束起點改到嘴巴
#   原版座標是照 96 格寫的；改成巨大格全身顯示後，起點落在胸前。只調這一招的發射起點。
#==============================================================================
class Scene_Db_Battle_Anime
  KAD_TARE_RAY_DX = 10
  KAD_TARE_RAY_DY = -22
  if (method_defined?(:effect_pattern) or private_method_defined?(:effect_pattern)) and !(method_defined?(:kad_enh_effect_pattern38) or private_method_defined?(:kad_enh_effect_pattern38))
    alias_method :kad_enh_effect_pattern38, :effect_pattern
    def effect_pattern(n, ray_x = 0, ray_y = 0, mirror_pattern = @attackcourse)
      begin
        if n == 227 and @attackcourse == 1 and @enedatenum == 70 and $data_enemies[70] != nil and $data_enemies[70].element_ranks[23] == 1
          ray_x += KAD_TARE_RAY_DX
          ray_y += KAD_TARE_RAY_DY
        end
      rescue StandardError
      end
      kad_enh_effect_pattern38(n, ray_x, ray_y, mirror_pattern)
    end
  end
end

#==============================================================================
# ■ 第四十次：巨大化／銀河超人變身演出「由小變大」
#   比克／青年巨大化（技能 295／296）、撒旦銀河超人變身（技能 294）：
#     集氣時＝小；第 211～274 格 小、中交替；第 275～354 格 中、大交替（越閃越快）；第 355 格起＝大。
#   解除巨大化（技能 297）反向：大 → 大、中交替 → 中、小交替 → 小。
#   交替的時間點沿用原本兩張圖交替閃爍的節奏（@effect_anime_type）。
#   小＝一般尺寸圖（巨大化解除圖／地球超人變身圖）×0.5，中＝一般尺寸圖 ×1.5，大＝變身完成的巨大圖；腳底對齊、左右置中。
#   只在這幾段變身演出中作用，不新增圖檔。
#==============================================================================
module KAD_ENH
  GROW_SMALL_RATE = 0.5    # 小＝一般尺寸圖 ×0.5
  GROW_MID_RATE = 1.5      # 中＝一般尺寸圖 ×1.5
  GROW_PIC_RE = /\A加強版_(巨大化|巨大化解除)_(ピッコロ|わかもの)\z|\A加強版_サタン(銀河化[12]|變身[12])\z/
  @grow_pics = {}
  @grow_busy = false
  class << self
    attr_accessor :grow_busy
  end

  def self.grow_register(name, bmp)
    return if bmp == nil or !name.is_a?(String)
    @grow_pics[bmp.object_id] = [bmp, name] if name =~ GROW_PIC_RE
  rescue StandardError
  end

  def self.grow_pic?(src)
    e = @grow_pics[src.object_id]
    e != nil and e[0].equal?(src)
  rescue StandardError
    false
  end

  # 目前這一格要畫哪一種：[圖名, 倍率]；不在變身演出中回傳 nil
  def self.grow_variant(sc)
    n = sc.instance_variable_get(:@kad_grow_n)
    return nil if n == nil
    i = sc.instance_variable_get(:@chanum).to_i
    act = ($cha_set_action.is_a?(Array) ? $cha_set_action[i] : nil)
    if n == 90001
      return nil unless act == 304
      small = ["加強版_サタン變身2", GROW_SMALL_RATE]
      mid = ["加強版_サタン變身2", GROW_MID_RATE]
      big = ["加強版_サタン銀河化2", 1.0]
      shrink = false
    elsif n == 90002
      id = ($partyc.is_a?(Array) ? $partyc[i] : nil)
      nm = (id == 15 ? "わかもの" : "ピッコロ")
      small = ["加強版_巨大化解除_" + nm, GROW_SMALL_RATE]
      mid = ["加強版_巨大化解除_" + nm, GROW_MID_RATE]
      big = ["加強版_巨大化_" + nm, 1.0]
      shrink = (act == 307)
    else
      return nil
    end
    f = sc.instance_variable_get(:@battle_anime_frame).to_i
    t = sc.instance_variable_get(:@effect_anime_type).to_i
    a, b, c = (shrink ? [big, mid, small] : [small, mid, big])
    if f < 211
      a
    elsif f <= 274
      (t == 0 ? a : b)
    elsif f <= 354
      (t == 0 ? b : c)
    else
      c
    end
  rescue StandardError
    nil
  end
end

class << Cache
  if method_defined?(:kad_enh_picture) and !method_defined?(:kad_enh_picture_grow40)
    alias_method :kad_enh_picture_grow40, :kad_enh_picture
    def kad_enh_picture(filename)
      bmp = kad_enh_picture_grow40(filename)
      KAD_ENH.grow_register(filename, bmp)
      bmp
    end
  end
end

class Bitmap
  alias_method :kad_enh_blt_grow40, :blt unless method_defined?(:kad_enh_blt_grow40) or private_method_defined?(:kad_enh_blt_grow40)
  def blt(x, y, src_bitmap, src_rect, opacity = 255)
    if !KAD_ENH.grow_busy and !src_bitmap.nil? and !src_rect.nil? and KAD_ENH.grow_pic?(src_bitmap)
      begin
        sc = $scene
        v = (sc != nil and sc.class.to_s == "Scene_Db_Battle_Anime") ? KAD_ENH.grow_variant(sc) : nil
        if v != nil
          pic = Cache.picture(v[0])
          w = (src_rect.width * v[1]).round
          h = (src_rect.height * v[1]).round
          dx = x + (src_rect.width - w) / 2
          dy = y + (src_rect.height - h)
          KAD_ENH.grow_busy = true
          begin
            if w == src_rect.width and h == src_rect.height
              kad_enh_blt_grow40(x, y, pic, src_rect, opacity)
            else
              stretch_blt(Rect.new(dx, dy, w, h), pic, src_rect, opacity)
            end
          ensure
            KAD_ENH.grow_busy = false
          end
          return
        end
      rescue StandardError
        KAD_ENH.grow_busy = false
      end
    end
    kad_enh_blt_grow40(x, y, src_bitmap, src_rect, opacity)
  end
end

class Scene_Db_Battle_Anime
  alias_method :kad_enh_anime_pattern_grow40, :anime_pattern unless method_defined?(:kad_enh_anime_pattern_grow40) or private_method_defined?(:kad_enh_anime_pattern_grow40)
  def anime_pattern(n)
    if n == 90001 or n == 90002
      @kad_grow_n = n
      begin
        return kad_enh_anime_pattern_grow40(n)
      ensure
        @kad_grow_n = nil
      end
    end
    kad_enh_anime_pattern_grow40(n)
  end
end

#==============================================================================
# ■ 第四十二次：組合技表單 成員改為「雙欄 3 列」（一頁最多 6 人）
#   只改組合技表單（Scene_Db_Scombo_Menu）右側詳細欄「成員」區的畫法：
#   原版每頁 3 人、每人一整列；改為左右兩欄、各 3 列，頭像／卡片／招式名稱等縮成 0.75 倍。
#   做法：每頁人數改 6；畫成員區時，把原本第 0～5 列的貼圖位置換算到雙欄位置並縮小貼上。
#   上方捲軸、組合技名稱、使用次數，以及「詳細說明」模式（X 鍵）不受影響。
#   組合技的發動條件、資料、存檔都不變。
#==============================================================================
module KAD_ENH
  SCM_PER_PAGE = 6
  SCM_SCALE = 0.75
  SCM_TOP = 58        # 原版成員區第一列的 y（Scombo_makiy + Scombo_makitochaaki_y）
  SCM_LEFT = 32       # 原版成員區的 x（Scombo_makix + Scombo_makitochaaki_x）
  SCM_ROW = 134       # 原版每列高度（Scombo_chayy）
  SCM_COLX = [4, 171] # 雙欄左緣
  SCM_COLW = 163      # 每欄寬度
  SCM_NAME_Y = 96     # 招式名稱移到該格的「次數」下一行（縮小後的位置）
  class << self
    attr_accessor :scm_target, :scm_text, :scm_text_len
  end
end

class Scene_Db_Scombo_Menu
  # 記下文字圖的實際字數（文字圖寬度固定 248，只有前 16×字數 點有字）
  def output_mozi(mozi, *args)
    r = super(mozi, *args)
    begin
      if !KAD_ENH.scm_target.nil?
        KAD_ENH.scm_text = $tec_mozi
        KAD_ENH.scm_text_len = mozi.to_s.split(//u).size
      end
    rescue StandardError
    end
    r
  end

  if (method_defined?(:output_status) or private_method_defined?(:output_status)) and !(method_defined?(:kad_enh_output_status42) or private_method_defined?(:kad_enh_output_status42))
    alias_method :kad_enh_output_status42, :output_status
    def output_status(*args)
      @chaput_max = KAD_ENH::SCM_PER_PAGE
      tgt = nil
      begin
        if @window_state == 1 and @scombo_putmode == 0 and @status_window != nil
          tgt = @status_window.contents
        end
      rescue StandardError
        tgt = nil
      end
      KAD_ENH.scm_target = tgt
      begin
        kad_enh_output_status42(*args)
      ensure
        KAD_ENH.scm_target = nil
      end
    end
  end
end

class Bitmap
  alias_method :kad_enh_blt_scm42, :blt unless method_defined?(:kad_enh_blt_scm42) or private_method_defined?(:kad_enh_blt_scm42)
  def blt(x, y, src_bitmap, src_rect, opacity = 255)
    t = KAD_ENH.scm_target
    if !t.nil? and t.equal?(self) and !src_bitmap.nil? and !src_rect.nil? and y >= KAD_ENH::SCM_TOP - 8
      begin
        r = (y - (KAD_ENH::SCM_TOP - 8)) / KAD_ENH::SCM_ROW
        return if r >= KAD_ENH::SCM_PER_PAGE   # 原版也是畫在視窗外（看不到）的部分
        s = KAD_ENH::SCM_SCALE
        xl = x - KAD_ENH::SCM_LEFT
        yl = y - (KAD_ENH::SCM_TOP + r * KAD_ENH::SCM_ROW)
        col = r / 3
        row = r % 3
        nx = KAD_ENH::SCM_COLX[col] + (xl * s).round
        ny = KAD_ENH::SCM_TOP + row * KAD_ENH::SCM_ROW + (yl * s).round
        sr = src_rect
        tx = KAD_ENH.scm_text
        if !tx.nil? and tx.equal?(src_bitmap) and KAD_ENH.scm_text_len.is_a?(Integer)
          # 文字：只取有字的寬度
          tw = 16 * KAD_ENH.scm_text_len + 8
          sr = Rect.new(src_rect.x, src_rect.y, tw, src_rect.height) if tw < src_rect.width
          if xl >= 90
            # 招式名稱：移到該格「次數」的下一行，從該欄左緣開始
            nx = KAD_ENH::SCM_COLX[col]
            ny = KAD_ENH::SCM_TOP + row * KAD_ENH::SCM_ROW + KAD_ENH::SCM_NAME_Y
          end
        end
        w = (sr.width * s).round
        h = (sr.height * s).round
        lim = KAD_ENH::SCM_COLX[col] + KAD_ENH::SCM_COLW - nx   # 不超過該欄右緣（太長時橫向壓縮）
        w = lim if w > lim and lim > 0
        return if w <= 0 or h <= 0
        stretch_blt(Rect.new(nx, ny, w, h), src_bitmap, sr, opacity)
        return
      rescue StandardError
      end
    end
    kad_enh_blt_scm42(x, y, src_bitmap, src_rect, opacity)
  end
end

#==============================================================================
# ■ 第四十三次：變身型態也能使用組合技（不論變身前後）
#   配對：悟空 3／超賽悟空 14、悟飯 5／超賽悟飯 18（含超賽2、超賽大猿、超賽2大猿）、
#         貝吉塔 12／19、特蘭克斯 17／20、未來悟飯 25／26、巴達克 16／32。
#   做法：組合技表讀完（含撒旦各列）之後，把每一列中屬於上述配對的成員，換成另一型態，
#         各種換法都補一列（成員、招式、星數、熟練度、條件都相同；表中已有相同寫法的不重複加）。
#   演出：比照撒旦頂替——演出期間把成員暫時當成「原列的型態」來決定站位與分支（不會因為編號不同而出錯），
#         人物圖改畫實際的型態（超賽等）。大猿／巨大化本來就是同一角色，照原本規則。
#   整體分配：這些列視同原版（人數多優先 → 原版先於撒旦版 → 原本順序）；含撒旦的列仍算撒旦版。
#==============================================================================
module KAD_ENH
  FORM_PAIR43 = {3 => 14, 14 => 3, 5 => 18, 18 => 5, 12 => 19, 19 => 12, 17 => 20, 20 => 17, 25 => 26, 26 => 25, 16 => 32, 32 => 16}

  # 第五十次：Array#combination 的替代（RGSS2 的 Ruby 1.8.1 沒有）；順序與 combination 相同
  def self.combos(list, r)
    out = []
    return out if r <= 0 or r > list.size
    combos_rec(list, r, 0, [], out)
    out
  end

  def self.combos_rec(list, r, start, cur, out)
    if cur.size == r
      out.push(cur.dup)
      return
    end
    i = start
    while i < list.size
      cur.push(list[i])
      combos_rec(list, r, i + 1, cur, out)
      cur.pop
      i += 1
    end
  end
  @form_combo_rows = {}
  class << self
    attr_accessor :form_combo_rows
  end

  def self.add_form_combos
    return unless $scombo_no.is_a?(Array) and $scombo_cha.is_a?(Array) and $scombo_count.is_a?(Integer)
    @form_combo_rows = {}
    @satan_combo_rows = {} unless @satan_combo_rows.is_a?(Hash)
    n0 = $scombo_count
    seen = {}
    for x in 0..n0
      mem = $scombo_cha[x]; tec = $scombo_flag_tec[x]
      next if mem == nil or tec == nil
      mem = arr(mem).map { |v| v.to_i }; tec = arr(tec).map { |v| v.to_i }
      next if mem.size != tec.size
      seen[[$scombo_no[x].to_i, mem.zip(tec).sort].inspect] = true
    end
    added = 0
    for x in 0..n0
      no = $scombo_no[x].to_i
      mem = $scombo_cha[x]; tec = $scombo_flag_tec[x]
      next if mem == nil or tec == nil
      mem = arr(mem).map { |v| v.to_i }; tec = arr(tec).map { |v| v.to_i }
      next if mem.size != tec.size or mem.size < 2
      idx = (0...mem.size).select { |i| FORM_PAIR43[mem[i]] != nil }
      next if idx.empty?
      src_map = @form_combo_rows[[no, mem]]   # 來源列本身若也是補上的列，演出對應要接續回最原始的型態
      sat_m = @satan_combo_rows[[no, mem]]
      for r in 1..idx.size
        KAD_ENH.combos(idx, r).each do |cmb|   # 第五十次：RGSS2（Ruby 1.8.1）沒有 Array#combination
          nm = mem.dup
          cmb.each { |i| nm[i] = FORM_PAIR43[mem[i]] }
          next if nm.uniq.size < nm.size
          key = [no, nm.zip(tec).sort].inspect
          next if seen[key]
          seen[key] = true
          map = {}
          cmb.each do |i|
            orig = mem[i]
            orig = src_map[orig] if src_map.is_a?(Hash) and src_map[orig] != nil
            map[nm[i]] = orig unless nm[i] == orig
          end
          if src_map.is_a?(Hash)
            src_map.each { |real, anim| map[real] = anim if nm.include?(real) and !map.has_key?(real) }
          end
          $scombo_count += 1
          i = $scombo_count
          $scombo_no[i] = $scombo_no[x]
          $scombo_get_flag[i] = $scombo_get_flag[x]
          $scombo_new_flag[i] = $scombo_new_flag[x]
          $scombo_cha_count[i] = $scombo_cha_count[x]
          $scombo_cha[i] = nm
          $scombo_flag_tec[i] = tec.dup
          $scombo_skill_level_num[i] = arr($scombo_skill_level_num[x]).map { |v| v.to_i }
          $scombo_card_attack_num[i] = arr($scombo_card_attack_num[x]).map { |v| v.to_i }
          $scombo_card_gard_num[i] = arr($scombo_card_gard_num[x]).map { |v| v.to_i }
          $scombo_chk_flag[i] = $scombo_chk_flag[x]
          $scombo_chk_flag_no[i] = $scombo_chk_flag_no[x]
          $scombo_chk_flag_process[i] = $scombo_chk_flag_process[x]
          $scombo_chk_flag_value[i] = $scombo_chk_flag_value[x]
          $scombo_chk_flag_ssaiya[i] = $scombo_chk_flag_ssaiya[x] if $scombo_chk_flag_ssaiya.is_a?(Array)
          $scombo_chk_flag_ssaiya_cha[i] = $scombo_chk_flag_ssaiya_cha[x] if $scombo_chk_flag_ssaiya_cha.is_a?(Array)
          $scombo_chk_flag_ssaiya_put[i] = $scombo_chk_flag_ssaiya_put[x] if $scombo_chk_flag_ssaiya_put.is_a?(Array)
          $scombo_chk_flag_oozaru_put[i] = $scombo_chk_flag_oozaru_put[x]
          $scombo_chk_scenario_progress[i] = $scombo_chk_scenario_progress[x]
          $scombo_renban[i] = i if $scombo_renban.is_a?(Array)   # 連番＝本列（直接指定位置，不用 <<，避免與表長度差一格）
          @form_combo_rows[[no, nm]] = map unless map.empty?
          @satan_combo_rows[[no, nm]] = sat_m if sat_m != nil
          added += 1
        end
      end
    end
    $scombo_renban = (0..($scombo_count + 1)).to_a if $scombo_renban.is_a?(Array)   # 比照撒旦同名列的做法：連番＝列號
    log("變身型態組合技列已補 " + added.to_s + " 列") rescue nil
  rescue StandardError => e
    log("變身型態組合技列補入失敗 " + e.message.to_s) rescue nil
  end

  # 演出時：本次組合技若是補上的變身型態列，回傳 {實際型態編號 => 演出用型態編號}
  class << self
    alias_method :kad_enh_combo_swap_for43, :combo_swap_for unless method_defined?(:kad_enh_combo_swap_for43)
    def combo_swap_for(scene)
      begin
        if scene.instance_variable_get(:@scombo_flag) == true and @form_combo_rows.is_a?(Hash) and !@form_combo_rows.empty? and $cha_set_action.is_a?(Array)
          mem = $tmp_btl_ani_scombo_cha
          if mem.is_a?(Array) and !mem.empty?
            no = $cha_set_action[scene.instance_variable_get(:@chanum).to_i].to_i - 10
            m = @form_combo_rows[[no, mem.map { |v| v.to_i }]]
            return m.dup if m.is_a?(Hash) and !m.empty?
          end
        end
      rescue StandardError
      end
      kad_enh_combo_swap_for43(scene)
    end
  end
end

module Share
  alias_method :kad_enh_set_scombo_form43, :set_scombo unless method_defined?(:kad_enh_set_scombo_form43) or private_method_defined?(:kad_enh_set_scombo_form43)
  def set_scombo(*args)
    r = kad_enh_set_scombo_form43(*args)
    KAD_ENH.add_form_combos
    r
  end
end

# 第四十三次：變身型態列的切入圖（眼部特寫）也改用實際型態
module Share
  alias_method :kad_enh_cutin_form43, :set_battle_cutin_name unless method_defined?(:kad_enh_cutin_form43) or private_method_defined?(:kad_enh_cutin_form43)
  def set_battle_cutin_name(cha_no)
    begin
      sp = KAD_ENH.swap_pic
      if sp.is_a?(Hash) and sp[cha_no].is_a?(Integer) and KAD_ENH::FORM_PAIR43[sp[cha_no]] != nil
        cha_no = sp[cha_no]
      end
    rescue StandardError
    end
    kad_enh_cutin_form43(cha_no)
  end
end

#==============================================================================
# ■ 第四十三次：組合技表單（一覽）同一種組合技只列一次
#   原版表單每一種寫法列一項（同一組合技會重複出現）。預設排序（變數358＝0）時改為每種組合技只列一次；
#   右側成員區顯示的寫法依序挑：成員都在目前隊伍 → 原版寫法（不含撒旦、非變身補列）→ 表中最前面。
#   自訂排序（變數358＝1）時維持原版（排序表需要每一列）。只影響顯示，不影響發動。
#==============================================================================
class Scene_Db_Scombo_Menu
  if (method_defined?(:get_technique) or private_method_defined?(:get_technique)) and !(method_defined?(:kad_enh_get_technique43) or private_method_defined?(:kad_enh_get_technique43))
    alias_method :kad_enh_get_technique43, :get_technique
    def get_technique(*args)
      r = kad_enh_get_technique43(*args)
      begin
        if $game_variables[358] == 0 and @scombo_cha_no.is_a?(Array) and !@scombo_cha_no.empty?
          fr = KAD_ENH.form_combo_rows
          party = ($partyc.is_a?(Array) ? $partyc : [])
          order = []
          best = {}
          @scombo_cha_no.each do |x|
            next unless x.is_a?(Integer)
            no = $scombo_no[x].to_i
            mem = KAD_ENH.arr($scombo_cha[x]).map { |v| v.to_i }
            score = [(mem.all? { |c| party.include?(c) } ? 0 : 1),
                     (mem.include?(KAD_ENH::SATAN) ? 1 : 0),
                     ((fr.is_a?(Hash) and fr.has_key?([no, mem])) ? 1 : 0),
                     x]
            if best[no] == nil
              order.push(no)
              best[no] = [score, x]
            elsif (score <=> best[no][0]) < 0
              best[no] = [score, x]
            end
          end
          @scombo_cha_no = order.map { |no| best[no][1] }
          @scombo_cha_num = @scombo_cha_no.size
        end
      rescue StandardError
      end
      r
    end
  end
end

#==============================================================================
# ■ 第四十四次：升級時 HP／KI 補滿到新等級的上限（戰鬥不能者一併復活）
#   適用：戰鬥結算、修行、劇情事件給經驗值等所有「經驗值增加而升級」的情況。
#   不適用：F5 選單直接改等級／經驗值；超級賽亞人變身時同步經驗值（原版會沿用變身前的 HP／KI）。
#==============================================================================
module KAD_ENH
  @lvheal_skip = 0
  class << self
    attr_accessor :lvheal_skip
  end

  def self.lvheal_revive(actor_id)
    begin
      if $partyc.is_a?(Array)
        i = $partyc.index(actor_id)
        if i != nil
          $chadead[i] = false if $chadead.is_a?(Array) and $chadead[i] == true
          $chadeadchk[i] = false if $chadeadchk.is_a?(Array) and $chadeadchk[i] == true
        end
      end
      $full_chadead[actor_id] = false if $full_chadead.is_a?(Array) and $full_chadead[actor_id] == true
    rescue StandardError
    end
  end

  class << self
    alias_method :kad_enh_menu_set44, :menu_set unless method_defined?(:kad_enh_menu_set44)
    def menu_set(*args)
      @lvheal_skip = @lvheal_skip.to_i + 1
      begin
        kad_enh_menu_set44(*args)
      ensure
        @lvheal_skip = @lvheal_skip.to_i - 1
      end
    end
  end
end

class Game_Actor
 if method_defined?(:change_exp) or method_defined?(:kad_enh_change_exp44)
  alias_method :kad_enh_change_exp44, :change_exp unless method_defined?(:kad_enh_change_exp44)
  def change_exp(exp, show)
    last_lv = @level
    r = kad_enh_change_exp44(exp, show)
    begin
      if last_lv != nil and @level != nil and @level > last_lv and KAD_ENH.lvheal_skip.to_i <= 0
        self.hp = maxhp
        self.mp = maxmp
        KAD_ENH.lvheal_revive(@actor_id)
      end
    rescue StandardError
    end
    r
  end
 end
end

module Share
  alias_method :kad_enh_onoff_ssj_lvheal44, :on_off_super_saiyazin unless method_defined?(:kad_enh_onoff_ssj_lvheal44) or private_method_defined?(:kad_enh_onoff_ssj_lvheal44)
  def on_off_super_saiyazin(*args)
    KAD_ENH.lvheal_skip = KAD_ENH.lvheal_skip.to_i + 1
    begin
      kad_enh_onoff_ssj_lvheal44(*args)
    ensure
      KAD_ENH.lvheal_skip = KAD_ENH.lvheal_skip.to_i - 1
    end
  end
end

#==============================================================================
# ■ 第四十五次：我方巨大角色在所有演出中維持同一個大小
#   1. 我方大猿（各種型態）、巨大化（比克、青年）、銀河超人撒旦：出招、普通攻擊、組合技、被攻擊，
#      一律和敵方大猿同尺寸（＝巨大格 192 的圖原尺寸；一般尺寸圖一律放大 2 倍）。
#      原本：出招時大猿只放大到一般尺寸、巨大化 1.5 倍；被攻擊時巨大化再放大 1.5 倍。
#   2. 我方有巨大角色時，一般體型的敵人照舊縮成 25%。
#   3. 組合技有巨大成員時，同場一般成員改縮成 0.25 倍（與一般敵人同比例；原 0.4 倍）。
#==============================================================================
module KAD_ENH
  COMBO_NORMAL_RATE45 = 0.25
  # 銀河超人撒旦專用的特殊姿勢圖（正面、S4、四身拳分身、界王拳／復仇標槍火焰衝刺）：與身體同比例放大 2 倍
  # 身體周圍的集氣光（氣を溜める系列）：我方巨大角色單獨出招時跟著身體放大 2 倍（全畫面的大光不放大）
  AURA_SCALE45 = true
  AURA45_RE = /\A(Z[123G]_|DB3_)?戦闘_必殺技_気を溜める[0-9]?(\((青|緑|赤|黄)\))?\z/
  SAT_BIG45_RE = /\A加強版_(戦闘_サタン(正面|S4大)\(銀河\)|撒旦四身拳\(銀河\)|撒旦(界王拳|界王拳綠|復仇標槍)\(銀河\)|大猿界王拳(\(超大猿\))?)\z/
  class << self
    alias_method :kad_enh_zoom_register45, :zoom_register unless method_defined?(:kad_enh_zoom_register45)
    def zoom_register(name, bmp)
      if bmp != nil and name.is_a?(String) and name =~ SAT_BIG45_RE
        @zoom_kind[bmp.object_id] = [bmp, :sat45, name]
        return
      end
      if bmp != nil and name.is_a?(String) and name =~ AURA45_RE
        @zoom_kind[bmp.object_id] = [bmp, :aura45, name]
        return
      end
      kad_enh_zoom_register45(name, bmp)
    rescue StandardError
    end
  end
  class << self
    alias_method :kad_enh_zoom_for45, :zoom_for unless method_defined?(:kad_enh_zoom_for45)
    def zoom_for(src, rect)
      return nil if src.nil? or rect.nil?
      ent = @zoom_kind[src.object_id]
      return kad_enh_zoom_for45(src, rect) unless ent != nil and ent[0].equal?(src)
      sc = $scene
      return nil unless sc != nil and sc.class.to_s == "Scene_Db_Battle_Anime"
      w = rect.width
      h = rect.height
      combo = (sc.instance_variable_get(:@scombo_flag) == true)
      case ent[1]
      when :ape
        return nil unless w == 96 and h >= 96 and h <= 128
        return nil if combo and ape_only_combo?(sc)
        return 2.0
      when :g96
        return nil unless w == 96 and h >= 96 and h <= 128
        return 2.0
      when :g192
        return nil
      when :sat45
        return 2.0 if (w == 96 and h == 96) or (w == 236 and h == 122)
        return nil
      when :aura45
        return nil unless AURA_SCALE45 and !combo and w <= 256 and h <= 320
        return nil unless sc.instance_variable_get(:@attackcourse) == 0 and $partyc.is_a?(Array)
        return nil unless big_form?($partyc[sc.instance_variable_get(:@chanum).to_i])
        return 2.0
      when :party
        return nil unless w == 96 and h == 96 and combo
        return nil if ape_only_combo?(sc)
        return COMBO_NORMAL_RATE45 if party_big_on_screen?
        return nil
      end
      kad_enh_zoom_for45(src, rect)
    rescue StandardError
      nil
    end
  end
end

# 撒旦出招一律播 Z3 版演出，但 Z1／Z2／ZG 章節讀到的是該章節字首的圖名（例如 Z1_戦闘_必殺技_界王拳），
# 撒旦替換表只登記了 Z3_ 的圖名，以致這些章節的撒旦界王拳、四身拳會出現悟空、天津飯。
# 撒旦出招時，若圖名的 Z3_ 版本在替換表中，先改用 Z3_ 圖名再交給替換程序。
class << Cache
  alias_method :kad_enh_picture_satpfx45, :picture unless method_defined?(:kad_enh_picture_satpfx45) or private_method_defined?(:kad_enh_picture_satpfx45)
  def picture(filename)
    begin
      if KAD_ENH.sat_sid != nil and filename.is_a?(String) and filename =~ /\A(Z1|Z2|ZG)_(.+)\z/
        z3 = "Z3_" + $2
        if KAD_ENH::SAT_BIGPIC[filename] == nil and (KAD_ENH::SAT_BIGPIC[z3] != nil or z3 == KAD_ENH::SAT_FOUR)
          return kad_enh_picture_satpfx45(z3)
        end
      end
    rescue StandardError
    end
    kad_enh_picture_satpfx45(filename)
  end
end

# 第四十五次：部分原版演出直接用角色名稱讀圖（例：狼牙風風拳的殘影、超能力攻擊），
# 撒旦變身後仍讀到一般撒旦的圖，造成演出中途變回一般尺寸。撒旦已變身時，這類讀圖改用目前型態的圖。
class << Cache
  alias_method :kad_enh_picture_satstg45, :picture unless method_defined?(:kad_enh_picture_satstg45) or private_method_defined?(:kad_enh_picture_satstg45)
  def picture(filename)
    begin
      if filename.is_a?(String) and filename =~ /\A(?:Z1_|Z2_|Z3_|ZG_|加強版_)戦闘_(必殺技_)?サタン\z/
        st = KAD_ENH.satan_stage
        if st > 0 and $scene != nil and $scene.class.to_s == "Scene_Db_Battle_Anime"
          nm = "加強版_戦闘_" + ($1 != nil ? "必殺技_" : "") + (st == 2 ? KAD_ENH::SATAN_PIC_MID : KAD_ENH::SATAN_PIC_SMALL)
          return kad_enh_picture_satstg45(nm) if KAD_ENH.satan_pic_ok?(nm)
        end
      end
    rescue StandardError
    end
    kad_enh_picture_satstg45(filename)
  end
end

#==============================================================================
# ■ 第四十五次：大猿悟空的界王拳火焰衝刺圖
#   原版 Z2／Z3／ZG 版界王拳的火焰衝刺圖畫的是人形悟空；大猿悟空（含超賽大猿）使用時改用大猿版。
#   單獨出招、或組合技成員中有大猿悟空時才替換；圖與身體同比例放大 2 倍（見 SAT_BIG45_RE）。
#   組合技中的悟空若被撒旦頂替，照原本撒旦的替換規則。
#==============================================================================
module KAD_ENH
  APE_KK_RE = /\A(Z1|Z2|Z3|ZG)_戦闘_必殺技_界王拳(\(超悟空\))?\z/
  APE_KK_PIC = {3 => "加強版_大猿界王拳", 14 => "加強版_大猿界王拳(超大猿)"}
  def self.ape_kk_actor(sc)
    return nil unless sc != nil and sc.class.to_s == "Scene_Db_Battle_Anime"
    return nil unless sc.instance_variable_get(:@attackcourse) == 0 and $partyc.is_a?(Array)
    if sc.instance_variable_get(:@scombo_flag) == true
      mem = sc.instance_variable_get(:@btl_ani_scombo_cha)
      return nil unless mem.is_a?(Array)
      for c in [14, 3]
        return c if mem.include?(c) and oozaru?(c)
      end
      return nil
    end
    c = $partyc[sc.instance_variable_get(:@chanum).to_i]
    (APE_KK_PIC[c] != nil and oozaru?(c)) ? c : nil
  rescue StandardError
    nil
  end
end

class << Cache
  alias_method :kad_enh_picture_apekk45, :picture unless method_defined?(:kad_enh_picture_apekk45) or private_method_defined?(:kad_enh_picture_apekk45)
  def picture(filename)
    begin
      if filename.is_a?(String) and filename =~ KAD_ENH::APE_KK_RE
        c = KAD_ENH.ape_kk_actor($scene)
        if c != nil
          nm = KAD_ENH::APE_KK_PIC[c]
          return kad_enh_picture_apekk45(nm) if nm != nil and KAD_ENH.satan_pic_ok?(nm)
        end
      end
    rescue StandardError
    end
    kad_enh_picture_apekk45(filename)
  end
end

#==============================================================================
# ■ 第四十五次：大猿悟飯「爆裂衝擊」最後一擊的圖改為站立揮拳
#   原本借用必殺技圖第 18 格（縮成一團的小圖）；大猿（含超賽大猿）使用時改畫一般圖第 1 格（站立揮拳）。
#==============================================================================
module KAD_ENH
  APE_GOHAN_RUSH_LABEL = 62     # 爆裂ラッシュ（招式 52）
  APE_GOHAN_RUSH_ROW = 18
  APE_GOHAN_RUSH_TO = 1
  def self.ape_rush_swap(src, rect)
    return nil if src.nil? or rect.nil?
    return nil unless rect.x == 0 and rect.width == 96 and rect.height == 96 and rect.y == APE_GOHAN_RUSH_ROW * 96
    ent = @zoom_kind[src.object_id]
    return nil unless ent != nil and ent[0].equal?(src) and ent[1] == :ape
    nm = ent[2].to_s
    return nil unless nm.include?("戦闘_必殺技_") and nm.include?("ゴハン")
    sc = $scene
    return nil unless sc != nil and sc.class.to_s == "Scene_Db_Battle_Anime"
    return nil unless sc.instance_variable_get(:@attackcourse) == 0 and sc.instance_variable_get(:@scombo_flag) != true
    return nil unless $cha_set_action.is_a?(Array) and $cha_set_action[sc.instance_variable_get(:@chanum).to_i] == APE_GOHAN_RUSH_LABEL
    n2 = nm.sub("戦闘_必殺技_", "戦闘_").sub(/_未来\z/, "")
    return nil unless satan_pic_ok?(n2)
    [Cache.picture(n2), Rect.new(0, APE_GOHAN_RUSH_TO * 96, 96, 96)]
  rescue StandardError
    nil
  end
end

class Bitmap
  alias_method :kad_enh_blt_aperush45, :blt unless method_defined?(:kad_enh_blt_aperush45) or private_method_defined?(:kad_enh_blt_aperush45)
  def blt(x, y, src_bitmap, src_rect, opacity = 255)
    begin
      sw = KAD_ENH.ape_rush_swap(src_bitmap, src_rect)
      return kad_enh_blt_aperush45(x, y, sw[0], sw[1], opacity) if sw != nil
    rescue StandardError
    end
    kad_enh_blt_aperush45(x, y, src_bitmap, src_rect, opacity)
  end
end

#==============================================================================
# ■ 第四十六次：大猿變身在演出被快速跳過時也一定完成
#   原版在戰鬥演出結束後，以「行動角色對應的編號」呼叫大猿變身；這個編號是迴圈內共用的變數，
#   同一回合前面若有人做過超賽變身或原版大猿變身，新加入的大猿角色（悟空、貝吉塔、特南克斯、巴達克、
#   未來悟飯及超賽型態）會沿用到前一個人的編號，變成去變身別人；這時只能靠演出本身把大猿打開，
#   而變身演出中段是大猿／原形交替閃爍，若剛好在「原形」那一格跳過，就會停在沒變身的狀態。
#   改為：大猿變身招式的演出一結束（含快速跳過），立刻直接替出招的角色完成變身，不再交給後段處理。
#==============================================================================
class Scene_Db_Battle_Anime
  alias_method :kad_enh_battle_start_ape46, :battle_start unless method_defined?(:kad_enh_battle_start_ape46) or private_method_defined?(:kad_enh_battle_start_ape46)
  def battle_start(*args)
    begin
      kad_enh_battle_start_ape46(*args)
    ensure
      begin
        if @attackcourse == 0 and @scombo_flag != true and @tec_oozaru == true and $partyc.is_a?(Array)
          i = @chanum.to_i
          a = $partyc[i]
          idx = KAD_ENH::OOZ_ALL[a]
          if idx != nil and [61, 261, 272, 280, 288].include?($cha_set_action[i])
            keep = KAD_ENH.cur_actor
            KAD_ENH.cur_actor = a
            begin
              on_off_oozaru(idx, 0)
            ensure
              KAD_ENH.cur_actor = keep
            end
            $cha_bigsize_on[i] = true if $cha_bigsize_on.is_a?(Array) and KAD_ENH.oozaru?(a)
            @tec_oozaru = false if KAD_ENH.oozaru?(a)
          end
        end
      rescue StandardError
      end
    end
  end
end

#==============================================================================
# ■ 第四十六次：變身後才有的必殺技開放給變身前的型態
#   悟空 3：超級龜派氣功(26)、超級龜派氣功(ZG,27)；悟飯 5：激烈魔閃光(53)、親子龜派氣功(54)；
#   貝吉塔 12：終極閃光(130)；巴達克 16：靈魂加農炮(155)；未來悟飯 25：(242)。
#   加進 GRANT_SKILLS（開局解鎖、地圖上定期補回、大猿型態的招式表都依這張表），舊存檔進地圖後自動學會。
#   組合技：第四十三次已補上變身前型態的寫法，學會招式後即可發動。
#==============================================================================
module KAD_ENH
  BASE_FORM_SKILLS46 = {3 => [26, 27], 5 => [53, 54], 12 => [130], 16 => [155], 25 => [242]}
  BASE_FORM_SKILLS46.each do |a, list|
    cur = (GRANT_SKILLS[a] || [])
    GRANT_SKILLS[a] = cur + list.reject { |s| cur.include?(s) }
  end
end

#==============================================================================
# ■ 第四十六次：變身前的型態使用上述招式時，特寫大圖改用黑髮版
#   原版特寫是超級賽亞人（金髮）；實際出招的是變身前的型態時改畫黑髮版（加強版_黒髪_*.png）。
#   單獨出招看出招的角色；組合技看成員（變身前的型態在場、且同一角色的變身型態不在場）。
#   巴達克改用 Z2 版一般型態的特寫（原版就有的圖）。沒裝新圖檔時照原圖，不會當機。
#   撒旦頂替時不換（照撒旦的規則）。
#==============================================================================
module KAD_ENH
  BLACK46_PFX = "加強版_黒髪_"
  BLACK46_RULES = [
    [/\AZ3_必殺技_超カメハメ波\(悟空(_ボロボロ|_さらにボロボロ|_バトルスーツ)?\)\z/, 3, 14],
    [/\AZG_必殺技_超カメハメ波[12]\(悟空(_ボロボロ|_さらにボロボロ|_バトルスーツ)?\)\z/, 3, 14],
    [/\AZG_必殺技_激烈魔閃光1\(悟飯\)(_赤道着)?\z/, 5, 18],
    [/\AZG_必殺技_激烈魔閃光2\(悟飯\)(_赤道着|_修正なし)?\z/, 5, 18],
    [/\AZ3_必殺技_親子カメハメ波\(ゴハンのみ\)(_赤道着)?\z/, 5, 18],
    [/\AZG_必殺技_ファイナルフラッシュ\((発動)\)_ベジータ\z/, 12, 19],
    [/\AZG_必殺技_ファイナルフラッシュ\(溜め\)_ベジータ\(気\)\z/, 12, 19]
  ]
  BLACK46_DIRECT = {
    "Z3_必殺技_スピリッツキャノン(バーダック超)スカウター有り" => [16, 32, "Z2_必殺技_スピリッツキャノン(バーダック)スカウター有り"],
    "Z3_必殺技_スピリッツキャノン(バーダック超)" => [16, 32, "Z2_必殺技_スピリッツキャノン(バーダック)"]
  }
  # 悟空＋悟飯同框的親子龜派氣功：依兩人各自是否為變身前型態選圖
  BLACK46_PAIR_RE = /\AZ3_必殺技_親子カメハメ波(_悟空(通常|ボロ|さらにボロ|バトル)、悟飯(通常|赤))?\z/
  BLACK46_PAIR_PFX = {[true, false] => "加強版_黒髪悟空_", [false, true] => "加強版_黒髪悟飯_", [true, true] => "加強版_黒髪両方_"}
  # 悟空＋巴達克同框的靈魂龜派氣功
  BLACK46_PAIR2_RE = /\AZ3_必殺技_親子カメハメ波_悟空(通常|ボロボロ|さらにボロボロ|バトルスーツ)、バーダック\z/
  BLACK46_PAIR2_PFX = {[true, false] => "加強版_黒髪悟空_", [false, true] => "加強版_黒髪バーダック_", [true, true] => "加強版_黒髪両方_"}

  # 目前演出中「實際」出招的角色編號（單獨出招：出招者；組合技：全部成員）
  def self.black46_members(sc)
    return nil unless sc != nil and sc.class.to_s == "Scene_Db_Battle_Anime"
    return nil unless sc.instance_variable_get(:@attackcourse) == 0 and $partyc.is_a?(Array)
    if sc.instance_variable_get(:@scombo_flag) == true
      mem = $tmp_btl_ani_scombo_cha
      return nil unless mem.is_a?(Array) and !mem.empty?
      return mem.map { |v| v.to_i }
    end
    c = $partyc[sc.instance_variable_get(:@chanum).to_i]
    sp = swap_pic
    c = sp[c] if sp.is_a?(Hash) and sp[c] != nil
    c == nil ? nil : [c.to_i]
  rescue StandardError
    nil
  end

  def self.black46_base?(mem, base, ssj)
    mem.include?(base) and !mem.include?(ssj)
  end

  def self.black46_name(filename)
    return nil unless filename.is_a?(String)
    d = BLACK46_DIRECT[filename]
    rule = nil
    unless d
      if filename =~ BLACK46_PAIR_RE or filename =~ BLACK46_PAIR2_RE
        mem = black46_members($scene)
        return nil if mem == nil or mem.include?(SATAN)   # 撒旦頂替其中一人時整張改用撒旦版，不換
        if filename =~ BLACK46_PAIR2_RE
          pf = BLACK46_PAIR2_PFX[[black46_base?(mem, 3, 14), black46_base?(mem, 16, 32)]]
        else
          pf = BLACK46_PAIR_PFX[[black46_base?(mem, 3, 14), black46_base?(mem, 5, 18)]]
        end
        return pf == nil ? nil : pf + filename
      end
      rule = BLACK46_RULES.find { |r| filename =~ r[0] }
      return nil if rule == nil
    end
    mem = black46_members($scene)
    return nil if mem == nil
    if d
      return black46_base?(mem, d[0], d[1]) ? d[2] : nil
    end
    black46_base?(mem, rule[1], rule[2]) ? BLACK46_PFX + filename : nil
  rescue StandardError
    nil
  end
end

class << Cache
  alias_method :kad_enh_picture_black46, :picture unless method_defined?(:kad_enh_picture_black46) or private_method_defined?(:kad_enh_picture_black46)
  def picture(filename)
    begin
      nm = KAD_ENH.black46_name(filename)
      return kad_enh_picture_black46(nm) if nm != nil and KAD_ENH.satan_pic_ok?(nm)
    rescue StandardError
    end
    kad_enh_picture_black46(filename)
  end
end

#==============================================================================
# ■ 第四十六次：變身前後互用招式／組合技時，人物圖用正確型態、正確動作
#   演出是照「另一型態」的圖組格子寫的（例如超賽巴達克的招式由一般巴達克使出），
#   但兩種型態的圖組格子並不一一對應（一般巴達克第 9～15 格是悟空或空白、一般貝吉塔有幾格是金髮、
#   悟空兩型態後段格子的姿勢錯開、一般悟飯有幾格空白），會畫出別的角色或錯的姿勢。
#   改法：這種情況下改用補好的圖組（加強版_<實際型態圖組>_動作_<演出型態圖組>.png）：
#   姿勢相同的格子照原圖；格子錯開的改用同型態同姿勢的格子；沒有對應姿勢的格子為新畫的正確髮色版。
#   適用：組合技中換成另一型態的成員（第四十三次的變身型態寫法，兩個方向都含），
#         以及一般型態單獨使出第四十六次開放的招式。其餘演出（含變身演出）不變。沒裝圖檔時照原圖。
#==============================================================================
module KAD_ENH
  FORM_SHEET46_PFX = "加強版_"
  FORM_SHEET46_MID = "_動作_"
  @form_sheet46_busy = false
  class << self
    attr_accessor :form_sheet46_busy
  end

  # 回傳 [實際角色, 演出型態角色]；不需要換圖組時回傳 nil
  def self.form_sheet46_pair(cha_no)
    sc = $scene
    return nil unless sc != nil and sc.class.to_s == "Scene_Db_Battle_Anime"
    return nil unless sc.instance_variable_get(:@attackcourse) == 0 and $partyc.is_a?(Array)
    sp = swap_pic
    real = (sp.is_a?(Hash) and sp[cha_no].is_a?(Integer)) ? sp[cha_no] : cha_no
    if real != cha_no
      return nil unless sc.instance_variable_get(:@scombo_flag) == true
      return nil unless FORM_PAIR43[real] == cha_no
      return [real, cha_no]
    end
    return nil if sc.instance_variable_get(:@scombo_flag) == true
    i = sc.instance_variable_get(:@chanum).to_i
    return nil unless $partyc[i] == real and $cha_set_action.is_a?(Array)
    list = BASE_FORM_SKILLS46[real]
    return nil unless list.is_a?(Array) and list.include?($cha_set_action[i].to_i - 10)
    anim = FORM_PAIR43[real]
    anim == nil ? nil : [real, anim]
  rescue StandardError
    nil
  end
end

module Share
  alias_method :kad_enh_btlname_form46, :set_battle_character_name unless method_defined?(:kad_enh_btlname_form46) or private_method_defined?(:kad_enh_btlname_form46)
  def set_battle_character_name(cha_no, pic_mode = 0)
    nm = kad_enh_btlname_form46(cha_no, pic_mode)
    return nm if KAD_ENH.form_sheet46_busy
    begin
      pr = KAD_ENH.form_sheet46_pair(cha_no)
      if pr != nil and nm.is_a?(String)
        keep = KAD_ENH.swap_pic
        KAD_ENH.form_sheet46_busy = true
        an = nil
        begin
          KAD_ENH.swap_pic = nil
          an = kad_enh_btlname_form46(pr[1], pic_mode)
        ensure
          KAD_ENH.swap_pic = keep
          KAD_ENH.form_sheet46_busy = false
        end
        if an.is_a?(String) and an != nm
          cn = KAD_ENH::FORM_SHEET46_PFX + nm + KAD_ENH::FORM_SHEET46_MID + an
          return cn if KAD_ENH.satan_pic_ok?(cn)
          # 圖組缺檔時遊戲會改用替代檔（例如 Z3_…ゴハン(超) → ZG_…ゴハン(超)），以實際讀到的檔名再找一次
          begin
            Cache.picture(an)
            Cache.picture(nm)
          rescue StandardError
          end
          rs = KAD_ENH.pic_resolved
          an2 = (rs.is_a?(Hash) and rs[an].is_a?(String)) ? rs[an] : an
          nm2 = (rs.is_a?(Hash) and rs[nm].is_a?(String)) ? rs[nm] : nm
          if an2 != an or nm2 != nm
            cn = KAD_ENH::FORM_SHEET46_PFX + nm2 + KAD_ENH::FORM_SHEET46_MID + an2
            return cn if KAD_ENH.satan_pic_ok?(cn)
          end
        end
      end
    rescue StandardError
      KAD_ENH.form_sheet46_busy = false
    end
    nm
  end
end

#==============================================================================
# ■ 第四十七次：串連演出（例：曖昧愛愛氣圓斬）每一段的眼部特寫畫該段出招的人
#   原本：前一段結束時的「敵人特寫」狀態會留到下一段，下一段整段畫成敵人的眼部特寫；
#         而且每段一律畫「發動者」的特寫（18 號先出手時，克林那段也畫 18 號）。
#   現在：進入下一段時重設特寫狀態（等同該招單獨出招的開頭）；有指定該段角色的組合技
#         （CHAIN_ACTOR）改畫該段角色的特寫。該段角色不在組合技成員中（例如撒旦頂替）時照原本。
#==============================================================================
class Scene_Db_Battle_Anime
  if (method_defined?(:output_cutin) or private_method_defined?(:output_cutin)) and !(method_defined?(:kad_enh_output_cutin47) or private_method_defined?(:kad_enh_output_cutin47))
  alias_method :kad_enh_output_cutin47, :output_cutin
  def output_cutin(*args)
    sw = nil
    begin
      if @kad_chain.is_a?(Array)
        st = @kad_chain_stage.to_i
        if @kad47_cut_chain != @kad_chain or @kad47_cut_stage != st
          if @kad47_cut_chain.equal?(@kad_chain) and st > @kad47_cut_stage.to_i
            @chr_cutin_mirror_flag = false
            @chr_cutin = false
            @chr_cutin_flag = false
          end
          @kad47_cut_chain = @kad_chain
          @kad47_cut_stage = st
        end
        acts = KAD_ENH::CHAIN_ACTOR[@kad_chain_src]
        a = (acts.is_a?(Array) ? acts[st] : nil)
        if a.is_a?(Integer) and a > 0 and @attackcourse == 0 and $partyc.is_a?(Array)
          i = @chanum.to_i
          ok = true
          if @scombo_flag == true
            mem = $tmp_btl_ani_scombo_cha
            ok = (mem.is_a?(Array) and mem.map { |v| v.to_i }.include?(a))
          end
          if ok and $partyc[i] != nil and $partyc[i] != a
            sw = [i, $partyc[i]]
            $partyc[i] = a
          end
        end
      else
        @kad47_cut_chain = nil
        @kad47_cut_stage = nil
      end
    rescue StandardError
    end
    begin
      kad_enh_output_cutin47(*args)
    ensure
      $partyc[sw[0]] = sw[1] if sw != nil
    end
  end
  end
end

#==============================================================================
# ■ 第四十七次：組合技「強襲賽亞人」（742，托馬、賽莉帕、特特波、潘布金）一般型態也能發動
#   原版規定 4 人都要是大猿（組合技表「大猿限定」）。改為不論大猿與否都能發動。
#   演出開頭 4 格大猿上半身特寫：成員不是大猿時改畫該成員的一般型態眼部特寫（加強版_強襲一般_*.png）。
#   成員是大猿時照原圖；撒旦頂替的成員改畫撒旦的眼部特寫。沒裝圖檔時照原圖。
#==============================================================================
module KAD_ENH
  KYOSHU_COMBO = 742
  KYOSHU_PIC_RE = /\A(Z1|Z2|Z3|ZG)_戦闘_必殺技_(トーマ|セリパ|トテッポ|パンブーキン)\(大猿\)96×96\z/
  KYOSHU_ACTOR = {"トーマ" => 27, "セリパ" => 28, "トテッポ" => 29, "パンブーキン" => 30}

  def self.kyoshu_unlock
    return unless $scombo_no.is_a?(Array) and $scombo_chk_flag_oozaru_put.is_a?(Array) and $scombo_count.is_a?(Integer)
    for x in 0..$scombo_count
      next unless $scombo_no[x].to_i == KYOSHU_COMBO
      $scombo_chk_flag_oozaru_put[x] = 0 if $scombo_chk_flag_oozaru_put[x].to_i != 0
    end
  rescue StandardError
  end

  def self.kyoshu_pic(filename)
    return nil unless filename.is_a?(String) and filename =~ KYOSHU_PIC_RE
    a = KYOSHU_ACTOR[$2]
    sc = $scene
    return nil unless a != nil and sc != nil and sc.class.to_s == "Scene_Db_Battle_Anime"
    return nil unless sc.instance_variable_get(:@scombo_flag) == true
    return nil unless sc.instance_variable_get(:@btl_ani_scombo_no).to_i == KYOSHU_COMBO
    nm = $2
    mem = $tmp_btl_ani_scombo_cha
    return nil unless mem.is_a?(Array)
    mem = mem.map { |v| v.to_i }
    unless mem.include?(a)
      # 撒旦頂替這一位：該格改畫撒旦的眼部特寫（銀河超人時用銀河版）
      return nil unless mem.include?(SATAN)
      return((satan_stage == 2 rescue false) ? "加強版_強襲一般_サタン銀河" : "加強版_強襲一般_サタン")
    end
    return nil if oozaru?(a)
    "加強版_強襲一般_" + nm
  rescue StandardError
    nil
  end
end

module Share
  alias_method :kad_enh_set_scombo_kyoshu47, :set_scombo unless method_defined?(:kad_enh_set_scombo_kyoshu47) or private_method_defined?(:kad_enh_set_scombo_kyoshu47)
  def set_scombo(*args)
    r = kad_enh_set_scombo_kyoshu47(*args)
    KAD_ENH.kyoshu_unlock
    r
  end
end

class << Cache
  alias_method :kad_enh_picture_kyoshu47, :picture unless method_defined?(:kad_enh_picture_kyoshu47) or private_method_defined?(:kad_enh_picture_kyoshu47)
  def picture(filename)
    begin
      nm = KAD_ENH.kyoshu_pic(filename)
      return kad_enh_picture_kyoshu47(nm) if nm != nil and KAD_ENH.satan_pic_ok?(nm)
    rescue StandardError
    end
    kad_enh_picture_kyoshu47(filename)
  end
end

#==============================================================================
# ■ 第四十七次：雙重氣圓斬（719）、曖昧愛愛氣圓斬（721）一定對敵方全體造成傷害
#   兩招資料上都是「敵方全體」。為確保實際戰鬥中一定逐一打到每個敵人，判定出手時若是這兩招
#   卻沒有進入全體攻擊流程，就補上（從第一個敵人開始，逐一演出並扣血，與其他全體招式相同）。
#   曖昧愛愛氣圓斬是三段串連演出（克林→18號→合招）：第 2 個敵人起只播最後的合招段，
#   與雙重氣圓斬一樣直接進入命中畫面，不再每個敵人重播克林、18 號兩段。
#   另外把每次發動的對象記入 kad_party_log.txt，方便查證。
#==============================================================================
module KAD_ENH
  ALL_TARGET_COMBO47 = [719, 721]
end

class Scene_Db_Battle_Anime
  if (method_defined?(:chk_attack) or private_method_defined?(:chk_attack)) and !(method_defined?(:kad_enh_chk_attack47) or private_method_defined?(:kad_enh_chk_attack47))
    alias_method :kad_enh_chk_attack47, :chk_attack
    def chk_attack(*args)
      r = kad_enh_chk_attack47(*args)
      begin
        if @attackcourse == 0 and @attack_on == true and @scombo_flag == true and $cha_set_action.is_a?(Array)
          no = $cha_set_action[@chanum.to_i].to_i - 10
          if KAD_ENH::ALL_TARGET_COMBO47.include?(no)
            if @all_attack_flag != true
              @enenum = -1
              @all_attack_flag = true
              KAD_ENH.log("全體組合技補設全體攻擊 招式=" + no.to_s) rescue nil
            end
            KAD_ENH.log("全體組合技 招式=" + no.to_s + " 敵人數=" + $battleenenum.to_s + " 存活=" + ($enedeadchk.inspect rescue "?")) rescue nil
          end
        end
      rescue StandardError
      end
      r
    end
  end
end

module KAD_ENH
  class << self
    alias_method :kad_enh_chain_label47, :chain_label unless method_defined?(:kad_enh_chain_label47)
    def chain_label(scene, label)
      begin
        if scene.instance_variable_get(:@kad_chain) == nil and CHAIN_ANIM[label].is_a?(Array) and
           scene.instance_variable_get(:@all_attack_count).to_i >= 2 and ALL_TARGET_COMBO47.include?(label - 10)
          list = CHAIN_ANIM[label]
          if list.all? { |l| anim_known?(l) }
            scene.instance_variable_set(:@kad_chain, list)
            scene.instance_variable_set(:@kad_chain_src, label)
            scene.instance_variable_set(:@kad_chain_stage, list.size - 1)
          end
        end
      rescue StandardError
      end
      kad_enh_chain_label47(scene, label)
    end
  end
end

#==============================================================================
# ■ 第四十七次：進入戰鬥時再補一次招式（變身前後開放的招式等），並把隊伍招式記入記錄檔
#   原本只在地圖畫面定期補回；劇情事件剛移除招式就直接進戰鬥時，這場戰鬥可能還沒補上。
#==============================================================================
module KAD_ENH
  # 隊伍成員：補回招式表中的攻擊招式（變身類招式不補，維持劇情當下的設定；大猿中不補大猿會暫時忘記的招式）
  def self.battle_regrant47
    return unless $partyc.is_a?(Array) and $game_actors != nil and $data_skills != nil
    $partyc.each do |a|
      list = GRANT_SKILLS[a]
      next unless list.is_a?(Array)
      actor = $game_actors[a]
      next if actor == nil
      ape = oozaru?(a)
      list.each do |id|
        sk = $data_skills[id]
        next if sk == nil or sk.element_set.include?(20) or sk.element_set.include?(10)
        next if ape and OOZ_TRANSFORM_SKILLS.include?(id)
        next if ssj2_hidden?(a, id)
        actor.learn_skill(id) unless actor.skill_learn?(sk)
      end
    end
  rescue StandardError
  end
end

class Scene_Db_Battle
  if (method_defined?(:start) or private_method_defined?(:start)) and !(method_defined?(:kad_enh_start_regrant47) or private_method_defined?(:kad_enh_start_regrant47))
    alias_method :kad_enh_start_regrant47, :start
    def start(*args)
      begin
        KAD_ENH.battle_regrant47
        if $partyc.is_a?(Array) and $game_actors != nil
          s = $partyc.map { |c| c.to_s + ":" + ($game_actors[c].skills.map { |k| k.id }.inspect rescue "?") }.join(" ")
          KAD_ENH.log("戰鬥開始 隊伍招式 " + s) rescue nil
        end
      rescue StandardError
      end
      kad_enh_start_regrant47(*args)
    end
  end
end

#==============================================================================
# ■ 第四十八次：變身直接切換（悟空、悟飯、貝吉塔、特蘭克斯、巴達克、未來悟飯、比克）
#   1. 每個型態都可直接切換到其他任一型態（劇情未開放的型態也可用）：
#      賽亞人：一般／超賽／大猿／超賽大猿（悟飯另有超賽2／超賽2大猿）
#      比克：一般／巨大化／覺醒／覺醒．巨大化
#      指令（技能 1990～1999；280～300 已被撒旦、巨大化等使用）只顯示「目前型態以外」的型態；
#      原本的超賽變身、大猿變身、巨大化、解除巨大化（比克）不再顯示（資料不變）。
#   2. KI：兩個型態中較高階者的 KI（超賽、大猿、巨大化、覺醒＝1；超賽大猿、超賽2、覺醒．巨大化＝2；超賽2大猿＝3）。
#   3. 演出：先降級（大猿／巨大化先解除，再降超賽／覺醒）、再升級（先超賽／覺醒，再大猿／巨大化），
#      每一步各播一段原本的變身演出；降級沒有原本的解除演出時，把變身演出倒過來播。
#      每一段播完就完成該步的變身（下一段即以新型態演出）；快速略過時在最後一次完成。
#   4. 比克覺醒：能力＝超賽2 倍率、必殺技＝超賽2 倍率；覺醒．巨大化＝超賽2大猿倍率。
#      狀態存在 $oozaru_flag[23]，隨存檔保存；戰後依作戰「變身狀態：保持／不保持」。
#      圖：比克自己的戰鬥圖、必殺技圖、巨大圖、臉、切入、特寫、地圖（含飛行）小人改用橘色版；
#      比克出招、或比克參加（且沒有青年）的組合技中，綠色的氣功彈／光束／集氣火焰改用橘色版。
#      圖檔不存在時照原圖，不會當機。
#==============================================================================
module KAD_ENH
  TF_FAM = {3 => [3, 14, 1], 14 => [3, 14, 1], 5 => [5, 18, 2], 18 => [5, 18, 2], 12 => [12, 19, 3], 19 => [12, 19, 3],
            17 => [17, 20, 4], 20 => [17, 20, 4], 25 => [25, 26, 6], 26 => [25, 26, 6], 16 => [16, 32, 7], 32 => [16, 32, 7]}
  # 指令 => [超賽等級, 大猿]
  TF_SAIYAN = {1990 => [1, false], 1991 => [0, true], 1992 => [1, true], 1993 => [2, false], 1994 => [2, true], 1995 => [0, false]}
  # 指令 => [覺醒, 巨大化]
  TF_PIC = {1996 => [false, true], 1997 => [true, false], 1998 => [true, true], 1999 => [false, false]}
  # 撒旦：指令 => 型態（0＝一般、1＝地球超人、2＝銀河超人）
  TF_SAT = {1987 => 1, 1988 => 2, 1989 => 0}
  TF_ALL = TF_SAIYAN.keys + TF_PIC.keys + TF_SAT.keys
  TF_NAMES = {1990 => "超賽變身", 1991 => "大猿變身", 1992 => "超賽大猿變身", 1993 => "超賽2變身", 1994 => "超賽2大猿變身",
              1995 => "解除變身", 1996 => "巨大化", 1997 => "覺醒", 1998 => "覺醒．巨大化", 1999 => "解除覺醒",
              1987 => "地球超人變身", 1988 => "銀河超人變身", 1989 => "解除變身"}
  TF_OLD_SAT = [293, 294]
  TF_SAT_PIC_1 = "加強版_サタン變身2"
  TF_SAT_PIC_2 = "加強版_サタン銀河化2"
  TF_SAT_LABEL = 303      # 撒旦變身演出（地球超人／銀河超人共用，依步驟決定用圖）
  TF_OFF_PIC = 1999
  TF_OLD = [29, 59, 133, 158, 185, 245, 51, 251]
  TF_OLD_PIC = [295, 297]
  PICCOLO = 4
  AWAKE_FLAG = 23
  TF_SSJ_LABEL = 39       # 超賽變身演出（依角色編號畫該角色）
  TF_APE_LABEL = 261      # 大猿變身演出（演出中即時切換大猿）
  TF_GROW_LABEL = 305     # 比克變身演出（巨大化／覺醒共用）
  TF_PIC_1G = "加強版_巨大化解除_ピッコロ"
  TF_PIC_1O = "加強版_覚醒化_ピッコロ"
  TF_PIC_2G = "加強版_巨大化_ピッコロ"
  TF_PIC_2O = "加強版_覚醒巨大化_ピッコロ"
  for sid in TF_ALL
    MENU_SKILL_TW[sid] = TF_NAMES[sid]
  end
  @awk_force = nil
  class << self
    attr_accessor :awk_force
  end

  def self.awake?(id = PICCOLO, flags = nil)
    return false unless id == PICCOLO
    f = (flags.is_a?(Array) and flags.size > 1) ? flags : $oozaru_flag
    f.is_a?(Array) and f[AWAKE_FLAG] == true
  rescue StandardError
    false
  end

  def self.install_tf_skills
    return if $data_skills == nil
    return if @tf_inst.equal?($data_skills)
    src = $data_skills[29]
    return if src == nil
    TF_ALL.each do |sid|
      sk = Marshal.load(Marshal.dump(src))
      sk.id = sid
      sk.name = TF_NAMES[sid]
      sk.description = TF_NAMES[sid]
      sk.mp_cost = 1
      sk.base_damage = 0
      sk.element_set = [10, 26, 28]
      $data_skills[sid] = sk
    end
    @tf_inst = $data_skills
  rescue StandardError
  end

  # 賽亞人：目前型態 [超賽等級, 大猿]
  def self.tf_state(id)
    fam = TF_FAM[id]
    return nil if fam == nil
    f = $super_saiyazin_flag
    ssj = (f.is_a?(Array) and f[fam[2]] == true)
    lv = (ssj ? ((fam[2] == 2 and f[5] == true) ? 2 : 1) : 0)
    [lv, oozaru?(ssj ? fam[1] : fam[0]) ? true : false]
  rescue StandardError
    nil
  end

  def self.tf_actor(fam)
    f = $super_saiyazin_flag
    (f.is_a?(Array) and f[fam[2]] == true) ? fam[1] : fam[0]
  end

  def self.pic_state
    [awake?, giant?(PICCOLO) ? true : false]
  end

  def self.tf_level(st)
    st[0].to_i + (st[1] ? 1 : 0)
  end

  def self.pic_level(st)
    (st[0] ? 1 : 0) + (st[1] ? 1 : 0)
  end

  # 角色目前可用的變身指令
  def self.tf_offer(id)
    if id == SATAN
      st = satan_stage
      return [1987, 1988, 1989].reject { |k| TF_SAT[k] == st }
    end
    if id == PICCOLO
      cur = pic_state
      return [1996, 1997, 1998, 1999].reject { |k| TF_PIC[k] == cur }
    end
    st = tf_state(id)
    return [] if st == nil
    ks = (TF_FAM[id][2] == 2 ? [1990, 1991, 1992, 1993, 1994, 1995] : [1990, 1991, 1992, 1995])
    ks.reject { |k| TF_SAIYAN[k] == st }
  rescue StandardError
    []
  end

  def self.tf_cost(id, sid)
    if id == SATAN
      t = TF_SAT[sid]
      return nil if t == nil
      return [satan_stage, t].max
    end
    if id == PICCOLO
      t = TF_PIC[sid]
      return nil if t == nil
      return [pic_level(pic_state), pic_level(t)].max
    end
    st = tf_state(id)
    t = TF_SAIYAN[sid]
    return nil if st == nil or t == nil
    [tf_level(st), tf_level(t)].max
  rescue StandardError
    nil
  end

  # 指令名稱：純降級（只拿掉某些階段）時顯示「解除…」，其餘顯示目標型態的「…變身」
  def self.tf_name(id, sid)
    if id == SATAN
      t = TF_SAT[sid]
      st = satan_stage
      return TF_NAMES[sid] if t == nil or t >= st
      return "解除全部變身" if t == 0 and st == 2
      return (st == 2 ? "解除銀河超人" : "解除地球超人")
    end
    if id == PICCOLO
      t = TF_PIC[sid]
      return TF_NAMES[sid] if t == nil
      w, g = pic_state
      tw, tg = t
      return TF_NAMES[sid] if (tw and !w) or (tg and !g) or t == [w, g]
      parts = []
      parts.push("覺醒") if w and !tw
      parts.push("巨大化") if g and !tg
      return "解除" + parts.join("．")
    end
    st = tf_state(id)
    t = TF_SAIYAN[sid]
    return TF_NAMES[sid] if st == nil or t == nil
    lv, ape = st
    tl, ta = t
    return TF_NAMES[sid] if tl > lv or (ta and !ape) or t == st
    return "解除全部變身" if tl == 0 and !ta and tf_level(st) >= 2
    parts = []
    if tl < lv
      if lv == 2
        parts.push(lv - tl == 1 ? "一階超賽" : "兩階超賽")
      else
        parts.push("超賽")
      end
    end
    parts.push("大猿") if ape and !ta
    "解除" + parts.join("．")
  rescue StandardError
    TF_NAMES[sid]
  end

  # 把目前角色可用的變身指令名稱寫入技能資料（清單、說明、出招名稱都讀這裡）
  def self.tf_name_sync(id = PICCOLO)
    return if $data_skills == nil
    for sid in tf_offer(id)
      sk = $data_skills[sid]
      next if sk == nil
      nm = tf_name(id, sid)
      next if nm == nil
      if sk.name != nm
        sk.name = nm
        sk.description = nm
      end
      MENU_SKILL_TW[sid] = nm
    end
  rescue StandardError
  end

  # 變身步驟表
  def self.tf_plan(id, sid)
    steps = []
    if id == SATAN
      t = TF_SAT[sid]
      return nil if t == nil
      st = satan_stage
      while st > t
        if st == 2
          steps.push({:kind => :sat_shrink, :label => TF_SAT_LABEL, :pic => [[TF_SAT_PIC_2, 1.0], [TF_SAT_PIC_1, GROW_MID_RATE], [TF_SAT_PIC_1, GROW_SMALL_RATE]], :after => 1})
        else
          steps.push({:kind => :sat_down, :rev => true, :label => TF_SAT_LABEL, :after => 0})
        end
        st -= 1
      end
      while st < t
        if st == 0
          steps.push({:kind => :sat_up, :rev => false, :label => TF_SAT_LABEL, :after => 1})
        else
          steps.push({:kind => :sat_grow, :label => TF_SAT_LABEL, :pic => [[TF_SAT_PIC_1, GROW_SMALL_RATE], [TF_SAT_PIC_1, GROW_MID_RATE], [TF_SAT_PIC_2, 1.0]], :after => 2})
        end
        st += 1
      end
      if steps.empty?
        if st == 2
          steps.push({:kind => :same, :label => TF_SAT_LABEL, :pic => [[TF_SAT_PIC_2, 1.0], [TF_SAT_PIC_2, 1.0], [TF_SAT_PIC_2, 1.0]], :after => st})
        else
          steps.push({:kind => :same, :rev => (st == 0), :label => TF_SAT_LABEL, :after => st})
        end
      end
      return {:sid => sid, :sat => true, :target => t, :steps => steps, :applied => 0, :labels => steps.map { |x| x[:label] }}
    end
    if id == PICCOLO
      t = TF_PIC[sid]
      return nil if t == nil
      w, g = pic_state
      tw, tg = t
      if g and !tg
        steps.push({:kind => :shrink, :col => w, :after => [w, false]})
        g = false
      end
      if w and !tw
        steps.push({:kind => :awk_off, :big => g, :after => [false, g]})
        w = false
      end
      if !w and tw
        steps.push({:kind => :awk_on, :big => g, :after => [true, g]})
        w = true
      end
      if !g and tg
        steps.push({:kind => :grow, :col => w, :after => [w, true]})
        g = true
      end
      steps.each { |s| s[:label] = TF_GROW_LABEL; s[:pic] = tf_grow_pics(s) }
      if steps.empty?
        # 已是目標型態（例如選招後狀態被改變）：播一段同色、同尺寸的演出，型態不變
        c = (g ? (w ? TF_PIC_2O : TF_PIC_2G) : (w ? TF_PIC_1O : TF_PIC_1G))
        steps.push({:kind => :same, :label => TF_GROW_LABEL, :pic => [[c, 1.0], [c, 1.0], [c, 1.0]], :after => [w, g]})
      end
      return {:sid => sid, :pic => true, :target => t, :steps => steps, :applied => 0,
              :labels => steps.map { |s| s[:label] }}
    end
    fam = TF_FAM[id]
    t = TF_SAIYAN[sid]
    return nil if fam == nil or t == nil
    return nil if t[0] == 2 and fam[2] != 2
    st = tf_state(id)
    return nil if st == nil
    lv, ape = st
    tl, ta = t
    if ape and !ta
      steps.push({:kind => :ape_off, :rev => true, :label => TF_APE_LABEL, :after => [lv, false]})
      ape = false
    end
    while lv > tl
      sw = (lv == 1 ? fam[0] : nil)   # 超賽→一般：演出借用一般型態的超賽變身（倒播）；超賽2→超賽：悟飯自己的超2演出（倒播）
      steps.push({:kind => :ssj_down, :rev => true, :label => TF_SSJ_LABEL, :swap => sw, :after => [lv - 1, ape]})
      lv -= 1
    end
    while lv < tl
      sw = (lv == 0 ? fam[0] : fam[1])
      steps.push({:kind => :ssj_up, :rev => false, :label => TF_SSJ_LABEL, :swap => sw, :after => [lv + 1, ape]})
      lv += 1
    end
    if !ape and ta
      steps.push({:kind => :ape_on, :rev => false, :label => TF_APE_LABEL, :after => [lv, true]})
      ape = true
    end
    if steps.empty?
      # 已是目標型態（例如選招後被切尾巴）：播一段結束在目前型態的演出，型態不變
      if ape
        steps.push({:kind => :same, :rev => false, :label => TF_APE_LABEL, :after => [lv, ape]})
      elsif lv >= 1
        steps.push({:kind => :same, :rev => false, :label => TF_SSJ_LABEL, :swap => (lv == 1 ? fam[0] : fam[1]), :after => [lv, ape]})
      else
        steps.push({:kind => :same, :rev => true, :label => TF_SSJ_LABEL, :swap => fam[0], :after => [lv, ape]})
      end
    end
    {:sid => sid, :fam => fam, :target => t, :steps => steps, :applied => 0,
     :labels => steps.map { |s| s[:label] }}
  rescue StandardError
    nil
  end

  # 比克變身演出各階段的圖（[圖名, 倍率]：集氣、交替前段、交替後段及完成）
  def self.tf_grow_pics(s)
    case s[:kind]
    when :grow
      c1 = (s[:col] ? TF_PIC_1O : TF_PIC_1G); c2 = (s[:col] ? TF_PIC_2O : TF_PIC_2G)
      [[c1, GROW_SMALL_RATE], [c1, GROW_MID_RATE], [c2, 1.0]]
    when :shrink
      c1 = (s[:col] ? TF_PIC_1O : TF_PIC_1G); c2 = (s[:col] ? TF_PIC_2O : TF_PIC_2G)
      [[c2, 1.0], [c1, GROW_MID_RATE], [c1, GROW_SMALL_RATE]]
    when :awk_on
      a = (s[:big] ? TF_PIC_2G : TF_PIC_1G); b = (s[:big] ? TF_PIC_2O : TF_PIC_1O)
      [[a, 1.0], [b, 1.0], [b, 1.0]]
    when :awk_off
      a = (s[:big] ? TF_PIC_2O : TF_PIC_1O); b = (s[:big] ? TF_PIC_2G : TF_PIC_1G)
      [[a, 1.0], [b, 1.0], [b, 1.0]]
    end
  end

  # 直接設定成指定型態（不播演出）。sc：可呼叫變身方法的物件（戰鬥演出畫面）
  def self.tf_set(sc, plan, st)
    return if st == nil
    if plan[:sat]
      satan_set(st) if satan_stage != st
      return
    end
    if plan[:pic]
      w, g = st
      $oozaru_flag = [] unless $oozaru_flag.is_a?(Array)
      if awake? != w
        $oozaru_flag[AWAKE_FLAG] = (w ? true : false)
        begin
          a = $game_actors[PICCOLO]
          a.kad_clamp_hp_mp if a != nil and a.respond_to?(:kad_clamp_hp_mp)
        rescue StandardError
        end
        $game_map.need_refresh = true if $game_map != nil and $game_map.respond_to?(:need_refresh=)
      end
      giant_set(PICCOLO, g) if (giant?(PICCOLO) ? true : false) != g
      tf_name_sync
      return
    end
    fam = plan[:fam]
    lv, ape = st
    keep_ssj = ssj_skill_actor
    keep_cur = cur_actor
    begin
      self.ssj_skill_actor = nil
      cur = tf_state(fam[0])
      return if cur == [lv, ape]
      # 1. 大猿先解除（等級要變或不要大猿時）
      if cur[1] and (!ape or cur[0] != lv)
        a = tf_actor(fam)
        self.cur_actor = a
        sc.on_off_oozaru(OOZ_ALL[a], 1)
        i = $partyc.index(a)
        $cha_bigsize_on[i] = false if i != nil and $cha_bigsize_on.is_a?(Array)
      end
      # 2. 超賽等級
      guard = 0
      while (c = tf_state(fam[0])[0]) != lv and guard < 6
        guard += 1
        if c < lv
          if c == 0
            sc.on_off_super_saiyazin(fam[2], 0)
          else
            sc.on_off_super_saiyazin(5, 0)   # 悟飯 超賽 → 超賽2
          end
        else
          if c == 2
            sc.on_off_super_saiyazin(5, 1)   # 悟飯 超賽2 → 一般（原版規則）
          else
            sc.on_off_super_saiyazin(fam[2], 1)
          end
        end
      end
      # 3. 大猿
      a = tf_actor(fam)
      if ape and !oozaru?(a)
        self.cur_actor = a
        sc.on_off_oozaru(OOZ_ALL[a], 0)
      end
      i = $partyc.index(a)
      $cha_bigsize_on[i] = (oozaru?(a) ? true : false) if i != nil and $cha_bigsize_on.is_a?(Array)
    ensure
      self.ssj_skill_actor = keep_ssj
      self.cur_actor = keep_cur
    end
  end

  # 完成到第 st 段之前的所有步驟
  def self.tf_reach(sc, plan, st)
    steps = plan[:steps]
    while plan[:applied] < st and plan[:applied] < steps.size
      tf_set(sc, plan, steps[plan[:applied]][:after])
      plan[:applied] += 1
    end
    if plan[:fam] != nil
      i = sc.instance_variable_get(:@chanum).to_i
      self.cur_actor = $partyc[i] if $partyc.is_a?(Array)
    end
  rescue StandardError => e
    log("變身切換（中段）出錯 " + e.message.to_s) rescue nil
  end

  def self.tf_finish(sc, plan)
    tf_reach(sc, plan, plan[:steps].size)
    tf_set(sc, plan, plan[:target])
    if plan[:sat]
      log("撒旦變身切換 → 型態" + satan_stage.to_s) rescue nil
    elsif plan[:pic]
      begin
        i = $partyc.index(PICCOLO)
        $cha_bigsize_on[i] = (giant?(PICCOLO) ? true : false) if i != nil and $cha_bigsize_on.is_a?(Array)
      rescue StandardError
      end
      log("比克變身切換 → 覺醒=" + awake?.to_s + " 巨大化=" + giant?(PICCOLO).to_s) rescue nil
    else
      log("變身切換 角色" + plan[:fam][0].to_s + " → " + tf_state(plan[:fam][0]).inspect + " 隊伍=" + $partyc.inspect) rescue nil
    end
  end

  class << self
    alias_method :kad_enh_enforce_tf48, :enforce unless method_defined?(:kad_enh_enforce_tf48)
    def enforce
      kad_enh_enforce_tf48
      install_tf_skills rescue nil
    end

    alias_method :kad_enh_chain_label48, :chain_label unless method_defined?(:kad_enh_chain_label48)
    def chain_label(scene, label)
      begin
        plan = scene.instance_variable_get(:@kad_tf)
        if plan != nil and label.to_i - 10 == plan[:sid]
          if scene.instance_variable_get(:@kad_chain) == nil
            scene.instance_variable_set(:@kad_chain, plan[:labels])
            scene.instance_variable_set(:@kad_chain_src, label)
            scene.instance_variable_set(:@kad_chain_stage, 0)
          end
          st = scene.instance_variable_get(:@kad_chain_stage).to_i
          # 前一段演出結尾會淡出畫面（原版在整個演出結束後才淡入），下一段開始時先恢復亮度，避免整段黑畫面
          if st > 0 and plan[:shown] != st
            begin
              Graphics.brightness = 255 if Graphics.brightness < 255
            rescue StandardError
            end
          end
          plan[:shown] = st
          tf_reach(scene, plan, st)
          seg = plan[:steps][st]
          seg = plan[:steps][-1] if seg == nil and !plan[:steps].empty?
          scene.instance_variable_set(:@kad_tf_seg, seg)
          scene.instance_variable_set(:@kad_tf_rev, (seg != nil and seg[:rev] == true))
        end
      rescue StandardError => e
        log("變身切換演出出錯 " + e.message.to_s) rescue nil
      end
      kad_enh_chain_label48(scene, label)
    end

    alias_method :kad_enh_grow_variant48, :grow_variant unless method_defined?(:kad_enh_grow_variant48)
    def grow_variant(sc)
      begin
        gn = sc.instance_variable_get(:@kad_grow_n)
        if sc.instance_variable_get(:@kad_tf) != nil and (gn == 90002 or gn == 90001)
          seg = sc.instance_variable_get(:@kad_tf_seg)
          if seg != nil and seg[:pic].is_a?(Array)
            a, b, c = seg[:pic]
            f = sc.instance_variable_get(:@battle_anime_frame).to_i
            t = sc.instance_variable_get(:@effect_anime_type).to_i
            return a if f < 211
            return (t == 0 ? a : b) if f <= 274
            return (t == 0 ? b : c) if f <= 354
            return c
          end
        end
      rescue StandardError
      end
      kad_enh_grow_variant48(sc)
    end

    alias_method :kad_enh_stat_rate_awk48, :stat_rate unless method_defined?(:kad_enh_stat_rate_awk48)
    def stat_rate(id, kind)
      if id == PICCOLO and !raw_mode? and awake?
        t = (giant?(PICCOLO) ? SSJ2_OOZ_RATE : SSJ2_RATE)
        return t[kind] || 1.0
      end
      kad_enh_stat_rate_awk48(id, kind)
    end

    alias_method :kad_enh_form_tec_power_awk48, :form_tec_power unless method_defined?(:kad_enh_form_tec_power_awk48)
    def form_tec_power(power, id, big_applied = false)
      if id == PICCOLO and power.is_a?(Numeric) and awake?
        want = (giant?(PICCOLO) ? SSJ2_OOZ_TEC_RATE : SSJ2_TEC_RATE)
        have = (big_applied ? 2.0 : 1.0)
        return (power * want / have).ceil
      end
      kad_enh_form_tec_power_awk48(power, id, big_applied)
    end

    alias_method :kad_enh_sweep_awk48, :sweep_oozaru_after_battle unless method_defined?(:kad_enh_sweep_awk48)
    def sweep_oozaru_after_battle(ctx)
      kad_enh_sweep_awk48(ctx)
      begin
        if awake? and tac_keep_value(PICCOLO) == 1
          $oozaru_flag[AWAKE_FLAG] = false
          begin
            a = $game_actors[PICCOLO]
            a.kad_clamp_hp_mp if a != nil and a.respond_to?(:kad_clamp_hp_mp)
          rescue StandardError
          end
          $game_map.need_refresh = true if $game_map != nil and $game_map.respond_to?(:need_refresh=)
          log("戰後不保持：解除覺醒") rescue nil
        end
      rescue StandardError
      end
    end

    alias_method :kad_enh_map_ooz_gfx_awk48, :map_ooz_gfx unless method_defined?(:kad_enh_map_ooz_gfx_awk48)
    def map_ooz_gfx(lid)
      if lid == PICCOLO and awake?
        return [[(giant?(PICCOLO) ? '$加強版_覚醒巨大_ピッコロ' : '$加強版_覚醒_ピッコロ'), 0]]
      end
      kad_enh_map_ooz_gfx_awk48(lid)
    end

    alias_method :kad_enh_apply_leader_gfx_awk48, :apply_leader_gfx unless method_defined?(:kad_enh_apply_leader_gfx_awk48)
    def apply_leader_gfx(event, lid)
      begin
        if lid == PICCOLO and awake?
          page = event.instance_variable_get(:@page)
          cur = (page == nil ? '' : page.graphic.character_name.to_s)
          if page != nil and !hide_page?(page) and cur =~ /\Achara_fly\d*\z/
            nm = '$加強版_覚醒飛行_ピッコロ'
            Cache.character(nm)
            event.instance_variable_set(:@character_name, nm)
            event.instance_variable_set(:@character_index, 0)
            event.instance_variable_set(:@kad_gfx_over, true)
            return
          end
        end
      rescue StandardError
      end
      kad_enh_apply_leader_gfx_awk48(event, lid)
    end
  end

  # 覺醒用橘色圖：比克本人的圖（覺醒時一律）、氣功／火焰圖（比克出招或參加組合技時）
  AWK_CHAR_NAMES = ["FC風_GBZ1 戦闘_ピッコロ_爆裂波", "FC風_GBZ1 戦闘_ピッコロ_爆裂波2", "GBZ1 戦闘_ピッコロ", "Z1_戦闘_ピッコロ", "Z1_戦闘_必殺技_ピッコロ", "Z2_戦闘_ピッコロ", "Z2_戦闘_必殺技_ピッコロ", "Z3_必殺技_カットイン_魔貫光殺砲(ピッコロ)", "Z3_必殺技_激烈光弾(ピッコロ)", "Z3_必殺技_魔貫光殺砲(ピッコロ)", "Z3_戦闘_ピッコロ", "Z3_戦闘_必殺技_ピッコロ", "ZD_戦闘_必殺技_ピッコロ", "ZG_必殺技_魔貫光殺砲(ピッコロ)"]
  AWK_FX_NAMES = ["Z1_戦闘_必殺技_エネルギー弾(緑)", "Z1_戦闘_必殺技_エネルギー波(緑)", "Z1_戦闘_必殺技_エネルギー波_中(緑)", "Z1_戦闘_必殺技_エネルギー波_大(師弟の絆)", "Z1_戦闘_必殺技_エネルギー波_大(緑)", "Z1_戦闘_必殺技_気を溜める(緑)", "Z1_戦闘_必殺技_魔貫光殺砲", "Z1_戦闘_必殺技_魔貫光殺砲系(緑)", "Z2_戦闘_必殺技_エネルギー弾(緑)", "Z2_戦闘_必殺技_エネルギー弾3(師弟の絆)", "Z2_戦闘_必殺技_エネルギー弾3(緑)", "Z2_戦闘_必殺技_気を溜める2(緑)", "Z2_戦闘_必殺技_気を溜める3(緑)", "Z2_戦闘_必殺技_気を溜める4(緑)", "Z2_戦闘_必殺技_魔貫光殺砲", "Z3_必殺技_元気玉(球点滅中)(緑)", "Z3_必殺技_超カメハメ波(球点滅)(緑)", "Z3_必殺技_超カメハメ波(球点滅小)(緑)", "Z3_戦闘_必殺技_エネルギー弾(緑)", "Z3_戦闘_必殺技_エネルギー弾3(師弟の絆)", "Z3_戦闘_必殺技_エネルギー弾3(緑)", "Z3_戦闘_必殺技_エネルギー弾4(師弟の絆)", "Z3_戦闘_必殺技_エネルギー弾4(緑)", "Z3_戦闘_必殺技_エネルギー波_半円(緑)", "Z3_戦闘_必殺技_エネルギー波_大(緑)", "Z3_戦闘_必殺技_エネルギー波_特大_緑", "Z3_戦闘_必殺技_気を溜める(緑)", "Z3_戦闘_必殺技_気を溜める2(緑)", "Z3_戦闘_必殺技_気を溜める3(緑)", "Z3_戦闘_必殺技_気を溜める4(緑)", "Z3_戦闘_必殺技_魔貫光殺砲", "Z3_戦闘_必殺技_魔貫光殺砲(発動)", "ZG_戦闘_必殺技_エネルギー波_半円(緑)", "ZG_戦闘_必殺技_魔空包囲弾"]
  AWK_MAP = {}
  AWK_CHAR_NAMES.each { |n| AWK_MAP[n] = ["加強版_覚醒_" + n, :char] }
  AWK_FX_NAMES.each { |n| AWK_MAP[n] = ["加強版_覚醒_" + n, :fx] }
  ["Z1", "Z2", "Z3"].each do |s|
    ["戦闘_", "戦闘_必殺技_"].each do |k|
      ["", "96×96"].each do |t|
        AWK_MAP["加強版_" + s + "_" + k + "ピッコロ(巨大)" + t] = ["加強版_" + s + "_" + k + "ピッコロ(覚醒巨大)" + t, :char]
      end
    end
  end
  @awk_missing = {}

  def self.awk_char_on?
    f = @awk_force
    return f unless f.nil?
    awake?
  end

  # 目前演出是比克出招，或比克參加（沒有青年）的組合技
  def self.awk_fx_ctx?
    sc = $scene
    return false unless sc != nil and sc.class.to_s == "Scene_Db_Battle_Anime"
    return false unless sc.instance_variable_get(:@attackcourse) == 0 and $partyc.is_a?(Array)
    if sc.instance_variable_get(:@scombo_flag) == true
      m = sc.instance_variable_get(:@btl_ani_scombo_cha)
      m = $tmp_btl_ani_scombo_cha unless m.is_a?(Array)
      return false unless m.is_a?(Array)
      mm = m.map { |v| v.to_i }
      return (mm.include?(PICCOLO) and !mm.include?(15))
    end
    $partyc[sc.instance_variable_get(:@chanum).to_i] == PICCOLO
  rescue StandardError
    false
  end

  def self.awk_pic_name(name)
    return nil unless name.is_a?(String)
    e = AWK_MAP[name]
    return nil if e == nil or @awk_missing[e[0]]
    return nil unless awk_char_on?
    return nil if e[1] == :fx and !awk_fx_ctx?
    e[0]
  rescue StandardError
    nil
  end

  def self.awk_missing(n)
    @awk_missing[n] = true
    log("覺醒圖缺檔，改用原圖 " + n.to_s) rescue nil
  end

  def self.awk_series_cutin
    t = $top_file_name.to_s
    return "ZG" if t == "ZG_"
    return "Z2" if t == "Z2_"
    "Z3"
  end
end

# 實際讀檔的最底層：覺醒時換成橘色圖（檔名照舊登錄，放大／巨大化等判斷不受影響）
class << Cache
  if method_defined?(:kad_enh_picture_raw38) and !method_defined?(:kad_enh_picture_awk48)
    alias_method :kad_enh_picture_awk48, :kad_enh_picture_raw38
    def kad_enh_picture_raw38(filename)
      alt = KAD_ENH.awk_pic_name(filename)
      if alt != nil
        begin
          return kad_enh_picture_awk48(alt)
        rescue StandardError
          KAD_ENH.awk_missing(alt)
        end
      end
      kad_enh_picture_awk48(filename)
    end
  end
end

module Share
  alias_method :kad_enh_face_awk48, :set_character_face unless method_defined?(:kad_enh_face_awk48) or private_method_defined?(:kad_enh_face_awk48)
  def set_character_face(column, row, *args)
    rect, picture = kad_enh_face_awk48(column, row, *args)
    begin
      r = row
      sp = KAD_ENH.swap_pic
      r = sp[r + 3] - 3 if r.is_a?(Integer) and sp.is_a?(Hash) and sp[r + 3] != nil
      if r == 1 and KAD_ENH.awake?(4, args[3]) and KAD_ENH.satan_pic_ok?("加強版_顔ピッコロ覚醒")
        s = ($game_variables == nil ? 2 : $game_variables[40].to_i)
        s = 2 if s > 3 or s < 0
        c = (column.is_a?(Integer) and column >= 0 and column <= 2) ? column : 0
        rect = Rect.new(c * 64, 64 * s, 64, 64)
        picture = ((args[0] == nil or args[0] == 0) ? Cache.picture("加強版_顔ピッコロ覚醒") : "加強版_顔ピッコロ覚醒")
      end
    rescue StandardError
    end
    return rect, picture
  end

  alias_method :kad_enh_cutin_awk48, :set_battle_cutin_name unless method_defined?(:kad_enh_cutin_awk48) or private_method_defined?(:kad_enh_cutin_awk48)
  def set_battle_cutin_name(cha_no)
    rect, picture = kad_enh_cutin_awk48(cha_no)
    begin
      c = cha_no
      sp = KAD_ENH.swap_pic
      c = sp[c] if sp.is_a?(Hash) and sp[c] != nil
      if c == 4 and KAD_ENH.awake?
        n = "加強版_ピッコロ覚醒カットイン_" + KAD_ENH.awk_series_cutin
        if KAD_ENH.satan_pic_ok?(n)
          rect = Rect.new(0, 0, 640, 64)
          picture = Cache.picture(n)
        end
      end
    rescue StandardError
    end
    return rect, picture
  end
end

module Share_Sub_skill
  alias_method :kad_enh_get_mp_cost_tf48, :get_mp_cost unless method_defined?(:kad_enh_get_mp_cost_tf48) or private_method_defined?(:kad_enh_get_mp_cost_tf48)
  def get_mp_cost(cha_no, tec_no, random_skill_run = 0)
    begin
      if tec_no.is_a?(Integer) and KAD_ENH::TF_ALL.include?(tec_no)
        c = KAD_ENH.tf_cost(cha_no, tec_no)
        return c if c.is_a?(Integer)
      end
    rescue StandardError
    end
    kad_enh_get_mp_cost_tf48(cha_no, tec_no, random_skill_run)
  end
end

class Game_Actor
  alias_method :kad_enh_skills48, :skills unless method_defined?(:kad_enh_skills48)
  def skills
    r = kad_enh_skills48
    begin
      id = @actor_id
      if KAD_ENH::TF_FAM[id] != nil or id == KAD_ENH::PICCOLO or id == KAD_ENH::SATAN
        KAD_ENH.install_tf_skills
        hide = (id == KAD_ENH::PICCOLO ? KAD_ENH::TF_OLD_PIC : (id == KAD_ENH::SATAN ? KAD_ENH::TF_OLD_SAT : KAD_ENH::TF_OLD))
        r2 = r.reject { |s| s != nil and (hide.include?(s.id) or KAD_ENH::TF_ALL.include?(s.id)) }
        KAD_ENH.tf_name_sync(id)
        for k in KAD_ENH.tf_offer(id)
          sk = $data_skills[k]
          r2.push(sk) if sk != nil
        end
        r = r2.sort_by { |s| (s == nil ? 0 : s.id) }
      end
    rescue StandardError
    end
    r
  end

  alias_method :kad_enh_skill_learn48, :skill_learn? unless method_defined?(:kad_enh_skill_learn48)
  def skill_learn?(skill)
    begin
      if skill != nil and KAD_ENH::TF_ALL.include?(skill.id)
        return KAD_ENH.tf_offer(@actor_id).include?(skill.id)
      end
    rescue StandardError
    end
    kad_enh_skill_learn48(skill)
  end
end

class Scene_Db_Battle_Anime
  alias_method :kad_enh_battle_start_tf48, :battle_start unless method_defined?(:kad_enh_battle_start_tf48) or private_method_defined?(:kad_enh_battle_start_tf48)
  def battle_start(*args)
    @kad_tf = nil
    @kad_tf_seg = nil
    @kad_tf_rev = nil
    begin
      if @attackcourse == 0 and @scombo_flag != true and $partyc.is_a?(Array) and $cha_set_action.is_a?(Array)
        i = @chanum.to_i
        sid = $cha_set_action[i].to_i - 10
        if KAD_ENH::TF_ALL.include?(sid)
          KAD_ENH.tf_name_sync($partyc[i])
          @kad_tf = KAD_ENH.tf_plan($partyc[i], sid)
          KAD_ENH.log("變身切換開始 角色" + $partyc[i].to_s + " 指令" + sid.to_s + " 步驟" +
                      (@kad_tf == nil ? "無" : @kad_tf[:steps].map { |s| s[:kind].to_s }.inspect)) rescue nil
        end
      end
    rescue StandardError
      @kad_tf = nil
    end
    begin
      kad_enh_battle_start_tf48(*args)
    ensure
      if @kad_tf != nil
        begin
          KAD_ENH.tf_finish(self, @kad_tf)
        rescue StandardError => e
          KAD_ENH.log("變身切換（完成）出錯 " + e.message.to_s) rescue nil
        end
        @tec_tyousaiya = false
        @tec_oozaru = false
        @kad_tf = nil
        @kad_tf_seg = nil
        @kad_tf_rev = nil
        KAD_ENH.awk_force = nil
      end
    end
  end

  alias_method :kad_enh_anime_pattern_tf48, :anime_pattern unless method_defined?(:kad_enh_anime_pattern_tf48) or private_method_defined?(:kad_enh_anime_pattern_tf48)
  def anime_pattern(n)
    seg = (@kad_tf != nil ? @kad_tf_seg : nil)
    return kad_enh_anime_pattern_tf48(n) if seg == nil
    if n == 1351 and seg[:rev] == true
      return kad_enh_anime_pattern_tf48(90004)
    end
    if n == 2129 and seg[:swap].is_a?(Integer) and $partyc.is_a?(Array)
      i = @chanum.to_i
      keep = $partyc[i]
      $partyc[i] = seg[:swap]
      begin
        return kad_enh_anime_pattern_tf48(n)
      ensure
        $partyc[i] = keep
      end
    end
    if n == 90002
      KAD_ENH.awk_force = false
      begin
        return kad_enh_anime_pattern_tf48(n)
      ensure
        KAD_ENH.awk_force = nil
      end
    end
    kad_enh_anime_pattern_tf48(n)
  end
end

#==============================================================================
# ■ 第四十八次：組合技全部取得（每次進入戰鬥再確認一次），選招清單沒有組合技時記錄原因
#==============================================================================
module KAD_ENH
  def self.combo_get_all
    return unless $scombo_get_flag.is_a?(Array) and $game_switches != nil
    $scombo_get_flag.each do |s|
      next unless s.is_a?(Integer) and s > 0
      $game_switches[s] = true if $game_switches[s] != true
    end
  rescue StandardError
  end
  @combo_diag_done = {}
  class << self
    attr_accessor :combo_diag_done
  end
end

class Scene_Db_Battle
  if (method_defined?(:start) or private_method_defined?(:start)) and !(method_defined?(:kad_enh_start_combo48) or private_method_defined?(:kad_enh_start_combo48))
    alias_method :kad_enh_start_combo48, :start
    def start(*args)
      begin
        KAD_ENH.combo_get_all
        KAD_ENH.combo_diag_done = {}
      rescue StandardError
      end
      kad_enh_start_combo48(*args)
    end
  end

  if (method_defined?(:get_tec_scombo) or private_method_defined?(:get_tec_scombo)) and !(method_defined?(:kad_enh_get_tec_scombo48) or private_method_defined?(:kad_enh_get_tec_scombo48))
    alias_method :kad_enh_get_tec_scombo48, :get_tec_scombo
    def get_tec_scombo(*args)
      r = kad_enh_get_tec_scombo48(*args)
      begin
        nos = (r.is_a?(Array) ? r[0] : nil)
        if (args[1] == nil or args[1] == 0) and nos.is_a?(Array) and nos.empty?
          kad48_combo_diag(args[0].to_i)
        end
      rescue StandardError
      end
      r
    end
  end

  # 成員都在隊伍中卻沒有列出的組合技：記下原版判定結果（0＝開關／條件 3＝技能禁止組合技 4＝不在隊伍 等）
  def kad48_combo_diag(sa)
    actor = $partyc[@@battle_cha_cursor_state].to_i
    key = [actor, sa]
    return if KAD_ENH.combo_diag_done[key]
    KAD_ENH.combo_diag_done[key] = true
    return unless $scombo_flag_tec.is_a?(Array) and $scombo_cha.is_a?(Array)
    keys = [:@btl_ani_scombo_cha_count, :@btl_ani_scombo_get_flag, :@btl_ani_scombo_new_flag, :@btl_ani_scombo_no,
            :@btl_ani_scombo_cha, :@btl_ani_scombo_flag_tec, :@btl_ani_scombo_skill_level_num, :@btl_ani_scombo_card_attack_num,
            :@btl_ani_scombo_card_gard_num, :@btl_ani_scombo_chk_flag_oozaru_put, :@btl_ani_scombo_tec_no]
    snap = keys.map { |k| instance_variable_get(k) }
    out = []
    begin
      for x in 0..$scombo_count
        t = KAD_ENH.arr($scombo_flag_tec[x]).map { |v| v.to_i }
        m = KAD_ENH.arr($scombo_cha[x]).map { |v| v.to_i }
        next unless m.include?(actor) and t[m.index(actor)] == sa
        next unless m.all? { |c| $partyc.include?(c) }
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
        @btl_ani_scombo_tec_no = ($scombo_renban.is_a?(Array) and $scombo_renban[x] != nil) ? $scombo_renban[x] : x
        code = (get_scombo_flag(@btl_ani_scombo_no) rescue "錯誤")
        sw = $game_switches[$scombo_get_flag[x].to_i]
        out.push([$scombo_no[x], m, code, sw])
      end
    ensure
      keys.each_with_index { |k, i| instance_variable_set(k, snap[i]) }
    end
    return if out.empty?
    KAD_ENH.log("組合技清單是空的 角色" + actor.to_s + " 招式" + sa.to_s + " 卡片流派=" + ($cardi[$CardCursorState] rescue "?").inspect +
                " 自訂排序=" + ($game_variables[358] rescue "?").inspect + " 可能的列[組合技,成員,判定,已取得]=" + out.first(12).inspect) rescue nil
  rescue StandardError => e
    KAD_ENH.log("組合技清單診斷出錯 " + e.message.to_s) rescue nil
  end
end

#==============================================================================
# ■ 第四十九次（變身切換部分寫在上方第四十八次的區塊內）
#   1. 撒旦：一般／地球超人／銀河超人三型態互相直接切換（技能 1987～1989；KI 取兩型態中較高者：地球超人 1、銀河超人 2）。
#   2. 純降級的指令依目前型態顯示「解除…」（例：解除一階超賽、解除大猿、解除覺醒、解除全部變身）。
#   3. 跨兩段以上的變身：前一段演出結尾淡出畫面，下一段開始時恢復亮度（原本第二段起整段黑畫面）。
#   4. 組合技「成員都選了該組合技的招式卻沒有發動」時，記下原因（只寫記錄，不改變任何判定）。
#==============================================================================
module KAD_ENH
  BLOCK_COMBO_SKILLS = [430, 644, 645, 646, 647, 648, 649, 650, 651, 476, 477, 478, 479, 480, 481, 482, 483, 484,
                        697, 698, 699, 700, 701, 702, 703, 704, 705]
  @combo_fire_done = {}
  class << self
    attr_accessor :combo_fire_done
  end
end

class Scene_Db_Battle
  if (method_defined?(:start) or private_method_defined?(:start)) and !(method_defined?(:kad_enh_start_combo49) or private_method_defined?(:kad_enh_start_combo49))
    alias_method :kad_enh_start_combo49, :start
    def start(*args)
      KAD_ENH.combo_fire_done = {} rescue nil
      kad_enh_start_combo49(*args)
    end
  end
end

class Scene_Db_Battle_Anime
  if (method_defined?(:chk_scombo_flag_num) or private_method_defined?(:chk_scombo_flag_num)) and !(method_defined?(:kad_enh_chk_scombo_flag_num49) or private_method_defined?(:kad_enh_chk_scombo_flag_num49))
    alias_method :kad_enh_chk_scombo_flag_num49, :chk_scombo_flag_num
    def chk_scombo_flag_num(*args)
      r = kad_enh_chk_scombo_flag_num49(*args)
      begin
        if args[1] == false and @scombo_flag != true and @attackcourse == 0
          kad49_fire_diag(args[0].to_i)
        end
      rescue StandardError
      end
      r
    end
  end

  def kad49_fire_diag(sa)
    return unless $partyc.is_a?(Array) and $scombo_cha.is_a?(Array) and $cha_set_action.is_a?(Array)
    actor = $partyc[@chanum.to_i].to_i
    KAD_ENH.combo_fire_done = {} unless KAD_ENH.combo_fire_done.is_a?(Hash)
    for x in 0..$scombo_count
      m = KAD_ENH.arr($scombo_cha[x]).map { |v| v.to_i }
      t = KAD_ENH.arr($scombo_flag_tec[x]).map { |v| v.to_i }
      next if m.size < 2 or m.size != t.size
      k0 = m.index(actor)
      next if k0 == nil or t[k0] != sa
      next unless m.all? { |c| $partyc.include?(c) }
      intend = true
      m.each_with_index do |c, k|
        i = $partyc.index(c)
        intend = false if $cha_set_action[i].to_i - 10 != t[k]
      end
      next unless intend
      dkey = [$scombo_no[x].to_i, m]
      next if KAD_ENH.combo_fire_done[dkey]
      KAD_ENH.combo_fire_done[dkey] = true
      why = []
      why.push("未取得") if $game_switches != nil and $game_switches[$scombo_get_flag[x].to_i] != true
      ca = KAD_ENH.arr($scombo_card_attack_num[x]).map { |v| v.to_i }
      cg = KAD_ENH.arr($scombo_card_gard_num[x]).map { |v| v.to_i }
      m.each_with_index do |c, k|
        i = $partyc.index(c)
        ci = ($cardset_cha_no.is_a?(Array) ? $cardset_cha_no.index(i) : nil)
        if ci == nil
          why.push(c.to_s + ":沒有出卡")
        else
          card = $cardi[ci]
          sch = ($game_actors[c].class_id - 1 rescue nil)
          why.push(c.to_s + ":卡片流派" + card.inspect + "≠" + sch.inspect) if card != 0 and card != sch
          why.push(c.to_s + ":攻擊星" + $carda[ci].inspect + "<" + ca[k].to_s) if ca[k] != nil and $carda[ci].to_i < ca[k]
          why.push(c.to_s + ":防禦星" + $cardg[ci].inspect + "<" + cg[k].to_s) if cg[k] != nil and $cardg[ci].to_i < cg[k]
        end
        why.push(c.to_s + ":倒下") if $chadeadchk.is_a?(Array) and $chadeadchk[i] == true
        why.push(c.to_s + ":被定身") if $cha_stop_num.is_a?(Array) and $cha_stop_num[i].to_i != 0
        why.push(c.to_s + ":已行動") if @cha_attack_run.is_a?(Array) and @cha_attack_run[i] == true and c != actor
        why.push(c.to_s + ":設為不用組合技") if $cha_single_attack.is_a?(Array) and $cha_single_attack[i] == true
        for sk in KAD_ENH::BLOCK_COMBO_SKILLS
          why.push(c.to_s + ":技能" + sk.to_s) if (chk_skill_learn(sk, c)[0] rescue false) == true
        end
      end
      why.push("其他（可能被人數更多的組合技優先使用）") if why.empty?
      KAD_ENH.log("組合技沒有發動 " + $scombo_no[x].to_s + " 成員" + m.inspect + " 原因：" + why.join("、")) rescue nil
    end
  rescue StandardError => e
    KAD_ENH.log("組合技未發動診斷出錯 " + e.message.to_s) rescue nil
  end
end

#==============================================================================
# ■ 第五十次：遊戲本體（RGSS2）的 Ruby 是 1.8.1，沒有 Array#combination 與不帶區塊的 each_index
#   1. 第四十三次「變身型態也能使用組合技」補列時用到 combination，在遊戲中一直失敗
#      （記錄檔「變身型態組合技列補入失敗 undefined method `combination'」），一般型態的
#      皇家護衛隊、終極龜派氣功等「原版只寫超賽型態」的組合技因此都不存在。改用 KAD_ENH.combos。
#   2. 組合技「人數多優先」的輪流排序改為逐一檢查，不用不帶區塊的 each_index。
#   （以上兩處改在原位置；其餘程式以 Ruby 1.8.1 直譯器檢查語法與方法名稱。）
#==============================================================================

#==============================================================================
# ■ 第五十二次：天津飯「四身拳」系列、餃子「超能力／精神攻擊／念力」系列的必殺技與組合技，全部改為敵方全體攻擊
#   必殺技：四身拳(82)、四身拳氣功炮(84)、超能力(92)、精神攻擊(93)；念力(94) 原本就是全體。
#   組合技：超能力氣功炮(710)、狼鶴相打陣(711)、地球人強襲(712)、行動封印(745)、超能力氣功炮改(820)、
#           謝了飲茶改(826，天津飯＋餃子)、魔．狼．鶴(878)；龜派四身拳(729)、意念氣圓烈斬(825) 原本就是全體。
#   第五十二次（追加）：四身拳、四身拳氣功炮第 2 個敵人起不再重播分身，只播分身後的攻擊＋命中；
#           （比克「全功率魔貫光殺炮」的數值改由第五十四次的數值表設定。）
#   做法：讀入技能資料後把上述招式的攻擊範圍改成「敵方全體」，由原版的全體攻擊流程逐一對每個敵人演出、
#         計算傷害、扣血、顯示傷害（超能力等的定身效果也逐一套用到每個敵人）。
#   第 2 個敵人起的演出：比照原版全體招式，不再重播「飛入」與「必殺技發動畫面」，直接從招式本體開始；
#         開始時把畫面狀態（人物位置、背景、特寫等）還原成第 1 個敵人招式本體開始時的樣子，
#         所以每個敵人看到的招式本體與命中演出都和第 1 個敵人相同。
#         魔．狼．鶴：第 2 個敵人起只播最後「三道氣功波同時命中」的段落，畫面狀態同樣還原成第 1 個敵人該段開始時。
#==============================================================================
module KAD_ENH
  ALL52_SKILLS = [82, 84, 92, 93, 710, 711, 712, 745, 820, 826, 878]
  ALL52_LABELS = {}
  ALL52_SMALL_Z3 = [720, 721, 722, 830]
  # 四身拳(92)、四身拳氣功炮(94)：第 2 個敵人起從「分身結束、開始攻擊」的那一格開始（依 Z1／Z2／Z3 演出）
  #   四身拳　　：Z1 第 191 格、Z2 第 226 格、Z3 第 341 格（分身與四人特寫之後的攻擊＋命中）
  #   四身拳氣功炮：Z1 第 271 格、Z2 第 226 格、Z3 第 490 格（氣功波飛向敵人＋爆炸）
  ALL52_JUMP = { 92 => [191, 226, 341], 94 => [271, 226, 490] }
  ALL52_SKILLS.each { |s| ALL52_LABELS[s + 10] = true unless s == MLT_COMBO }
  ALL52_VARS = [:@chax, :@chay, :@enex, :@eney, :@ax, :@ay, :@gx, :@gy, :@bx, :@by, :@backx, :@backy,
    :@output_anime_type, :@output_anime_type_y, :@ray_anime_type, :@ray_anime_frame, :@ray_color,
    :@ray_spd_up_flag, :@ray_spd_up_num,
    :@tec_back, :@tec_output_back, :@tec_output_back_no, :@tec_back_small, :@tec_back_anime_type, :@tec_back_color,
    :@chr_cutin, :@chr_cutin_flag, :@chr_cutin_mirror_flag,
    :@btl_ani_cha_chg_no, :@btl_ani_tokusyu_flag,
    :@scombo_cha1, :@scombo_cha2, :@scombo_cha3, :@scombo_cha4,
    :@scombo_cha1_anime_type, :@scombo_cha2_anime_type, :@scombo_cha3_anime_type, :@scombo_cha4_anime_type,
    :@scombo_cha_anime_frame,
    :@back_anime_type, :@back_anime_frame,
    :@effect_anime_pattern, :@effect_anime_type, :@effect_anime_frame, :@effect_anime_mirror,
    :@damage_huttobi, :@damage_center]

  def self.install_all52
    return if $data_skills == nil or @all52_data.equal?($data_skills)
    ALL52_SKILLS.each do |s|
      sk = $data_skills[s]
      sk.scope = 2 if sk != nil and sk.scope == 1
    end
    @all52_data = $data_skills
  rescue StandardError
  end

  def self.all52_copy(v)
    return Rect.new(v.x, v.y, v.width, v.height) if v.is_a?(Rect)
    v
  end

  # 出招演出每一格畫背景之前呼叫（first＝這次 battle_start 的第一格；招式以 $cha_set_action 判定，不受「借用其他招式動畫」影響）：
  #   第 1 個敵人：招式本體開始的那一格，記下畫面狀態（魔．狼．鶴：最後一段開始的那一格）；
  #   第 2 個敵人起：第一格就還原成那個狀態，並直接從招式本體（魔．狼．鶴：最後一段）開始。
  #   第 1 個敵人的演出被按鍵略過、沒記到狀態時，第 2 個敵人起照原本完整演出。
  # 串連演出的組合技：記錄畫面狀態的時間點（最後一段的第幾階段開始）
  #   魔．狼．鶴(888)：最後一段開始時（原版第 0 階段，加強版演出會自動略過飛入與發動畫面）
  #   戰場的女神(848)：最後一段的招式本體開始時（第 2 階段）
  #   快走開！(874)：最後一段是琪琪「芭蕉扇」，原版本身就是全體攻擊，第 2 個敵人起有自己的簡短演出；
  #                  這裡只直接跳到最後一段（-1），之後完全照原版芭蕉扇全體攻擊的流程，不還原畫面狀態。
  ALL52_CHAIN = { 888 => 0, 848 => 2, 874 => -1 }
  # 原版 Z1／Z2／Z3 演出「必殺技發動畫面」那段就把招式背景改小的招式（依 102 段原始碼整理）
  ALL52_SMALL_ALWAYS = { 1 => [267], 2 => [85, 114, 117, 203, 267, 754, 755, 793, 794, 849, 850, 873, 875, 876, 877] }
  ALL52_SMALL_P2 = [45, 720, 721, 722, 830]   # Z3 演出且 $btl_progress≥2 時改小

  # 第 2 個敵人起，從記錄點開始時「原版在這個時間點」的招式背景是否已縮小（不含巨大敵人／巨大出招者）
  def self.all52_small_natural(label, chain, list, ser)
    if chain
      return false if ALL52_CHAIN[label] == 0
      return false unless list.is_a?(Array) and list.size > 0
      lab = anim_label(list[list.size - 1])
    else
      return false if ALL52_JUMP[label] != nil
      lab = label
    end
    return true if ALL52_SMALL_ALWAYS[ser].is_a?(Array) and ALL52_SMALL_ALWAYS[ser].include?(lab)
    return true if ser == 2 and ALL52_SMALL_P2.include?(lab) and $btl_progress.to_i >= 2
    false
  rescue StandardError
    false
  end

  def self.all52_frame(scene, first)
    return unless scene.instance_variable_get(:@attackcourse) == 0
    return unless $cha_set_action.is_a?(Array)
    label = $cha_set_action[scene.instance_variable_get(:@chanum).to_i]
    chain = ALL52_CHAIN.has_key?(label)
    return unless ALL52_LABELS[label] or chain
    cnt = scene.instance_variable_get(:@all_attack_count).to_i
    res = scene.instance_variable_get(:@battle_anime_result)
    frm = scene.instance_variable_get(:@battle_anime_frame)
    ch = scene.instance_variable_get(:@kad_chain)
    if chain and ALL52_CHAIN[label] == -1
      if cnt >= 2 and first and res == 0 and frm == 0 and ch == nil
        list = CHAIN_ANIM[label]
        if list.is_a?(Array) and list.size > 0 and list.all? { |l| anim_known?(l) }
          scene.instance_variable_set(:@kad_chain, list)
          scene.instance_variable_set(:@kad_chain_src, label)
          scene.instance_variable_set(:@kad_chain_stage, list.size - 1)
        end
      end
      return
    end
    jf = 0
    if ALL52_JUMP[label] != nil
      ser = @anim_series
      if ser == nil
        ser = ($btl_progress.is_a?(Integer) ? $btl_progress : 0)
        ser = 2 if ser > 2
        ser = 0 if ser < 0
      end
      jf = ALL52_JUMP[label][ser].to_i
    end
    if cnt <= 1
      if first
        @all52_snap = nil if frm == 0
      elsif @all52_snap == nil and frm == (chain ? 0 : jf)
        if chain
          ok = (res == ALL52_CHAIN[label] and ch.is_a?(Array) and scene.instance_variable_get(:@kad_chain_src) == label and
                scene.instance_variable_get(:@kad_chain_stage) == ch.size - 1)
        else
          ok = (res == 2 and ch == nil)
        end
        if ok
          h = {}
          ALL52_VARS.each { |v| h[v] = all52_copy(scene.instance_variable_get(v)) }
          @all52_snap = [label, scene.instance_variable_get(:@chanum), h, (chain ? ch : nil), @anim_series, (chain ? 0 : jf)]
        end
      end
    elsif first and res == 0 and frm == 0 and ch == nil
      sn = @all52_snap
      if sn != nil and sn[0] == label and sn[1] == scene.instance_variable_get(:@chanum)
        sn[2].each { |k, v| scene.instance_variable_set(k, all52_copy(v)) }
        @anim_series = sn[4]
        # 招式背景縮小：依「這個敵人」決定，不沿用第 1 個敵人（第 1 個是巨大敵人時不影響之後的一般敵人）。
        #   原版：巨大敵人或巨大化的出招者每一格都改小；Z3 演出的 720/721/722/830（$btl_progress≥2）與 755
        #   在「必殺技發動畫面」那段就改小。其餘維持一般大小。
        begin
          ser = sn[4]
          if ser == nil
            ser = ($btl_progress.is_a?(Integer) ? $btl_progress : 0)
            ser = 2 if ser > 2
            ser = 0 if ser < 0
          end
          small = all52_small_natural(label, chain, sn[3], ser)
          en = $data_enemies[scene.instance_variable_get(:@enedatenum)]
          small = true if en != nil and en.element_ranks[23] == 1
          small = true if $cha_bigsize_on.is_a?(Array) and $cha_bigsize_on[scene.instance_variable_get(:@chanum).to_i] == true
          scene.instance_variable_set(:@tec_back_small, small)
        rescue StandardError
        end
        if chain
          scene.instance_variable_set(:@kad_chain, sn[3])
          scene.instance_variable_set(:@kad_chain_src, label)
          scene.instance_variable_set(:@kad_chain_stage, sn[3].size - 1)
          scene.instance_variable_set(:@battle_anime_result, ALL52_CHAIN[label]) if ALL52_CHAIN[label] != 0
        else
          scene.instance_variable_set(:@battle_anime_result, 2)
          scene.instance_variable_set(:@battle_anime_frame, sn[5].to_i)
        end
      end
    end
  end

  class << self
    alias_method :kad_enh_enforce52, :enforce unless method_defined?(:kad_enh_enforce52)
    def enforce
      kad_enh_enforce52
      install_all52
    end

  end
end

class Scene_Db_Battle_Anime
  if (method_defined?(:battle_start) or private_method_defined?(:battle_start)) and
     (method_defined?(:output_back) or private_method_defined?(:output_back)) and
     !(method_defined?(:kad_enh_battle_start52) or private_method_defined?(:kad_enh_battle_start52))
    alias_method :kad_enh_battle_start52, :battle_start
    def battle_start(*args)
      @kad52_start = true
      begin
        kad_enh_battle_start52(*args)
      ensure
        @kad52_start = false
      end
    end

    alias_method :kad_enh_output_back52, :output_back
    def output_back(*args)
      begin
        first = (@kad52_start == true)
        @kad52_start = false
        KAD_ENH.all52_frame(self, first) if args[0].is_a?(Integer)
      rescue StandardError
      end
      kad_enh_output_back52(*args)
    end
  end
end

#==============================================================================
# ■ 第五十三次（數值表）：依你提供的數值表（七龍珠Z加強版_必殺技KI與基礎傷害_第53次.xlsx 修改版）調整必殺技
#   1. 全部角色必殺技的「消耗 KI」與「基礎傷害」改為表中數值（技能編號 => [消耗KI, 基礎傷害]）。
#   2. 龜仙人「殘像拳」(225)、撒旦「殘像拳」(289，與龜仙人同一招) 改為敵方全體攻擊
#      （演出比照第五十二次：第 2 個敵人起不重播飛入與必殺技發動畫面）。
#      撒旦「爆發波」(291) 也改為全體攻擊：它借用巴達克「爆發波」的演出，該演出原版本身就是全體攻擊、
#      有第 2 個敵人起的簡短演出，所以照原版流程。表中其他標「全體攻擊」的招式原本就是全體。
#   3. 組合技的基礎值：每次發動時，改為「當下各成員實際所出必殺技的基礎傷害總和」
#      （同一組合技的不同出招寫法、撒旦頂替成員時，都依實際出的招式加總）。計算完立即改回。
#   4. 撒旦可使用的他人招式維持改數值前的名單（不因「基礎傷害超過 200」的新數值而增加）。
#   5. 取消第五十三次「全功率魔貫光殺炮＝魔空包圍彈 1.5 倍」的規則，數值照表（750）。
#   6. 原版成員所出的招式中有全體攻擊必殺技的組合技，改為敵方全體攻擊（新增 11 個，都含琪琪「芭蕉扇」或
#      龜仙人「殘像拳」）：744、783、784、838、839、840、863、864、865、866、867。演出比照第五十二次。
#   7. 敵人使用與我方相同編號的招式時（例：劇情戰「悟空對特蘭克斯」敵方特蘭克斯的「劍擊」），
#      仍照改數值前的基礎傷害計算。
#==============================================================================
module KAD_ENH
  SKILL_TABLE54 = {
    1 => [0, 10], 2 => [5, 25], 5 => [10, 60], 6 => [20, 240], 7 => [40, 360], 18 => [60, 600], 19 => [100, 750], 26 => [60, 600],
    27 => [100, 750], 31 => [0, 10], 32 => [20, 50], 33 => [7, 30], 34 => [9, 50], 35 => [20, 120], 36 => [40, 350], 39 => [65, 450],
    40 => [95, 600], 41 => [120, 750], 46 => [0, 10], 47 => [25, 140], 48 => [30, 280], 52 => [45, 330], 53 => [90, 650], 54 => [100, 700],
    61 => [0, 10], 62 => [10, 60], 63 => [20, 160], 64 => [35, 280], 65 => [70, 520], 71 => [0, 20], 72 => [10, 60], 73 => [30, 240],
    74 => [60, 440], 75 => [70, 520], 81 => [0, 10], 82 => [15, 50], 83 => [30, 280], 84 => [60, 440], 85 => [100, 700], 91 => [0, 20],
    92 => [28, 100], 93 => [24, 80], 94 => [40, 300], 95 => [80, 600], 101 => [0, 15], 102 => [10, 60], 103 => [30, 280], 104 => [60, 440],
    107 => [100, 600], 121 => [0, 15], 123 => [20, 50], 124 => [30, 280], 125 => [65, 450], 130 => [100, 700], 141 => [0, 15], 142 => [10, 60],
    143 => [25, 160], 144 => [50, 400], 145 => [80, 600], 146 => [100, 700], 147 => [0, 15], 148 => [15, 100], 149 => [20, 50], 151 => [60, 480],
    152 => [85, 640], 155 => [120, 750], 159 => [0, 8], 160 => [15, 30], 161 => [25, 20], 163 => [35, 60], 171 => [0, 15], 172 => [10, 60],
    173 => [20, 50], 174 => [25, 160], 176 => [60, 440], 177 => [70, 500], 178 => [80, 600], 181 => [100, 700], 191 => [0, 18], 192 => [20, 50],
    193 => [25, 160], 194 => [40, 300], 198 => [100, 700], 201 => [0, 18], 202 => [20, 60], 203 => [25, 160], 208 => [100, 700], 211 => [0, 25],
    212 => [20, 50], 213 => [25, 160], 214 => [45, 350], 215 => [80, 600], 216 => [100, 700], 225 => [0, 20], 226 => [15, 90], 228 => [35, 270],
    229 => [65, 500], 230 => [100, 700], 236 => [0, 10], 237 => [15, 100], 238 => [25, 160], 240 => [40, 300], 241 => [65, 450], 242 => [100, 700],
    246 => [0, 20], 247 => [20, 50], 248 => [25, 160], 249 => [50, 400], 250 => [100, 680], 255 => [0, 20], 256 => [20, 50], 257 => [25, 160],
    259 => [50, 400], 260 => [100, 680], 265 => [0, 20], 266 => [20, 50], 267 => [25, 160], 268 => [50, 400], 269 => [100, 680], 273 => [0, 20],
    274 => [20, 50], 275 => [25, 160], 276 => [50, 400], 277 => [100, 680], 285 => [0, 20], 286 => [1, 30], 287 => [2, 35], 289 => [3, 50],
    290 => [5, 50], 291 => [10, 75], 292 => [15, 120]
  }
  ALL_SCOPE54 = [225, 289, 291]
  ALL_COMBO54 = [744, 783, 784, 838, 839, 840, 863, 864, 865, 866, 867]
  SATAN_GAIN54 = [
    19, 26, 27, 39, 40, 41, 53, 54, 65, 74, 75, 84, 85, 95, 107, 125, 130, 145, 146, 151,
    152, 155, 176, 177, 178, 181, 198, 215, 216, 229, 230, 241, 242, 250, 260, 269, 277, 5, 6, 7,
    32, 33, 34, 35, 36, 46, 47, 48, 52, 62, 63, 64, 72, 73, 82, 83, 91, 92, 93, 94,
    101, 102, 103, 104, 124, 226, 228, 18, 214, 249, 276, 259, 268, 172, 238
  ]
  ALL52_LABELS[235] = true
  ALL52_LABELS[299] = true
  ALL_COMBO54.each { |c| ALL52_LABELS[c + 10] = true unless ALL52_CHAIN.has_key?(c + 10) }

  def self.install54
    return if $data_skills == nil or @t54_data.equal?($data_skills)
    begin; install_satan_skills; rescue StandardError; end
    begin; install_combo_skills; rescue StandardError; end
    @orig54 = {}
    SKILL_TABLE54.each do |sid, v|
      sk = $data_skills[sid]
      next if sk == nil
      @orig54[sid] = sk.base_damage
      sk.mp_cost = v[0]
      sk.base_damage = v[1]
    end
    (ALL_SCOPE54 + ALL_COMBO54).each do |sid|
      sk = $data_skills[sid]
      sk.scope = 2 if sk != nil and sk.scope == 1
    end
    @satan_gain = nil
    @t54_data = $data_skills
  rescue StandardError
  end

  class << self
    alias_method :kad_enh_enforce54, :enforce unless method_defined?(:kad_enh_enforce54)
    def enforce
      kad_enh_enforce54
      install54
    end

    alias_method :kad_enh_satan_gain_ids54, :satan_gain_ids unless method_defined?(:kad_enh_satan_gain_ids54)
    def satan_gain_ids
      return [] if $data_skills == nil
      SATAN_GAIN54.select { |sid| $data_skills[sid] != nil }
    rescue StandardError
      kad_enh_satan_gain_ids54
    end
  end

  # 敵人使用與我方相同編號的招式：回傳改數值前的基礎傷害（沒有則 nil）
  def self.enemy_orig54(scene)
    return nil unless scene.instance_variable_get(:@attackcourse) == 1
    act = scene.instance_variable_get(:@ene_set_action).to_i
    return nil if act <= 10 or !@orig54.is_a?(Hash) or !@t54_data.equal?($data_skills)
    v = @orig54[act - 10]
    return nil unless v.is_a?(Integer)
    sk = $data_skills[act - 10]
    return nil if sk == nil
    [sk, v]
  rescue StandardError
    nil
  end

  # 組合技基礎值＝實際出招的必殺技基礎傷害總和
  def self.combo_base54(scene)
    return nil unless scene.instance_variable_get(:@attackcourse) == 0
    return nil unless scene.instance_variable_get(:@scombo_flag) == true
    return nil unless $cha_set_action.is_a?(Array)
    sk = $data_skills[$cha_set_action[scene.instance_variable_get(:@chanum).to_i].to_i - 10]
    return nil if sk == nil or !sk.element_set.include?(33)
    tec = scene.instance_variable_get(:@btl_ani_scombo_flag_tec)
    return nil unless tec.is_a?(Array) and tec.size > 0
    sum = 0
    tec.each do |t|
      ts = $data_skills[t.to_i]
      return nil if ts == nil or !ts.base_damage.is_a?(Integer)
      sum += ts.base_damage
    end
    [sk, sum]
  rescue StandardError
    nil
  end
end

class Scene_Db_Battle_Anime
  if (method_defined?(:damage_calculation) or private_method_defined?(:damage_calculation)) and
     !(method_defined?(:kad_enh_damage_calculation54) or private_method_defined?(:kad_enh_damage_calculation54))
    alias_method :kad_enh_damage_calculation54, :damage_calculation
    def damage_calculation(*args)
      cb = (KAD_ENH.combo_base54(self) || KAD_ENH.enemy_orig54(self))
      keep = nil
      if cb != nil
        keep = cb[0].base_damage
        cb[0].base_damage = cb[1]
      end
      begin
        kad_enh_damage_calculation54(*args)
      ensure
        cb[0].base_damage = keep if cb != nil
      end
    end
  end
end

#==============================================================================
# ■ 第五十三次（演出人物 1）：Z1／Z2 章節的組合技演出人物修正
#   1. 撒旦頂替成員時（原本就改播 Z3 版演出）：演出中直接以「章節字首＋戰鬥圖名」讀取的被頂替角色圖
#      （例：Z1_戦闘_ヤムチャ），沒有套用撒旦替換，畫面出現被頂替的人（狼鶴相打陣、謝了飲茶！、
#      意外默契的兩個人）。現在先換成 Z3 圖名再套用撒旦替換。
#   2. 「雙重衝擊波」由超賽悟空發動時，Z1／Z2 演出把琪琪畫成悟空（原版只考慮一般悟空），改播 Z3 演出。
#      師徒攻擊、捨身攻擊、龜派亂舞、謝謝你比克：成員是超賽型態時，Z1／Z2 演出會畫成一般樣子，也改播 Z3 演出。
#   3. 「謝謝你比克」Z3 演出：原版在悟飯出場那一格固定換成一般悟飯（超賽悟飯會閃一格一般樣子），改成依型態。
#==============================================================================
module KAD_ENH
  # 組合技標籤 => 有這些成員（變身型態）時改播 Z3 演出（Z1／Z2 演出只做了一般型態，或把搭檔寫死）
  #   714 雙重衝擊波（超賽悟空）、711 師徒攻擊（超賽悟飯）、715 捨身攻擊（超賽悟空）、
  #   716 龜派亂舞（超賽悟空）、761 謝謝你比克（超賽悟飯）
  FORCE_Z3_FORM53 = { 714 => [14], 711 => [18], 715 => [14], 716 => [14], 761 => [18] }

  class << self
    alias_method :kad_enh_anim_progress53, :anim_progress unless method_defined?(:kad_enh_anim_progress53)
    def anim_progress(p, label)
      begin
        list = FORCE_Z3_FORM53[label]
        if list != nil and ANIM_LABELS[2][label] and $tmp_btl_ani_scombo_cha.is_a?(Array)
          sc = cur_scene
          if sc != nil and sc.instance_variable_get(:@scombo_flag) == true and
             $tmp_btl_ani_scombo_cha.any? { |c| list.include?(c.to_i) }
            return 2
          end
        end
      rescue StandardError
      end
      kad_enh_anim_progress53(p, label)
    end
  end
end

class << Cache
  alias_method :kad_enh_picture_s53, :picture unless method_defined?(:kad_enh_picture_s53)
  def picture(filename)
    begin
      if filename.is_a?(String) and filename.size > 3 and !KAD_ENH::SAT_COMBO_PIC.has_key?(filename)
        pre = filename[0, 3]
        if pre == "Z1_" or pre == "Z2_" or pre == "ZG_"
          z3 = "Z3_" + filename[3..-1]
          if KAD_ENH::SAT_COMBO_PIC.has_key?(z3)
            sc = KAD_ENH.cur_scene
            if sc != nil and KAD_ENH.satan_combo_member(sc) != nil
              return picture(z3)
            end
          end
        end
      end
    rescue StandardError
    end
    kad_enh_picture_s53(filename)
  end
end

class Scene_Db_Battle_Anime
  if (method_defined?(:anime_pattern) or private_method_defined?(:anime_pattern)) and
     !(method_defined?(:kad_enh_anime_pattern53f) or private_method_defined?(:kad_enh_anime_pattern53f))
    alias_method :kad_enh_anime_pattern53f, :anime_pattern
    def anime_pattern(n)
      keep = @kad53_pat
      @kad53_pat = n
      begin
        r = kad_enh_anime_pattern53f(n)
      ensure
        @kad53_pat = keep
      end
      begin
        if n == 1851 and @btl_ani_cha_chg_no == 5 and KAD_ENH.gohan_ssj53?
          @btl_ani_cha_chg_no = 18
        end
      rescue StandardError
      end
      r
    end
  end

  if (method_defined?(:output_battle_anime) or private_method_defined?(:output_battle_anime)) and
     !(method_defined?(:kad_enh_output_battle_anime53f) or private_method_defined?(:kad_enh_output_battle_anime53f))
    alias_method :kad_enh_output_battle_anime53f, :output_battle_anime
    def output_battle_anime(n = 0, y = 0, cha_chg_no = 0)
      begin
        cha_chg_no = 18 if @kad53_pat == 1851 and cha_chg_no == 5 and KAD_ENH.gohan_ssj53?
      rescue StandardError
      end
      kad_enh_output_battle_anime53f(n, y, cha_chg_no)
    end
  end
end

module KAD_ENH
  def self.gohan_ssj53?
    $super_saiyazin_flag.is_a?(Array) and ($super_saiyazin_flag[2] == true or $super_saiyazin_flag[5] == true)
  end
end

#==============================================================================
# ■ 第五十三次：組合技資料修正（使用者確認）
#   1. 826「謝了飲茶改！」：原版資料把成員填成天津飯＋餃子（與 820 完全相同），
#      依名稱（サンキューヤムチャ改(超悟空、ヤムチャ)）改為 超悟空「瞬間移動龜派氣功」＋飲茶「新狼牙風風拳」；
#      兩招都不是全體攻擊，826 改回單體（原版資料為全體）。只在記憶體中修改，在撒旦／變身型態列產生之前改好。
#   2. 771「雙重魔閃光」：原作者標註廢案（ボツ），且與 747 完全相同 → 停用（劇情進度條件設為不可能達成，
#      選單不列出、戰鬥不發動；不刪除資料列，其他列編號不變）。
#   3. 條件完全相同的不同組合技：改為「使用次數少的優先」（使用次數存在存檔中），次數相同才依輪流。
#   4. 名稱修正：727、873、793、794、808。
#==============================================================================
module KAD_ENH
  FIX53_826_FROM = [[8, 9], [85, 92]]
  FIX53_826_TO   = [[14, 7], [27, 75]]
  FIX53_OFF = [771]
  FIX53_OFF_PROGRESS = 99999

  def self.fix_scombo53
    return unless $scombo_no.is_a?(Array) and $scombo_cha.is_a?(Array) and $scombo_flag_tec.is_a?(Array)
    for x in 0..$scombo_count.to_i
      no = $scombo_no[x].to_i
      if no == 826
        m = arr($scombo_cha[x]).map { |v| v.to_i }
        t = arr($scombo_flag_tec[x]).map { |v| v.to_i }
        if m == FIX53_826_FROM[0] and t == FIX53_826_FROM[1]
          $scombo_cha[x] = FIX53_826_TO[0].dup
          $scombo_flag_tec[x] = FIX53_826_TO[1].dup
        end
      elsif FIX53_OFF.include?(no)
        $scombo_chk_scenario_progress[x] = FIX53_OFF_PROGRESS if $scombo_chk_scenario_progress.is_a?(Array)
      end
    end
  rescue StandardError => e
    log("第五十三次組合技資料修正失敗 " + e.message.to_s) rescue nil
  end

  def self.combo_use_count53(y)
    no = $scombo_no[y].to_i
    v = ($cha_skill_level.is_a?(Array) or $cha_skill_level.is_a?(Hash)) ? $cha_skill_level[no] : nil
    v.is_a?(Integer) ? v : 0
  rescue StandardError
    0
  end

  def self.combo_pick(cands, party, ok_any)
    return nil if cands.empty?
    cpos = {}
    cands.each { |x, pos| cpos[x] = pos }
    rows = []
    for y in 0..$scombo_count
      m2 = $scombo_cha[y]
      next unless m2.is_a?(Array) and m2.size >= 2
      m2 = m2.map { |v| v.to_i }
      next unless m2.all? { |c| party.include?(c) }
      ok = cpos.has_key?(y) ? true : ok_any.call(y)
      next unless ok
      rows.push([y, m2, (cpos.has_key?(y) ? cpos[y] : y)])
    end
    return nil if rows.empty?
    # 完全相同寫法（成員＋招式）的不同組合技：依輪流只留一個
    groups = {}
    rows.each do |y, m2, pos|
      g = [m2.size, (m2.include?(SATAN) ? 1 : 0), combo_sig(y)]
      (groups[g] ||= []).push(y)
    end
    keep = {}; sigof = {}
    groups.each do |g, ys|
      ys = ys.sort_by { |y| y }
      seen = {}; uniq = []
      ys.each { |y| no = $scombo_no[y].to_i; next if seen[no]; seen[no] = true; uniq.push(y) }
      if uniq.size <= 1
        keep[ys[0]] = true
      else
        # 第五十三次：使用次數（熟練度，存在存檔中）少的優先；次數相同時才依輪流
        lvs = uniq.map { |y| combo_use_count53(y) }
        mn = lvs.min
        tie = []
        uniq.each_with_index { |y, i| tie.push(y) if lvs[i] == mn }
        pick = tie[@combo_rot[g[2]].to_i % tie.size]
        keep[pick] = true
        sigof[pick] = g[2]
      end
    end
    rows = rows.select { |y, m2, pos| keep[y] }
    # 先依「同人數時出招者自己的優先（同原版）」分配；若換個起頭能讓更多組合技同時成立，就用成立數最多的
    # （被搶走搭檔的人可以改和別人組）
    sel = lambda do |list|
      used = {}; out = []
      list.each do |y, m2, pos|
        next if m2.any? { |c| used[c] }
        m2.each { |c| used[c] = true }
        out.push(y)
      end
      out
    end
    la = rows.sort_by { |y, m2, pos| [-m2.size, (m2.include?(SATAN) ? 1 : 0), (cpos.has_key?(y) ? 0 : 1), pos] }
    lb = rows.sort_by { |y, m2, pos| [-m2.size, (m2.include?(SATAN) ? 1 : 0), pos] }
    score = lambda do |list|
      # 依人數由大到小比較（人數多的優先），再比成立的組合技數
      list.map { |y| arr($scombo_cha[y]).size }.sort.reverse
    end
    better = lambda do |a, b|
      sa = score.call(a); sb = score.call(b)
      n = [sa.size, sb.size].max
      r = 0
      for i in 0...n
        x = sa[i].to_i; z = sb[i].to_i
        if x != z
          r = (x > z ? 1 : -1)
          break
        end
      end
      r > 0
    end
    chosen = sel.call(la)
    tries = [lb]
    la.first(40).each { |r| tries.push([r] + (la - [r])) }   # 從不同組合技起頭各試一次
    tries.each do |lst|
      c = sel.call(lst)
      chosen = c if better.call(c, chosen)
    end
    chosen.each { |y| return [y, sigof[y]] if cpos.has_key?(y) }
    nil
  rescue StandardError
    nil
  end

  # 826 改為單體
  ALL52_SKILLS.delete(826)
  ALL52_LABELS.delete(836)
  def self.fix_scope53
    return if $data_skills == nil or @fix_scope53_data.equal?($data_skills)
    sk = $data_skills[826]
    sk.scope = 1 if sk != nil and sk.scope == 2
    @fix_scope53_data = $data_skills
  rescue StandardError
  end

  { 727 => "雙重魔貫光殺炮(比克＆F悟飯)", 873 => "FOS射擊(F悟飯＆多達布)",
    793 => "我會把那時欠的人情還你！(18號)", 794 => "我會把那時欠的人情還你！(16號)",
    808 => "雙重皇家攻擊" }.each do |k, v|
    COMBO_TW[k] = v
    MENU_SKILL_TW[k] = v
  end
  @combo_tw_inst = nil

  class << self
    alias_method :kad_enh_enforce_fix53, :enforce unless method_defined?(:kad_enh_enforce_fix53)
    def enforce
      kad_enh_enforce_fix53
      fix_scope53 rescue nil
      install_combo_tw rescue nil
    end
  end
end

# 在最內層（原版讀表）之後立刻修正，讓之後補上的撒旦列、變身型態列都以修正後的資料為準
module Share
  if method_defined?(:kad_enh_set_scombo) or private_method_defined?(:kad_enh_set_scombo)
    alias_method :kad_enh_set_scombo_raw53, :kad_enh_set_scombo unless method_defined?(:kad_enh_set_scombo_raw53) or private_method_defined?(:kad_enh_set_scombo_raw53)
    def kad_enh_set_scombo(*args)
      r = kad_enh_set_scombo_raw53(*args)
      KAD_ENH.fix_scombo53
      r
    end
  end
end

#==============================================================================
# ■ 第五十三次：新合體演出（使用者指定）
#   對象：超激烈戰合擊(812)、讓開！我來破壞！(816)、讓開！混蛋！(817)、謝了飲茶改！(826)、戰場的女神(838)、
#         弟子組合攻擊(862)、快走開！(864)、師徒攻擊？(875)、曖昧愛愛氣圓斬(721)
#   1. 依成員順序，每位成員各自播放自己招式的「飛入→集氣」（含角色大圖，播到招式飛向敵人前為止，不顯示眼部特寫）。
#   2. 依同一順序，由上而下逐一出現成員的眼部特寫（第 1、3、5 位從左側滑入，第 2、4 位從右側滑入）。
#   3. 所有成員的招式特效（氣功波、能量彈、氣圓斬…）排在一起同時飛到敵人身前，接原版爆炸傷害。
#   4. 全體攻擊（838、864、721）第 2 個敵人起只播第 3 步。
#   5. 撒旦頂替時，該段由撒旦演出「被頂替者原本的招式」（圖換成撒旦）；一律播 Z3 演出。
#   琪琪的飛行特效改用「氣功爆彈」（超級氣功爆彈維持原樣）；撒旦改用「龜派氣功（悟空、克林版）」，
#   與氣圓斬有關的撒旦（頂替氣圓斬的成員，或自己使用氣圓斬類招式）改用與克林相同的氣圓斬。
#==============================================================================
module KAD_ENH
  GRP53_LABELS = {}
  [812, 816, 817, 826, 838, 862, 864, 875, 721].each { |c| GRP53_LABELS[c + 10] = true }
  GRP53_FINAL = 45          # 最後一段借用爆裂魔光炮(Z3 圖樣 1135)的傷害段
  GRP53_FINAL_PAT = 1135
  # 各招 Z3 本體圖樣：播到這一格為止（發射前）
  #   （使用者指定：集氣中與發射瞬間的角色大圖都保留；先衝到敵人面前的段落也照原版保留，
  #     播到招式飛向敵人之前為止）
  #   （停在原版切換到敵人畫面那一格之前，避免閃過一格敵人畫面）
  GRP53_CUT = { 2127 => 720, 1135 => 90, 2147 => 130, 1224 => 111, 2274 => 91, 1146 => 2, 1102 => 2,
                2225 => 301, 2175 => 509, 2207 => 341, 2298 => 351, 2360 => 305, 2342 => 638, 2246 => 361,
                2153 => 429, 2154 => 399, 2165 => 552, 2294 => 2, 1126 => 212, 2164 => 250, 2341 => 212,
                1101 => 61, 325 => 73, 2494 => 2, 1249 => 102, 1248 => 111 }
  # 招式特效：[圖名, 來源x, 來源y, 寬, 高, 種類]（:beam 氣功波（尾端往左補滿）、:shot 單發、:disc 氣圓斬）
  #   來源範圍都切到圖案本身的外框（能量彈圖格中間的小氣彈另外切出），各道特效前端才會對齊
  GRP53_WAVE = ["Z3_戦闘_必殺技_エネルギー波", 0, 0, 400, 28, :beam]
  GRP53_PROJ = {
    27 => ["Z3_戦闘_必殺技_エネルギー波_半円", 0, 128, 700, 128, :beam],
    26 => ["Z3_戦闘_必殺技_エネルギー波_特大", 0, 0, 400, 192, :beam],
    241 => ["Z3_戦闘_必殺技_エネルギー波_特大", 0, 0, 400, 192, :beam],
    54 => ["Z3_戦闘_必殺技_エネルギー波_特大", 0, 0, 400, 192, :beam],
    35 => ["Z3_戦闘_必殺技_エネルギー弾4(緑)", 0, 0, 190, 126, :shot],
    47 => ["Z3_戦闘_必殺技_エネルギー波_大", 0, 0, 400, 92, :beam],
    124 => ["Z3_戦闘_必殺技_エネルギー波_中_敵_青", 0, 0, 400, 80, :beam],
    292 => ["Z3_戦闘_必殺技_エネルギー波_中_敵_青", 0, 0, 400, 80, :beam],
    174 => ["Z3_戦闘_必殺技_エネルギー弾4(青)", 0, 0, 190, 126, :shot],
    125 => ["Z3_戦闘_必殺技_エネルギー弾4(青)", 0, 0, 190, 126, :shot],
    260 => ["Z3_戦闘_必殺技_エネルギー弾4(青)", 0, 0, 190, 126, :shot],
    75 => ["Z3_戦闘_必殺技_エネルギー弾4", 0, 0, 190, 126, :shot],
    61 => ["Z3_戦闘_必殺技_エネルギー弾", 304, 48, 32, 32, :shot],
    81 => ["Z3_戦闘_必殺技_エネルギー弾", 304, 48, 32, 32, :shot],
    286 => ["Z3_戦闘_必殺技_エネルギー弾", 304, 48, 32, 32, :shot],
    290 => ["Z3_戦闘_必殺技_エネルギー弾(青)", 304, 48, 32, 32, :shot],
    198 => ["Z3_戦闘_必殺技_エネルギー波_大_敵_青", 0, 0, 400, 122, :beam],
    242 => ["Z3_戦闘_必殺技_エネルギー波_半円(青)", 0, 128, 700, 128, :beam],
    146 => ["Z3_戦闘_必殺技_エネルギー波_半円(青)", 0, 128, 700, 128, :beam],
    53 => ["Z3_戦闘_必殺技_エネルギー波_半円(緑)", 0, 128, 700, 128, :beam],
    64 => ["Z3_戦闘_必殺技_気円斬", 0, 0, 126, 30, :disc],
    65 => ["Z3_戦闘_必殺技_気円斬", 0, 0, 126, 30, :disc],
    194 => ["Z3_戦闘_必殺技_気円斬", 0, 0, 126, 30, :disc]
  }
  # 使用者指定：琪琪改用「氣功爆彈」、撒旦改用「龜派氣功（悟空、克林版）」的飛行特效
  #   （原版 Z3：氣功爆彈與悟空／克林的龜派氣功飛行時都是「エネルギー弾2」氣彈）
  GRP53_KIKOU = ["Z3_戦闘_必殺技_エネルギー弾2", 0, 0, 96, 64, :shot]
  GRP53_KAME  = ["Z3_戦闘_必殺技_エネルギー弾2", 0, 0, 96, 64, :shot]
  GRP53_CHICHI = 10
  GRP53_SUPER_KIKOU = 104
  GRP53_CUT_STEP = 12       # 每位眼部特寫滑入格數
  GRP53_CUT_HOLD = 30       # 全員出現後停留格數
  GRP53_CUT_H = 64
  GRP53_CUT_GAP = 4
  GRP53_SCREEN_H = 356
  GRP53_FLY = 27            # 齊發飛行格數（同魔．狼．鶴）
  GRP53_HIT_RIGHT = 348     # 特效前端最後停的位置（同魔．狼．鶴）
  GRP53_BAND_TOP = 80       # 齊發排列範圍（以敵人為中心）
  GRP53_BAND_H = 176

  # 取代舊的串連設定
  [731, 848, 872, 874, 885].each { |l| CHAIN_ANIM.delete(l); CHAIN_ACTOR.delete(l) }
  ALL_TARGET_COMBO47.delete(721)
  [731, 848, 874].each { |l| ALL52_CHAIN[l] = 0; ALL52_LABELS.delete(l) }

  def self.grp53_build(scene, label)
    mem = $tmp_btl_ani_scombo_cha
    mem = scene.instance_variable_get(:@btl_ani_scombo_cha) unless mem.is_a?(Array)
    tec = scene.instance_variable_get(:@btl_ani_scombo_flag_tec)
    return nil unless mem.is_a?(Array) and tec.is_a?(Array)
    mem = mem.map { |v| v.to_i }
    tec = tec.map { |v| v.to_i }
    return nil if mem.size < 2 or mem.size != tec.size or mem.size > 5
    labs = []
    segt = []
    no = label.to_i - 10
    mem.each_index do |i|
      t = tec[i]
      if mem[i] == SATAN
        # 使用者指定：撒旦頂替的段落播放「被頂替者原本的招式」演出（圖換成撒旦）
        begin
          cand = []
          satan_row_originals(no, mem).each do |x|
            ot = arr($scombo_flag_tec[x]).map { |v| v.to_i }[i]
            cand.push(ot) if ot.is_a?(Integer) and ot > 0 and ANIM_LABELS[2][ot + 10] and !cand.include?(ot)
          end
          # 撒旦用的招式與哪一個原版寫法相同（或同名）就播那一個；都不符合時用第一個原版寫法
          hit = cand.find { |o| o == tec[i] or skill_same?(tec[i], o) }
          t = (hit || cand.first || tec[i])
        rescue StandardError
        end
      end
      l = t + 10
      l = SATAN_ANIM[l] if mem[i] == SATAN and SATAN_ANIM[l] != nil
      return nil unless ANIM_LABELS[2][l]
      labs.push(l)
      segt.push(t)
    end
    {:label => label, :mem => mem, :tec => tec, :segt => segt, :labs => labs, :n => mem.size}
  rescue StandardError
    nil
  end

  def self.grp53_info(scene)
    i = scene.instance_variable_get(:@kad_grp53)
    src = scene.instance_variable_get(:@kad_chain_src)
    return i if i.is_a?(Hash) and i[:label] == src
    i = grp53_build(scene, src)
    scene.instance_variable_set(:@kad_grp53, i)
    i
  end

  def self.grp53_chain(scene, label)
    ch = scene.instance_variable_get(:@kad_chain)
    if ch == nil
      info = grp53_build(scene, label)
      return nil if info == nil
      scene.instance_variable_set(:@kad_grp53, info)
      scene.instance_variable_set(:@kad_chain, info[:labs] + [GRP53_FINAL])
      scene.instance_variable_set(:@kad_chain_src, label)
      scene.instance_variable_set(:@kad_chain_stage, 0)
    elsif scene.instance_variable_get(:@kad_chain_src) != label
      return nil
    end
    info = grp53_info(scene)
    return nil if info == nil
    list = scene.instance_variable_get(:@kad_chain)
    st = scene.instance_variable_get(:@kad_chain_stage)
    st = 0 unless st.is_a?(Integer) and st >= 0 and st < list.size
    if st < info[:n]
      c = info[:mem][st]
      scene.instance_variable_set(:@btl_ani_cha_chg_no, c)
      if c == SATAN
        t = (info[:segt] || info[:tec])[st]
        self.sat_sid = ((SAT_OWN_ANIM.include?(t) or satan_gain?(t)) ? t : nil)
      else
        self.sat_sid = nil
      end
    else
      scene.instance_variable_set(:@btl_ani_cha_chg_no, 0)
      self.sat_sid = nil
    end
    list[st]
  rescue StandardError
    nil
  end

  # 撒旦這一格是否與氣圓斬有關：撒旦自己的招式是氣圓斬類，或被頂替成員原本的招式是氣圓斬類
  GRP53_DISC_TECS = [64, 65, 194]
  def self.grp53_disc_slot?(info, k)
    return true if GRP53_DISC_TECS.include?(info[:tec][k])
    no = info[:label].to_i - 10
    mem = info[:mem]
    satan_row_originals(no, mem).each do |x|
      t = arr($scombo_flag_tec[x]).map { |v| v.to_i }
      return true if GRP53_DISC_TECS.include?(t[k])
    end
    false
  rescue StandardError
    false
  end

  GRP53_CACHE_MAX = 64
  def self.grp53_scaled(nm, pic, sx, sy, w, h, dw, dh)
    @grp53_cache = {} unless @grp53_cache.is_a?(Hash)
    key = [nm, sx, sy, w, h, dw, dh]
    b = @grp53_cache[key]
    return b if b != nil and !b.disposed?
    if @grp53_cache.size >= GRP53_CACHE_MAX
      @grp53_cache.each_value { |v| v.dispose rescue nil }
      @grp53_cache = {}
    end
    b = Bitmap.new(dw, dh)
    b.stretch_blt(Rect.new(0, 0, dw, dh), pic, Rect.new(sx, sy, w, h))
    @grp53_cache[key] = b
    b
  rescue StandardError
    nil
  end

  def self.grp53_active?(scene)
    scene != nil and scene.instance_variable_get(:@kad_chain).is_a?(Array) and
      GRP53_LABELS[scene.instance_variable_get(:@kad_chain_src)] == true
  rescue StandardError
    false
  end

  class << self
    alias_method :kad_enh_chain_label_grp53, :chain_label unless method_defined?(:kad_enh_chain_label_grp53)
    def chain_label(scene, label)
      if GRP53_LABELS[label]
        r = grp53_chain(scene, label)
        return r if r != nil
      end
      kad_enh_chain_label_grp53(scene, label)
    end

    alias_method :kad_enh_anim_progress_grp53, :anim_progress unless method_defined?(:kad_enh_anim_progress_grp53)
    def anim_progress(p, label)
      begin
        return 2 if ANIM_LABELS[2][label] and grp53_active?(cur_scene)
      rescue StandardError
      end
      kad_enh_anim_progress_grp53(p, label)
    end
  end
end

class Scene_Db_Battle_Anime
  alias_method :kad_enh_anime_pattern_grp53, :anime_pattern unless method_defined?(:kad_enh_anime_pattern_grp53) or private_method_defined?(:kad_enh_anime_pattern_grp53)
  def anime_pattern(n, *args)
    if @kad_chain != nil and KAD_ENH::GRP53_LABELS[@kad_chain_src]
      begin
        info = KAD_ENH.grp53_info(self)
        if info != nil
          st = @kad_chain_stage.to_i
          if st < info[:n]
            cut = KAD_ENH::GRP53_CUT[n]
            if cut != nil and @battle_anime_frame >= cut
              # 這位成員播到發射前為止
              @tec_output_back = false
              @ray_anime_type = 0
              @ray_anime_frame = 0
              @effect_anime_pattern = 0
              @chr_cutin = false
              @chr_cutin_flag = false
              anime_pattern_fromat
              return @battle_anime_result + 1
            end
            r = kad_enh_anime_pattern_grp53(n, *args)
            # 成員各自的段落不顯示眼部特寫（最後統一顯示）
            @chr_cutin = false
            @chr_cutin_flag = false
            return r
          else
            if n == 31 or n == 32
              set_chr_display_out   # 第五十三次：最後一段開頭不閃過發動者（原版這兩格會畫出發動者）
              @chr_cutin = false
              @chr_cutin_flag = false
              @tec_output_back = false
              anime_pattern_fromat
              return @battle_anime_result + 1
            end
            return kad_grp53_final(info) if n == KAD_ENH::GRP53_FINAL_PAT
          end
        end
      rescue StandardError => e
        KAD_ENH.log("新合體演出出錯：" + e.message.to_s) rescue nil
      end
    end
    kad_enh_anime_pattern_grp53(n, *args)
  end

  def kad_grp53_cutins(info)
    l = []
    info[:mem].each do |c|
      v = nil
      begin
        rect, pic = set_battle_cutin_name(c)
        v = [rect, pic] if rect.is_a?(Rect) and pic != nil
      rescue StandardError
        v = nil
      end
      l.push(v)
    end
    l
  end

  def kad_grp53_draw_proj(sp, front, yc, lh, f)
    nm = sp[0]
    sx = sp[1]; sy = sp[2]; w = sp[3]; h = sp[4]
    s = (h > lh ? lh.to_f / h : 1.0)
    dh = (h * s).round
    dh = 1 if dh < 1
    dw = (w * s).round
    dw = 1 if dw < 1
    y = (yc - dh / 2.0).round
    case sp[5]
    when :disc
      kad_grp53_put(nm, sx, sy + ((f / 2) % 6) * h, w, h, front - dw, y, dw, dh)
    when :shot
      kad_grp53_put(nm, sx, sy, w, h, front - dw, y, dw, dh)
    else
      x = front - dw
      kad_grp53_put(nm, sx, sy, w, h, x, y, dw, dh)
      # 尾端往左補滿（用圖左半段的光柱本體）
      bw = w / 2
      bdw = (bw * s).round
      bdw = 1 if bdw < 1
      k = 0
      while x > 0 and k < 20
        x -= bdw
        kad_grp53_put(nm, sx, sy, bw, h, x, y, bdw, dh)
        k += 1
      end
    end
  end

  # 縮放後的圖先畫到暫存圖（完全在範圍內），再用一般 blt 貼上（超出畫面邊緣的部分由 blt 正常裁切）
  def kad_grp53_put(nm, sx, sy, w, h, x, y, dw, dh)
    pic = Cache.picture(nm)
    if dw == w and dh == h
      @back_window.contents.blt(x, y, pic, Rect.new(sx, sy, w, h))
      return
    end
    b = KAD_ENH.grp53_scaled(nm, pic, sx, sy, w, h, dw, dh)
    if b != nil
      @back_window.contents.blt(x, y, b, Rect.new(0, 0, dw, dh))
    else
      @back_window.contents.stretch_blt(Rect.new(x, y, dw, dh), pic, Rect.new(sx, sy, w, h))
    end
  end

  def kad_grp53_final(info)
    f = @battle_anime_frame
    nm = info[:n]
    cl = (@all_attack_count.to_i <= 1 ? nm * KAD_ENH::GRP53_CUT_STEP + KAD_ENH::GRP53_CUT_HOLD : 0)
    if f == 0
      @tec_output_back = false
      @chr_cutin_flag = false
      @chr_cutin = false
      @effect_anime_pattern = 0
      @ray_anime_type = 0
      @ray_anime_frame = 0
      set_chr_display_out
      # 成員段落中有衝到敵人面前的招式，敵人姿勢回到站姿
      battle_anime_change 1, 0
      KAD_ENH.sat_sid = nil
      @kad_grp53_cut = (cl > 0 ? kad_grp53_cutins(info) : [])
    end
    output_battle_anime(@output_anime_type, @output_anime_type_y, @btl_ani_cha_chg_no)
    if f < cl
      # 眼部特寫：依序由上而下，單數位從左、雙數位從右滑入
      cuts = @kad_grp53_cut.is_a?(Array) ? @kad_grp53_cut : []
      tot = nm * KAD_ENH::GRP53_CUT_H + (nm - 1) * KAD_ENH::GRP53_CUT_GAP
      y0 = (KAD_ENH::GRP53_SCREEN_H - tot) / 2
      y0 = 0 if y0 < 0
      for k in 0...nm
        st = k * KAD_ENH::GRP53_CUT_STEP
        next if f < st
        Audio.se_play("Audio/SE/" + "Z1 高速移動") if f == st
        v = cuts[k]
        next if v == nil
        p = (f - st + 1).to_f / KAD_ENH::GRP53_CUT_STEP
        p = 1.0 if p > 1.0
        off = (640 * (1.0 - p)).round
        x = (k % 2 == 0 ? -off : off)
        @back_window.contents.blt(x, y0 + k * (KAD_ENH::GRP53_CUT_H + KAD_ENH::GRP53_CUT_GAP), v[1], v[0])
      end
      return @battle_anime_result
    end
    g = f - cl
    if g == 0
      Audio.se_play("Audio/SE/" + "Z1 エネルギー波2")
      Audio.se_play("Audio/SE/" + "Z3 エネルギー波")
    end
    if g >= 1 and g <= KAD_ENH::GRP53_FLY
      front = KAD_ENH::GRP53_HIT_RIGHT - (KAD_ENH::GRP53_FLY - g) * RAY_SPEED
      pitch = KAD_ENH::GRP53_BAND_H.to_f / nm
      lh = pitch * 1.3
      lh = 30.0 if lh < 30.0
      for k in 0...nm
        t = info[:tec][k]
        c = info[:mem][k]
        if c == KAD_ENH::SATAN and KAD_ENH.grp53_disc_slot?(info, k)
          sp = KAD_ENH::GRP53_PROJ[65]      # 撒旦：與氣圓斬有關（頂替氣圓斬的成員或自己用氣圓斬）→ 與克林氣圓斬／氣圓烈斬相同的氣圓斬
        elsif c == KAD_ENH::SATAN
          sp = KAD_ENH::GRP53_KAME          # 撒旦：其餘一律龜派氣功（悟空、克林版）樣式
        elsif c == KAD_ENH::GRP53_CHICHI and t != KAD_ENH::GRP53_SUPER_KIKOU
          sp = KAD_ENH::GRP53_KIKOU         # 琪琪：氣功爆彈樣式（超級氣功爆彈維持原樣）
        else
          sp = KAD_ENH::GRP53_PROJ[t] || KAD_ENH::GRP53_WAVE
        end
        yc = KAD_ENH::GRP53_BAND_TOP + pitch * (k + 0.5)
        begin
          kad_grp53_draw_proj(sp, front, yc, lh, g)
        rescue StandardError
          kad_grp53_draw_proj(KAD_ENH::GRP53_WAVE, front, yc, lh, g) rescue nil
        end
      end
    end
    if g > KAD_ENH::GRP53_FLY
      anime_pattern_fromat
      return @battle_anime_result + 1
    end
    @battle_anime_result
  end
end

# 新合體演出／魔．狼．鶴：成員段落中，原版「飛入」「移至發動畫面」最後一格固定畫發動者（未指定角色）一格，
# 改畫該段成員，避免閃過其他人。
class Scene_Db_Battle_Anime
  alias_method :kad_enh_output_battle_anime_grp53, :output_battle_anime unless method_defined?(:kad_enh_output_battle_anime_grp53) or private_method_defined?(:kad_enh_output_battle_anime_grp53)
  def output_battle_anime(n = 0, y = 0, cha_chg_no = 0)
    begin
      if cha_chg_no == 0 and @attackcourse == 0 and @kad_chain.is_a?(Array) and @btl_ani_cha_chg_no.is_a?(Integer) and @btl_ani_cha_chg_no != 0
        st = @kad_chain_stage.to_i
        if KAD_ENH::GRP53_LABELS[@kad_chain_src]
          info = KAD_ENH.grp53_info(self)
          cha_chg_no = @btl_ani_cha_chg_no if info != nil and st < info[:n]
        elsif @kad_chain_src == KAD_ENH::MLT_LABEL and st <= 2
          cha_chg_no = @btl_ani_cha_chg_no
        end
      end
    rescue StandardError
    end
    kad_enh_output_battle_anime_grp53(n, y, cha_chg_no)
  end
end

#==============================================================================
# ■ 第五十三次：撒旦頂替組合技只保留「同一招／同名招」寫法（使用者指定）
#   撒旦已學會各角色的必殺技；每個頂替位置都有「撒旦用和被頂替者同一招（或撒旦同名版本）」的寫法。
#   另外依威力分級換成撒旦自己招式的「代用招」寫法（例：頂替大爆炸攻擊卻用爆發波）全部停用
#   （劇情進度條件設為不可能達成：選單不列出、戰鬥不發動；不刪資料列，其他列編號不變）。
#==============================================================================
module KAD_ENH
  def self.satan_sub_off53
    return unless $scombo_cha.is_a?(Array) and $scombo_flag_tec.is_a?(Array) and $scombo_chk_scenario_progress.is_a?(Array)
    @scombo_by_no = nil
    off = 0
    for x in 0..$scombo_count.to_i
      mem = arr($scombo_cha[x]).map { |v| v.to_i }
      p = mem.index(SATAN)
      next if p == nil
      tec = arr($scombo_flag_tec[x]).map { |v| v.to_i }
      no = $scombo_no[x].to_i
      origs = []
      satan_row_originals(no, mem).each do |y|
        t = arr($scombo_flag_tec[y]).map { |v| v.to_i }[p]
        origs.push(t) if t.is_a?(Integer) and t > 0
      end
      next if origs.empty?
      # 同一組合技有多種原版寫法（例：悟飯用激烈魔閃光或超級龜派氣功）時，符合任一種就保留
      next if origs.any? { |o| tec[p] == o or skill_same?(tec[p], o) }
      $scombo_chk_scenario_progress[x] = FIX53_OFF_PROGRESS
      off += 1
    end
    log("撒旦代用招組合技列停用 " + off.to_s + " 列") rescue nil
  rescue StandardError => e
    log("撒旦代用招組合技列停用失敗 " + e.message.to_s) rescue nil
  end
end
module Share
  alias_method :kad_enh_set_scombo_sub53, :set_scombo unless method_defined?(:kad_enh_set_scombo_sub53) or private_method_defined?(:kad_enh_set_scombo_sub53)
  def set_scombo(*args)
    r = kad_enh_set_scombo_sub53(*args)
    KAD_ENH.satan_sub_off53
    r
  end
end

#==============================================================================
# ■ 第五十三次：敵人縮小時，少數招式的氣功終點移到縮小後的敵人身上（使用者指定）
#   我方有大猿、巨大化、撒旦銀河超人時，敵人會在格子中央縮成 25%；下列招式原版的氣功／氣彈
#   最後會越過縮小的敵人，改為前端停在縮小後的敵人身上（只在敵人畫面、敵人縮小時調整，其餘不變）：
#   組合技 賽亞攻擊(多瑪＆普普堅)、賽亞攻擊(莎莉巴＆多達布)、超操氣圓烈斬；
#   撒旦出招 神秘閃光、擴散能量波、操氣彈。
#   （不要欺負媽媽！、爆裂沖擊、烈弧攻擊是由上往下的直向氣功，本來就打在敵人中央，不調整）
#==============================================================================
module KAD_ENH
  SMALL53_LABELS = { 742 => true, 744 => true, 824 => true, 156 => true, 73 => true, 83 => true }
  SMALL53_PICS = ["戦闘_必殺技_エネルギー波_大_敵_青", "戦闘_必殺技_エネルギー波_小_敵_青", "戦闘_必殺技_超元気玉_弾",
                  "戦闘_必殺技_エネルギー波_半円(青)", "必殺技_超カメハメ波(球点滅)", "必殺技_繰気弾(球点滅中)"]
  SMALL53_STOP = 56          # 前端停在敵人圖格左緣＋56（縮小後的敵人約在 +36～+60）
  class << self
    attr_accessor :small53
  end

  def self.small53_pic?(filename)
    return false unless filename.is_a?(String) and filename.size > 3
    rest = filename[3..-1]
    SMALL53_PICS.include?(rest)
  rescue StandardError
    false
  end

  # 每格演出時判斷：是不是要調整的招式、此刻是否在敵人畫面且敵人縮小
  def self.small53_for(scene)
    return nil unless scene.instance_variable_get(:@attackcourse) == 0
    return nil unless $cha_set_action.is_a?(Array)
    lab = $cha_set_action[scene.instance_variable_get(:@chanum).to_i]
    return nil unless SMALL53_LABELS[lab]
    ex = scene.instance_variable_get(:@enex).to_i
    ey = scene.instance_variable_get(:@eney).to_i
    return nil unless ey > -96 and ey < 356 and ex > 160 and ex < 480
    return nil unless enemy_small?
    en = $data_enemies[scene.instance_variable_get(:@enedatenum)] rescue nil
    return nil if en != nil and en.element_ranks[23] == 1     # 巨大敵人不縮小
    bw = scene.instance_variable_get(:@back_window)
    return nil if bw == nil
    [bw.contents, ex + SMALL53_STOP]
  rescue StandardError
    nil
  end
end

class << Cache
  alias_method :kad_enh_picture_small53, :picture unless method_defined?(:kad_enh_picture_small53)
  def picture(filename)
    bmp = kad_enh_picture_small53(filename)
    begin
      bmp.instance_variable_set(:@kad53_small_proj, true) if KAD_ENH.small53_pic?(filename) and bmp.instance_variable_get(:@kad53_small_proj) != true
    rescue StandardError
    end
    bmp
  end
end

class Scene_Db_Battle_Anime
  alias_method :kad_enh_anime_pattern_small53, :anime_pattern unless method_defined?(:kad_enh_anime_pattern_small53) or private_method_defined?(:kad_enh_anime_pattern_small53)
  def anime_pattern(n, *args)
    KAD_ENH.small53 = (KAD_ENH.small53_for(self) rescue nil)
    kad_enh_anime_pattern_small53(n, *args)
  end

  alias_method :kad_enh_battle_start_small53, :battle_start unless method_defined?(:kad_enh_battle_start_small53) or private_method_defined?(:kad_enh_battle_start_small53)
  def battle_start(*args)
    begin
      kad_enh_battle_start_small53(*args)
    ensure
      KAD_ENH.small53 = nil
    end
  end
end

class Bitmap
  alias_method :kad_enh_blt_small53, :blt unless method_defined?(:kad_enh_blt_small53)
  def blt(x, y, src_bitmap, src_rect, *args)
    begin
      c = KAD_ENH.small53
      if c != nil and c[0].equal?(self) and src_bitmap.instance_variable_get(:@kad53_small_proj) == true and src_rect.is_a?(Rect)
        front = x + src_rect.width
        x -= (front - c[1]) if front > c[1] and x < c[1]
      end
    rescue StandardError
    end
    kad_enh_blt_small53(x, y, src_bitmap, src_rect, *args)
  end
end

#==============================================================================
# ■ 第五十三次：氣圓斬、氣圓烈斬、操氣彈、超級操氣彈系列改為敵方全體攻擊（使用者指定）
#   必殺技：氣圓斬（克林 64、18 號 194、貝吉塔 129）、操氣彈（73）改為全體；
#           氣圓烈斬（65）、超級操氣彈（74）原本就是全體。
#   組合技：操氣氣圓斬（707）、雙重斬擊（762）改為全體；
#           雙重氣圓斬、曖昧愛愛氣圓斬、超操氣圓烈斬、意念氣圓烈斬、魔．狼．鶴 原本就是全體。
#   敵方使用的氣圓斬（貝吉塔、18 號、阿蒙德的敵方版招式）不變。
#   第 2 個敵人起的演出比照第五十二次的全體攻擊做法（不重播飛入與發動畫面，直接播招式本體＋命中）。
#==============================================================================
module KAD_ENH
  ALL_SCOPE53B = [64, 73, 129, 194]
  ALL_COMBO53B = [707, 762]
  (ALL_SCOPE53B + ALL_COMBO53B).each { |s| ALL52_LABELS[s + 10] = true unless ALL52_CHAIN.has_key?(s + 10) }
  # Z3 原版在「必殺技發動畫面」那段就把招式背景改小的（第 2 個敵人起照同樣大小）
  [204, 772].each { |l| ALL52_SMALL_ALWAYS[2].push(l) unless ALL52_SMALL_ALWAYS[2].include?(l) }
  ALL52_SMALL_P2.push(717) unless ALL52_SMALL_P2.include?(717)
  def self.install_all53b
    return if $data_skills == nil or @all53b_data.equal?($data_skills)
    (ALL_SCOPE53B + ALL_COMBO53B).each do |s|
      sk = $data_skills[s]
      sk.scope = 2 if sk != nil and sk.scope == 1
    end
    @all53b_data = $data_skills
  rescue StandardError
  end
  class << self
    alias_method :kad_enh_enforce_all53b, :enforce unless method_defined?(:kad_enh_enforce_all53b)
    def enforce
      kad_enh_enforce_all53b
      install_all53b rescue nil
    end
  end
end

#==============================================================================
# ■ 第五十三次：氣圓斬、操氣彈系列改為全體攻擊（使用者指定）
#   必殺技：氣圓斬（克林 64、貝吉塔 129、18 號 194）、操氣彈（飲茶 73）改為敵方全體；
#           氣圓烈斬（65）、超級操氣彈（74）原版就是全體。
#   組合技：凡是原版成員用到「全體攻擊必殺技」的組合技一律全體。依此規則新增：
#           操氣氣圓斬（707：克林氣圓斬＋飲茶操氣彈）、雙重斬擊（762：克林氣圓斬＋特蘭克斯劍擊）；
#           其餘用到全體招式的組合技（雙重氣圓斬、超操氣圓烈斬、意念氣圓烈斬、曖昧愛愛氣圓斬、雙重爆裂系列等）原本已是全體。
#   第 2 個敵人起的演出比照第五十二次：不重播飛入與發動畫面，直接播招式本體＋命中。
#   敵方使用的同名招式（敵人版氣圓斬）不變。
#==============================================================================
module KAD_ENH
  ALL_SCOPE54.concat([64, 73, 129, 194])
  ALL_COMBO54.concat([707, 762])
  [64, 73, 129, 194, 707, 762].each { |s| ALL52_LABELS[s + 10] = true unless ALL52_CHAIN.has_key?(s + 10) }
end

#==============================================================================
# ■ 第五十四次：撒旦學會所有角色的必殺技（使用者指定）
#   1. 撒旦專屬招式（衝擊波 285、能量波 286、狼牙風風拳 287、殘像拳 289、多重能量波 290、爆發波 291、
#      大能量波 292）廢除，改為直接使用各角色原本的招式（演出不變，人物圖換成撒旦）。
#   2. 撒旦學會所有角色的必殺技（共 120 招）：不含超賽／大猿等變身技，不含巴達克另一組低傷害同名招式
#      （159、160、161、163）。
#   3. 撒旦使用的每一招：消耗 KI＝原角色的一半（無條件進位），基礎傷害＝原角色＋10（原角色自己用時不變）。
#      組合技由撒旦頂替時，基礎值加總也以撒旦那一招＋10 計算。
#   4. 招式清單依原角色順序排列（悟空、比克、悟飯、克林……）；同名招式只在撒旦的清單加註所屬角色
#      （例：龜派氣功(克林)），戰鬥中招式名稱字幕不加註。
#   5. 撒旦在原專屬招式累積的熟練度，轉移到對應的原角色招式（取較高值）。
#   6. 組合技：撒旦頂替時一律使用被頂替者那一招本身（同一招式編號）；其他寫法停用，不再有條件相同的撞招。
#==============================================================================
module KAD_ENH
  SAT55_LIST = [
    1, 2, 5, 6, 7, 18, 19, 26, 27,                 # 悟空
    31, 32, 33, 34, 35, 36, 39, 40, 41,            # 比克
    46, 47, 48, 52, 53, 54,                        # 悟飯
    61, 62, 63, 64, 65,                            # 克林
    71, 72, 73, 74, 75,                            # 飲茶
    81, 82, 83, 84, 85,                            # 天津飯
    91, 92, 93, 94, 95,                            # 餃子
    101, 102, 103, 104, 107,                       # 琪琪
    121, 123, 124, 125, 130,                       # 貝吉塔
    141, 142, 143, 144, 145, 146,                  # 青年
    147, 148, 149, 151, 152, 155,                  # 巴達克
    171, 172, 173, 174, 176, 177, 178, 181,        # 特蘭克斯
    191, 192, 193, 194, 198,                       # 18號
    201, 202, 203, 208,                            # 17號
    211, 212, 213, 214, 215, 216,                  # 16號
    225, 226, 228, 229, 230,                       # 龜仙人
    236, 237, 238, 240, 241, 242,                  # 未來悟飯
    246, 247, 248, 249, 250,                       # 多瑪
    255, 256, 257, 259, 260,                       # 莎莉巴
    265, 266, 267, 268, 269,                       # 多達布
    273, 274, 275, 276, 277                        # 普普堅
  ]
  SAT55_OWNER = {}
  [[3, [1, 2, 5, 6, 7, 18, 19, 26, 27]], [4, [31, 32, 33, 34, 35, 36, 39, 40, 41]], [5, [46, 47, 48, 52, 53, 54]],
   [6, [61, 62, 63, 64, 65]], [7, [71, 72, 73, 74, 75]], [8, [81, 82, 83, 84, 85]], [9, [91, 92, 93, 94, 95]],
   [10, [101, 102, 103, 104, 107]], [12, [121, 123, 124, 125, 130]], [15, [141, 142, 143, 144, 145, 146]],
   [16, [147, 148, 149, 151, 152, 155]], [17, [171, 172, 173, 174, 176, 177, 178, 181]], [21, [191, 192, 193, 194, 198]],
   [22, [201, 202, 203, 208]], [23, [211, 212, 213, 214, 215, 216]], [24, [225, 226, 228, 229, 230]],
   [25, [236, 237, 238, 240, 241, 242]], [27, [246, 247, 248, 249, 250]], [28, [255, 256, 257, 259, 260]],
   [29, [265, 266, 267, 268, 269]], [30, [273, 274, 275, 276, 277]]].each do |c, l|
    l.each { |s| SAT55_OWNER[s] = c }
  end
  SAT55_PLUS = 10
  SAT55_LV_MOVE = {285 => 1, 286 => 2, 287 => 71, 289 => 225, 290 => 247, 291 => 149, 292 => 148}
  SAT55_ORDER = {}
  SAT55_LIST.each_with_index { |s, i| SAT55_ORDER[s] = i }

  # 傷害 +10：沿用撒旦學會招式的加傷害機制（原本 +5、只限部分招式）
  remove_const(:SAT_PLUS)
  SAT_PLUS = SAT55_PLUS
  SAT_PLUS_IDS.replace(SAT55_LIST)
  # 開局解鎖、地圖上補回招式都依這張表
  GRANT_SKILLS[SATAN] = SAT55_LIST.dup

  class << self
    alias_method :kad_enh_satan_gain_ids55, :satan_gain_ids unless method_defined?(:kad_enh_satan_gain_ids55)
    def satan_gain_ids
      return [] if $data_skills == nil
      SAT55_LIST.select { |sid| $data_skills[sid] != nil }
    rescue StandardError
      kad_enh_satan_gain_ids55
    end

    alias_method :kad_enh_satan_sync55, :satan_sync unless method_defined?(:kad_enh_satan_sync55)
    def satan_sync
      kad_enh_satan_sync55
      begin
        a = ($game_actors == nil ? nil : $game_actors[SATAN])
        if a != nil
          for sid in SATAN_BASE
            a.forget_skill(sid) if $data_skills[sid] != nil and a.skill_learn?($data_skills[sid])
          end
        end
      rescue StandardError
      end
      sat55_move_level
      sat55_move_tactic
    end
  end

  # 舊存檔：撒旦專屬招式的熟練度轉到對應的原角色招式（取較高值），轉完歸 0 不再重複轉移
  def self.sat55_move_level
    return unless $cha_skill_level.is_a?(Array)
    mx = ($cha_skill_level_max.is_a?(Integer) ? $cha_skill_level_max : nil)
    SAT55_LV_MOVE.each do |o, s|
      v = $cha_skill_level[o]
      next unless v.is_a?(Integer) and v > 0
      v = mx if mx != nil and v > mx
      c = $cha_skill_level[s]
      $cha_skill_level[s] = v if !c.is_a?(Integer) or c < v
      $cha_skill_level[o] = 0
    end
  rescue StandardError
  end

  # 舊存檔：作戰設定指定的招式若是撒旦專屬招式，改成對應的原角色招式
  def self.sat55_move_tactic
    return unless $cha_tactics.is_a?(Array) and $cha_tactics[7].is_a?(Array)
    v = $cha_tactics[7][SATAN]
    $cha_tactics[7][SATAN] = SAT55_LV_MOVE[v] if SAT55_LV_MOVE.has_key?(v)
  rescue StandardError
  end

  # 撒旦清單中同名招式的加註名稱（技能編號 => 顯示文字）
  def self.sat55_labels
    return {} if $data_skills == nil
    return @sat55_labels if @sat55_labels != nil and @sat55_labels_src.equal?($data_skills)
    groups = {}
    SAT55_LIST.each do |s|
      sk = $data_skills[s]
      next if sk == nil
      k = (MENU_SKILL_TW[s] || sk.description.to_s)
      (groups[k] ||= []).push(s)
    end
    out = {}
    groups.each do |k, ss|
      next if ss.size < 2
      ss.each do |s|
        d = $data_skills[s].description.to_s
        d = k if d == ""
        out[s] = d + "(" + menu_name(SAT55_OWNER[s]) + ")"
      end
    end
    @sat55_labels = out
    @sat55_labels_src = $data_skills
    out
  rescue StandardError
    {}
  end

  # 只在畫撒旦的招式清單時暫時換成加註名稱
  def self.sat55_named(on)
    return yield unless on
    keep = {}
    begin
      sat55_labels.each do |s, nm|
        sk = $data_skills[s]
        next if sk == nil
        keep[s] = sk.description
        sk.description = nm
      end
    rescue StandardError
    end
    begin
      return yield
    ensure
      keep.each { |s, d| $data_skills[s].description = d rescue nil }
    end
  end

  # 組合技基礎值：撒旦頂替的那一招也 +10
  class << self
    alias_method :kad_enh_combo_base55, :combo_base54 unless method_defined?(:kad_enh_combo_base55)
    def combo_base54(scene)
      r = kad_enh_combo_base55(scene)
      begin
        if r != nil
          mem = scene.instance_variable_get(:@btl_ani_scombo_cha)
          tec = scene.instance_variable_get(:@btl_ani_scombo_flag_tec)
          if mem.is_a?(Array) and tec.is_a?(Array)
            mem.each_with_index do |c, i|
              r = [r[0], r[1] + SAT55_PLUS] if c.to_i == SATAN and SAT55_LIST.include?(tec[i].to_i)
            end
          end
        end
      rescue StandardError
      end
      r
    end
  end

  # 撒旦頂替：只保留「撒旦用被頂替者那一招本身」的寫法；同一組合技完全相同的列只留第一列
  def self.satan_sub_off53
    return unless $scombo_cha.is_a?(Array) and $scombo_flag_tec.is_a?(Array) and $scombo_chk_scenario_progress.is_a?(Array)
    @scombo_by_no = nil
    off = 0
    seen = {}
    for x in 0..$scombo_count.to_i
      mem = arr($scombo_cha[x]).map { |v| v.to_i }
      p = mem.index(SATAN)
      next if p == nil
      next if $scombo_chk_scenario_progress[x].to_i >= FIX53_OFF_PROGRESS
      tec = arr($scombo_flag_tec[x]).map { |v| v.to_i }
      no = $scombo_no[x].to_i
      origs = []
      satan_row_originals(no, mem).each do |y|
        t = arr($scombo_flag_tec[y]).map { |v| v.to_i }[p]
        origs.push(t) if t.is_a?(Integer) and t > 0
      end
      next if origs.empty?
      key = [no, mem, tec, $scombo_chk_flag_ssaiya[x], $scombo_chk_flag_ssaiya_cha[x], $scombo_chk_flag_ssaiya_put[x], $scombo_chk_flag_oozaru_put[x]].inspect
      if origs.include?(tec[p]) and !seen[key]
        seen[key] = true
        next
      end
      $scombo_chk_scenario_progress[x] = FIX53_OFF_PROGRESS
      off += 1
    end
    log("撒旦頂替組合技：非原招式寫法停用 " + off.to_s + " 列") rescue nil
  rescue StandardError => e
    log("撒旦頂替組合技列整理失敗 " + e.message.to_s) rescue nil
  end
end

# 撒旦的招式清單依原角色順序
class Game_Actor
  alias_method :kad_enh_skills55, :skills unless method_defined?(:kad_enh_skills55)
  def skills
    r = kad_enh_skills55
    begin
      if @actor_id == KAD_ENH::SATAN
        o = KAD_ENH::SAT55_ORDER
        r = r.sort_by { |s| s == nil ? [2, 0] : (o.has_key?(s.id) ? [0, o[s.id]] : [1, s.id]) }
      end
    rescue StandardError
    end
    r
  end
end

class Scene_Db_Status
  if method_defined?(:output_technique) or private_method_defined?(:output_technique)
    alias_method :kad_enh_output_technique55, :output_technique unless method_defined?(:kad_enh_output_technique55) or private_method_defined?(:kad_enh_output_technique55)
    def output_technique(*args)
      on = false
      begin
        on = ($partyc[@@cursorstate] == KAD_ENH::SATAN)
      rescue StandardError, NameError
        on = false
      end
      KAD_ENH.sat55_named(on) { kad_enh_output_technique55(*args) }
    end
  end
end

class Scene_Db_Battle
  if method_defined?(:output_technique) or private_method_defined?(:output_technique)
    alias_method :kad_enh_output_technique55, :output_technique unless method_defined?(:kad_enh_output_technique55) or private_method_defined?(:kad_enh_output_technique55)
    def output_technique(*args)
      on = false
      begin
        on = ($partyc[@@battle_cha_cursor_state] == KAD_ENH::SATAN)
      rescue StandardError, NameError
        on = false
      end
      KAD_ENH.sat55_named(on) { kad_enh_output_technique55(*args) }
    end
  end
end

class Scene_Db_Tactics_Menu
  if method_defined?(:output_status) or private_method_defined?(:output_status)
    alias_method :kad_enh_output_status55, :output_status unless method_defined?(:kad_enh_output_status55) or private_method_defined?(:kad_enh_output_status55)
    def output_status(*args)
      on = false
      begin
        on = ($partyc[@cursorstate] == KAD_ENH::SATAN)
      rescue StandardError
        on = false
      end
      KAD_ENH.sat55_named(on) { kad_enh_output_status55(*args) }
    end
  end
end

class KadEnhMenu
  if method_defined?(:skill_rows) or private_method_defined?(:skill_rows)
    alias_method :kad_enh_skill_rows55, :skill_rows unless method_defined?(:kad_enh_skill_rows55) or private_method_defined?(:kad_enh_skill_rows55)
    def skill_rows(list)
      r = kad_enh_skill_rows55(list)
      begin
        a = actor
        if a != nil and a.id == KAD_ENH::SATAN
          lb = KAD_ENH.sat55_labels
          r.each do |row|
            next unless row.is_a?(Hash)
            list.each { |sid| row[:label] = lb[sid] if lb[sid] != nil and row[:label] == KAD_ENH.menu_skill_name(sid) }
          end
        end
      rescue StandardError
      end
      r
    end
  end
end

# 第五十四次：撒旦單獨使用新學會的招式時，演出中直接以檔名讀取的原角色圖
# （例：青年「那美戰士」的必殺技圖、17 號「能量波動」大圖、未來悟飯「魔貫光殺炮」切入圖），
# 撒旦專用替換表沒有的，改用「撒旦頂替該角色出組合技」時的同一張撒旦版圖。
module KAD_ENH
  SAT55_NEW = SAT55_LIST - SATAN_GAIN54
  def self.sat55_solo_pic(filename)
    sid = sat_sid
    return nil if sid == nil or !filename.is_a?(String)
    return nil unless SAT55_NEW.include?(sid)   # 只處理本次新學的招式，原本已學的招式維持原設定
    return nil if SAT_BIGPIC[filename] != nil
    map = SAT_COMBO_PIC[filename]
    return nil if map == nil
    own = SAT55_OWNER[sid]
    return nil if own == nil
    v = map[SAT_COMBO_GRP[own]]
    return nil if v == nil
    st = satan_stage
    v = sat_sheet_name(true, st, false) if v == :sheet_s
    v = sat_sheet_name(false, st, false) if v == :sheet_n
    v = (v[st] || v[0]) if v.is_a?(Hash)
    (v.is_a?(String) and v != filename and satan_pic_ok?(v)) ? v : nil
  rescue StandardError
    nil
  end
end

class << Cache
  alias_method :kad_enh_picture_sat55, :picture unless method_defined?(:kad_enh_picture_sat55) or private_method_defined?(:kad_enh_picture_sat55)
  def picture(filename)
    nm = nil
    begin
      nm = KAD_ENH.sat55_solo_pic(filename)
    rescue StandardError
      nm = nil
    end
    return picture(nm) if nm != nil
    kad_enh_picture_sat55(filename)
  end
end

# 第五十四次：新學招式中，撒旦同編號圖格是「遠方小人」的姿勢，改成相近的撒旦姿勢
#   特蘭克斯「爆發波」舉手姿勢 → 撒旦舉拳（一般圖 5）；特蘭克斯「魔閃光」、青年「那美戰士」發射姿勢 → 必殺技圖 1；
#   「那美戰士」橫向飛行的戰士 → 必殺技圖 12（飛身）。
module KAD_ENH
  { 173 => {[2273, 1, 9] => [:N, 5]},
    174 => {[2274, 1, 10] => [:S, 1]},
    144 => {[1244, 1, 9] => [:S, 12], [1244, 1, 10] => [:S, 1]} }.each do |sid, h|
    SAT_FRAME_MAPS[sid] = (SAT_FRAME_MAPS[sid] || {}).merge(h)
  end
end

#==============================================================================
# ■ 第五十四次：依使用者在預覽圖上的指定，調整撒旦的姿勢
#   龜仙人「殘像拳」：最後的踢腿改為前一格的出拳姿勢。
#   未來悟飯「魔貫光殺炮」（撒旦單獨使用）：發射姿勢改為一般的發射姿勢（必殺技圖 1）。
#   特蘭克斯「爆發波」（撒旦單獨使用）：舉手姿勢改為正面圖。
#   「雙重魔貫光殺炮(F悟飯＆青年)」撒旦頂替未來悟飯：集氣改正面圖、發射改正面揮拳圖（必殺技圖 1）。
#==============================================================================
module KAD_ENH
  { 225 => {[325, 0, 2] => [:N, 1]},
    240 => {[2340, 1, 13] => [:S, 1]} }.each do |sid, h|
    SAT_FRAME_MAPS[sid] = (SAT_FRAME_MAPS[sid] || {}).merge(h)
  end
  # [演出, 圖種(0一般/1必殺技), 原格] => [目標, 限定單獨出招的招式, 限定組合技中被頂替的角色]
  SAT55_POSE = {
    [2273, 0, 5]  => [:F, 173, nil],   # 爆發波舉手姿勢（已先對應成一般圖 5）再改正面圖
    [2869, 1, 12] => [:F, nil, [25, 26]],
    [2869, 1, 13] => [[:S, 1], nil, [25, 26]]
  }
  def self.sat55_pose(src_bitmap, src_rect)
    info = src_bitmap.instance_variable_get(:@kad_sat_info)
    return nil unless info.is_a?(Array) and !info[2] and src_rect.is_a?(Rect)
    return nil unless src_rect.x == 0 and src_rect.height == 96 and src_rect.y % 96 == 0
    sc = cur_scene
    return nil if sc == nil or sc.instance_variable_get(:@attackcourse) != 0
    e = SAT55_POSE[[sc.instance_variable_get(:@kad_cur_pat), (info[0] ? 1 : 0), src_rect.y / 96]]
    return nil if e == nil
    if e[1] != nil
      return nil unless sat_sid == e[1] and sc.instance_variable_get(:@scombo_flag) != true
    end
    if e[2] != nil
      m = satan_combo_member(sc)
      return nil unless m != nil and e[2].include?(m.to_i)
    end
    if e[0] == :F
      nm = "加強版_戦闘_サタン正面" + sat_suffix
      return satan_pic_ok?(nm) ? [Cache.picture(nm), Rect.new(0, 0, 96, 96)] : nil
    end
    nm = sat_sheet_name(e[0][0] == :S, info[1], false)
    satan_pic_ok?(nm) ? [Cache.picture(nm), Rect.new(0, e[0][1] * 96, 96, 96)] : nil
  rescue StandardError
    nil
  end
end

class Bitmap
  alias_method :kad_enh_blt_pose55, :blt unless method_defined?(:kad_enh_blt_pose55)
  def blt(x, y, src_bitmap, src_rect, *args)
    r = nil
    begin
      r = KAD_ENH.sat55_pose(src_bitmap, src_rect) if src_bitmap.instance_variable_get(:@kad_sat_info) != nil
    rescue StandardError
      r = nil
    end
    return kad_enh_blt_pose55(x, y, r[0], r[1], *args) if r != nil
    kad_enh_blt_pose55(x, y, src_bitmap, src_rect, *args)
  end
end

#==============================================================================
# ■ 第五十五次（使用者指定）
#   第 3 項：「沉睡的力量」(723) 悟飯（含超賽）改用悟飯自己的魔光炮(46)，原資料是與比克共用的魔光炮(31)；
#            撒旦頂替列由修正後的資料產生，同樣使用 46。
#   第 7 項：青年「那美戰士」(144) 改名「那美克戰士」並改為敵方全體攻擊；
#            「那美克勇士」(861) 改為 比克「魔空包圍彈」(40)＋青年「那美克戰士」(144)，敵方全體攻擊，演出不變。
#   第 11 項：必殺技數值表依使用者第二版表格更新 17 招。
#==============================================================================
module KAD_ENH
  FIX55_723 = { [5, 23] => [46, 214], [18, 23] => [46, 214] }   # [悟飯／超悟飯, 16號] => 新招式（原 [31, 214]）
  FIX55_861 = [[4, 15], [40, 146], [40, 144]]
  {
    6 => [20, 240], 7 => [40, 360], 18 => [60, 600], 19 => [100, 750], 26 => [60, 600], 27 => [100, 750],
    36 => [40, 350], 47 => [25, 140], 48 => [30, 280], 63 => [20, 160], 73 => [30, 240], 83 => [30, 280],
    103 => [30, 280], 124 => [30, 280], 226 => [15, 90], 228 => [35, 270], 229 => [65, 500]
  }.each { |sid, v| SKILL_TABLE54[sid] = v }
  ALL_SCOPE54.concat([144])
  ALL_COMBO54.concat([861])
  [144, 861].each { |s| ALL52_LABELS[s + 10] = true unless ALL52_CHAIN.has_key?(s + 10) }
  MENU_SKILL_TW[144] = "那美克戰士"

  class << self
    alias_method :kad_enh_fix_scombo55, :fix_scombo53 unless method_defined?(:kad_enh_fix_scombo55)
    def fix_scombo53
      kad_enh_fix_scombo55
      begin
        for x in 0..$scombo_count.to_i
          no = $scombo_no[x].to_i
          next unless no == 723 or no == 861
          m = arr($scombo_cha[x]).map { |v| v.to_i }
          t = arr($scombo_flag_tec[x]).map { |v| v.to_i }
          if no == 723
            k = m.map { |c| c }
            nt = nil
            if m.size == 2 and t == [31, 214] and FIX55_723.has_key?(k)
              nt = FIX55_723[k]
            elsif m.size == 2 and t == [214, 31] and FIX55_723.has_key?(k.reverse)
              nt = FIX55_723[k.reverse].reverse
            end
            $scombo_flag_tec[x] = nt.dup if nt != nil
          else
            $scombo_flag_tec[x] = FIX55_861[2].dup if m == FIX55_861[0] and t == FIX55_861[1]
          end
        end
      rescue StandardError => e
        log("第五十五次組合技資料修正失敗 " + e.message.to_s) rescue nil
      end
    end

    # 名稱：只改顯示文字（招式內部日文名稱不動）
    alias_method :kad_enh_enforce_name55, :enforce unless method_defined?(:kad_enh_enforce_name55)
    def enforce
      kad_enh_enforce_name55
      begin
        if $data_skills != nil and !@name55_data.equal?($data_skills)
          sk = $data_skills[144]
          if sk != nil
            d = sk.description.to_s
            d = d.sub("那美战士", "那美克战士").sub("那美戰士", "那美克戰士")
            d = "那美克戰士" if d == "" or !(d =~ /那美克/)
            sk.description = d
          end
          @name55_data = $data_skills
        end
      rescue StandardError
      end
    end
  end
end

#==============================================================================
# ■ 第五十五次 第 14 項：Z1 階段敵人（含 BOSS）HP ×2、Z2 階段 ×1.5（使用者指定）
#   依敵人資料編號分段（原版資料表本身以「=======Z2=======」(30)、「=======Z3=======」(100) 分隔）：
#   1～29＝Z1、31～99＝Z2。主線、時之間、競技場只要出現這些敵人都適用。
#   BOSS 變身型態（例：貝吉塔大猿、弗利札第 2～最終型態）先依原本規則換算，再乘上這個倍率。
#==============================================================================
module KAD_ENH
  HP55_RATE = [[1, 29, 2.0], [31, 99, 1.5]]
  def self.hp55(enemy, v)
    return v unless v.is_a?(Numeric) and enemy != nil
    id = enemy.id.to_i
    HP55_RATE.each do |a, b, r|
      if id >= a and id <= b
        n = (v * r).floor
        n = FORCE_LIMIT[:maxhp] if n > FORCE_LIMIT[:maxhp]
        return n < 1 ? 1 : n
      end
    end
    v
  rescue StandardError
    v
  end
end

if defined?(RPG) and defined?(RPG::Enemy)
  RPG::Enemy.class_eval do
    if method_defined?(:maxhp) and !method_defined?(:kad_enh_maxhp55)
      alias_method :kad_enh_maxhp55, :maxhp
      def maxhp
        KAD_ENH.hp55(self, kad_enh_maxhp55)
      end
    end
  end
end

#==============================================================================
# ■ 第五十五次 第 12 項：兩段以上的變身只飛入一次（使用者指定）
#   變身直接切換（第四十八次）依步驟逐段播放變身演出；第 2 段起不再播「飛入」，
#   直接從「集氣（發動畫面）」開始，接著變身。開始時把畫面狀態（人物位置、背景、特寫等）
#   還原成第 1 段「集氣」開始時的樣子；人物圖依當時已完成的型態顯示。
#==============================================================================
class Scene_Db_Battle_Anime
  if (method_defined?(:output_back) or private_method_defined?(:output_back)) and
     !(method_defined?(:kad_enh_output_back_tf55) or private_method_defined?(:kad_enh_output_back_tf55))
    alias_method :kad_enh_output_back_tf55, :output_back
    def output_back(*args)
      begin
        if @kad_tf != nil and @attackcourse == 0 and args[0].is_a?(Integer) and @kad_chain.is_a?(Array)
          st = @kad_chain_stage.to_i
          if st == 0 and @battle_anime_result == 1 and @battle_anime_frame == 0
            if @kad_tf55_snap == nil or @kad_tf55_snap[0] != @kad_tf
              h = {}
              KAD_ENH::ALL52_VARS.each { |v| h[v] = KAD_ENH.all52_copy(instance_variable_get(v)) }
              @kad_tf55_snap = [@kad_tf, h]
            end
          elsif st >= 1 and @battle_anime_result == 0 and @battle_anime_frame == 0
            sn = @kad_tf55_snap
            if sn != nil and sn[0].equal?(@kad_tf)
              sn[1].each { |k, v| instance_variable_set(k, KAD_ENH.all52_copy(v)) }
              @battle_anime_result = 1
              @battle_anime_frame = 0
            end
          end
        end
      rescue StandardError
      end
      kad_enh_output_back_tf55(*args)
    end
  end

  if (method_defined?(:battle_start) or private_method_defined?(:battle_start)) and
     !(method_defined?(:kad_enh_battle_start_tf55) or private_method_defined?(:kad_enh_battle_start_tf55))
    alias_method :kad_enh_battle_start_tf55, :battle_start
    def battle_start(*args)
      @kad_tf55_snap = nil
      begin
        kad_enh_battle_start_tf55(*args)
      ensure
        @kad_tf55_snap = nil
      end
    end
  end
end

#==============================================================================
# ■ 第五十五次 第 1 項：全體攻擊第 2 個敵人起只播「氣功波飛向敵人＋爆炸」（使用者指定）
#   沒有氣功波的招式（殘像拳、超能力、精神攻擊、芭蕉扇類組合技等）只播「出手打中＋命中」。
#   做法：第 1 個敵人播到「最後一段飛向敵人（或出手）的第一格」時記下畫面狀態；第 2 個敵人起
#         第一格就還原成那個狀態，從那一格開始播（每個敵人看到的飛行＋爆炸與第 1 個敵人相同）。
#   起播點依 Z1／Z2／Z3 三種演出分別設定（下表：[演出編號, 演出風格] => [演出結果段, 格數, 串連段, 第幾次出現]）。
#   原版本身就有第 2 個敵人起簡短演出、且已經比這個短的招式（爆發波系列、多重能量波、雙重爆裂系列等）不改。
#   第 1 個敵人的演出被按鍵略過：若已播到起播點，第 2 個起照常播簡短版；
#   若在起播點之前就略過，第 2 個起也一併略過（只顯示傷害），不會重播完整演出。
#==============================================================================
module KAD_ENH
  ALL56_PT = {
    [74, 0] => [2, 171, nil, 0], [74, 1] => [2, 81, nil, 0], [74, 2] => [2, 251, nil, 0], [83, 0] => [2, 153, nil, 0],
    [83, 1] => [2, 210, nil, 0], [83, 2] => [2, 261, nil, 0], [92, 1] => [2, 237, nil, 0], [92, 2] => [2, 351, nil, 0],
    [102, 0] => [2, 126, nil, 0], [102, 1] => [2, 120, nil, 0], [102, 2] => [2, 120, nil, 0], [103, 0] => [2, 71, nil, 0],
    [103, 1] => [2, 71, nil, 0], [103, 2] => [2, 71, nil, 0], [154, 0] => [2, 711, nil, 0], [154, 1] => [2, 711, nil, 0],
    [154, 2] => [2, 711, nil, 0], [204, 0] => [2, 161, nil, 0], [204, 1] => [2, 161, nil, 0], [204, 2] => [2, 161, nil, 0],
    [235, 0] => [2, 71, nil, 0], [235, 1] => [2, 71, nil, 0], [235, 2] => [2, 71, nil, 0], [717, 0] => [2, 571, nil, 0],
    [717, 1] => [2, 591, nil, 0], [717, 2] => [2, 591, nil, 0], [720, 0] => [2, 181, nil, 0], [720, 1] => [2, 200, nil, 0],
    [720, 2] => [2, 200, nil, 0], [721, 0] => [5, 193, nil, 0], [721, 1] => [5, 237, nil, 0], [721, 2] => [5, 237, nil, 0],
    [722, 0] => [2, 446, nil, 0], [722, 1] => [2, 446, nil, 0], [722, 2] => [2, 446, nil, 0], [754, 0] => [2, 251, nil, 0],
    [754, 1] => [2, 251, nil, 0], [754, 2] => [2, 251, nil, 0], [755, 0] => [2, 611, nil, 0], [755, 1] => [2, 611, nil, 0],
    [755, 2] => [2, 611, nil, 0], [772, 0] => [2, 526, nil, 0], [772, 1] => [2, 526, nil, 0], [772, 2] => [2, 526, nil, 0],
    [793, 0] => [2, 250, nil, 0], [793, 1] => [2, 251, nil, 0], [793, 2] => [2, 251, nil, 0], [794, 0] => [2, 250, nil, 0],
    [794, 1] => [2, 251, nil, 0], [794, 2] => [2, 251, nil, 0], [830, 0] => [2, 360, nil, 0], [830, 1] => [2, 361, nil, 0],
    [830, 2] => [2, 361, nil, 0], [849, 0] => [2, 622, nil, 0], [849, 1] => [2, 622, nil, 0], [849, 2] => [2, 622, nil, 0], [850, 0] => [2, 622, nil, 0],
    [850, 1] => [2, 622, nil, 0], [850, 2] => [2, 622, nil, 0], [871, 0] => [2, 931, nil, 0], [871, 1] => [2, 931, nil, 0],
    [871, 2] => [2, 931, nil, 0], [873, 0] => [2, 250, nil, 0], [873, 1] => [2, 251, nil, 0], [873, 2] => [2, 251, nil, 0],
    [875, 0] => [2, 250, nil, 0], [875, 1] => [2, 251, nil, 0], [875, 2] => [2, 251, nil, 0], [876, 0] => [2, 250, nil, 0],
    [876, 1] => [2, 251, nil, 0], [876, 2] => [2, 251, nil, 0], [877, 0] => [2, 250, nil, 0], [877, 1] => [2, 251, nil, 0],
    [877, 2] => [2, 251, nil, 0], [888, 0] => [2, 127, 3, 0]
  }
  ALL56_GUARD = 1500
  ALL56_VARS = [:@kad_chain, :@kad_chain_src, :@kad_chain_stage, :@tec_back_small, :@charect, :@tec_kyouda_se, :@kyouda_se, :@kyouda_Z2_se]
  class << self
    attr_accessor :all56_force_skip
  end

  def self.all56_series
    ser = @anim_series
    if ser == nil
      ser = ($btl_progress.is_a?(Integer) ? $btl_progress : 0)
    end
    ser = 2 if ser > 2
    ser = 0 if ser < 0
    ser
  end

  # 每一格的處理（第 1 個敵人：記下起播點的狀態；第 2 個敵人起：第一格還原到起播點）
  #   第一格時演出系列（Z1/Z2/Z3）還沒決定，所以第一格只做「歸零／還原」；
  #   起播點一律在第 1 格之後，並以「實際播放的演出系列」查表（撒旦、變身型態等改播 Z3 版的情況也正確）。
  class << self
    alias_method :kad_enh_all52_frame56, :all52_frame unless method_defined?(:kad_enh_all52_frame56)
    def all52_frame(scene, first)
      label = nil
      begin
        label = $cha_set_action[scene.instance_variable_get(:@chanum).to_i] if $cha_set_action.is_a?(Array)
      rescue StandardError
        label = nil
      end
      if label == nil or scene.instance_variable_get(:@attackcourse) != 0
        return kad_enh_all52_frame56(scene, first)
      end
      cnt = scene.instance_variable_get(:@all_attack_count).to_i
      res = scene.instance_variable_get(:@battle_anime_result)
      frm = scene.instance_variable_get(:@battle_anime_frame)
      chanum = scene.instance_variable_get(:@chanum)
      if first
        if cnt <= 1
          if frm == 0
            @all56_snap = nil
            @all56_e2n = nil
            @all56_occ = 0
            @all56_skip = nil
          end
          return kad_enh_all52_frame56(scene, first)
        end
        sn = @all56_snap
        if res == 0 and frm == 0 and sn != nil and sn[0] == label and sn[1] == chanum
          all56_restore(scene, label, sn)
          return nil
        end
        @all56_e2n = nil
        if res == 0 and frm == 0 and sn == nil and @all56_skip == [label, chanum]
          s52 = @all52_snap
          unless s52 != nil and s52[0] == label and s52[1] == chanum
            # 第 1 個敵人在起播點之前就被按鍵略過，沒有簡短版可播：照原版「按鍵略過」流程結束
            self.all56_force_skip = true
            return nil
          end
        end
        return kad_enh_all52_frame56(scene, first)
      end
      if cnt >= 2
        if @all56_e2n != nil
          # 保險：第 2 個敵人起的簡短版若異常拖長，照原版「按鍵略過」流程結束，避免卡住
          @all56_e2n += 1
          if @all56_e2n > ALL56_GUARD
            @all56_e2n = nil
            self.all56_force_skip = true
          end
          return nil
        end
        return kad_enh_all52_frame56(scene, first)
      end
      pt = ALL56_PT[[label, all56_series]]
      return kad_enh_all52_frame56(scene, first) if pt == nil
      all56_e1_frame(scene, label, pt, res, frm, chanum)
      nil
    rescue StandardError
      nil
    end
  end

  def self.all56_e1_frame(scene, label, pt, res, frm, chanum)
    return if @all56_snap != nil
    stg = (scene.instance_variable_get(:@kad_chain).is_a?(Array) ? scene.instance_variable_get(:@kad_chain_stage) : nil)
    if res == pt[0] and frm == pt[1] and stg == pt[2]
      if @all56_occ.to_i == pt[3]
        h = {}
        (ALL52_VARS + ALL56_VARS).each { |v| h[v] = all52_copy(scene.instance_variable_get(v)) }
        h[:@kad_chain] = h[:@kad_chain].dup if h[:@kad_chain].is_a?(Array)
        big1 = false
        begin
          en = $data_enemies[scene.instance_variable_get(:@enedatenum)]
          big1 = (en != nil and en.element_ranks[23] == 1)
        rescue StandardError
          big1 = false
        end
        @all56_snap = [label, chanum, h, res, frm, @anim_series, big1, all56_series]
      end
      @all56_occ = @all56_occ.to_i + 1
    end
  end

  # 全體攻擊第 1 個敵人（尚未記下任何簡短版起播點）時按鍵略過：記下，第 2 個敵人起也略過。
  #   在 Input.update 之後、以與原版「按鍵略過」完全相同的條件判斷（原版緊接著就會略過這個敵人的演出）。
  def self.all56_skip_watch
    sc = cur_scene
    return if sc == nil or !sc.is_a?(Scene_Db_Battle_Anime)
    return unless sc.instance_variable_get(:@attackcourse) == 0
    return unless sc.instance_variable_get(:@all_attack_flag) == true
    return unless sc.instance_variable_get(:@all_attack_count).to_i <= 1
    return if @all56_snap != nil
    return unless $cha_set_action.is_a?(Array)
    chanum = sc.instance_variable_get(:@chanum)
    label = $cha_set_action[chanum.to_i]
    return if label == nil
    return unless ALL56_PT[[label, all56_series]] or ALL52_LABELS[label] or ALL52_CHAIN.has_key?(label)
    s52 = @all52_snap
    return if s52 != nil and s52[0] == label and s52[1] == chanum
    key = (Input.kad_enh_trigger56(Input::B) or (Input.press?(Input::R) and Input.press?(Input::B)))
    return unless key
    nf = sc.instance_variable_get(:@btl_ani_scombo_new_flag)
    snf = ((nf != nil and nf != 0) ? $game_switches[nf] : false)
    ok = (($game_variables[96] == 0 and sc.instance_variable_get(:@new_tecspark_flag) == false and snf == false) or
          ($game_switches[860] == true and $game_switches[883] == true and snf == false))
    @all56_skip = [label, chanum] if ok
  rescue StandardError
  end

  def self.all56_restore(scene, label, sn)
    sn[2].each { |k, v| scene.instance_variable_set(k, (v.is_a?(Array) ? v.dup : all52_copy(v))) }
    @anim_series = sn[5]
    begin
      small = sn[2][:@tec_back_small]
      small = false if small == nil
      if sn[6]
        # 第 1 個敵人是巨大敵人：該值是因巨大敵人而縮小，改依原版規則重新判斷
        ch = sn[2][:@kad_chain]
        small = all52_small_natural(label, ch.is_a?(Array), ch, sn[7])
      end
      en = $data_enemies[scene.instance_variable_get(:@enedatenum)]
      small = true if en != nil and en.element_ranks[23] == 1
      small = true if $cha_bigsize_on.is_a?(Array) and $cha_bigsize_on[scene.instance_variable_get(:@chanum).to_i] == true
      scene.instance_variable_set(:@tec_back_small, small)
    rescue StandardError
    end
    scene.instance_variable_set(:@battle_anime_result, sn[3])
    scene.instance_variable_set(:@battle_anime_frame, sn[4])
    @all56_e2n = 0
  end
end

# 第 1 個敵人在起播點之前略過時，第 2 個敵人起的演出第一格就照原版的「按鍵略過」流程結束
module Input
  class << self
    alias_method :kad_enh_update56, :update unless method_defined?(:kad_enh_update56)
    def update(*args)
      r = kad_enh_update56(*args)
      begin
        KAD_ENH.all56_skip_watch
      rescue StandardError
      end
      r
    end

    alias_method :kad_enh_trigger56, :trigger? unless method_defined?(:kad_enh_trigger56)
    def trigger?(k)
      begin
        if KAD_ENH.all56_force_skip == true and k == Input::B
          KAD_ENH.all56_force_skip = false
          return true
        end
      rescue StandardError
      end
      kad_enh_trigger56(k)
    end
  end
end

class Scene_Db_Battle_Anime
  if (method_defined?(:battle_start) or private_method_defined?(:battle_start)) and
     !(method_defined?(:kad_enh_battle_start56) or private_method_defined?(:kad_enh_battle_start56))
    alias_method :kad_enh_battle_start56, :battle_start
    def battle_start(*args)
      begin
        kad_enh_battle_start56(*args)
      ensure
        KAD_ENH.all56_force_skip = false
      end
    end
  end
end

#==============================================================================
# ■ 第五十五次 第 2 項：全體組合技不用選目標、成員都顯示「全」
#   1. 選招時（選招畫面的組合技預告＝實際戰鬥同一套「人數多優先」規則）一旦確定會發動
#      全體攻擊的組合技，該角色就不再選目標，目標先記為第一個還活著的敵人。
#   2. 已確定會發動全體組合技的所有成員，攻擊目標欄都顯示「全」。
#   3. 之後若換招讓組合技不成立，該角色就打記下的目標（第一個還活著的敵人）。
#==============================================================================
module KAD_ENH
  def self.combo_all56?(no)
    return false if no == nil or no.to_i < 1
    sk = $data_skills[no.to_i]
    return false if sk == nil
    return false if sk.element_set.index(10) != nil
    sk.scope == 2
  rescue StandardError
    false
  end
end

class Scene_Db_Battle
  KAD56_KEYS = [:@btl_ani_scombo_cha_count, :@btl_ani_scombo_get_flag, :@btl_ani_scombo_new_flag, :@btl_ani_scombo_no,
                :@btl_ani_scombo_cha, :@btl_ani_scombo_flag_tec, :@btl_ani_scombo_skill_level_num, :@btl_ani_scombo_card_attack_num,
                :@btl_ani_scombo_card_gard_num, :@btl_ani_scombo_chk_flag_oozaru_put, :@btl_ani_scombo_tec_no, :@scombo_flag]

  # 目前已選好的招式中，會發動全體組合技的成員 => 組合技編號
  def kad56_all_members
    return {} unless $partyc.is_a?(Array) and $cha_set_action.is_a?(Array)
    key = [$partyc, $cha_set_action, $cardset_cha_no, $cardi, $carda, $cardg, $cha_single_attack, $chadead, $cha_stop_num].map { |a| (a.is_a?(Array) ? a.dup : a) }
    return @kad56_all_cache[1] if @kad56_all_cache != nil and @kad56_all_cache[0] == key
    h = {}
    snap = KAD56_KEYS.map { |k| instance_variable_get(k) }
    cur = @@battle_cha_cursor_state
    begin
      for i in 0...$partyc.size
        next if h[i] != nil
        sa = $cha_set_action[i].to_i
        next if sa <= 10
        next if $cardset_cha_no.is_a?(Array) and $cardset_cha_no.index(i) == nil
        @@battle_cha_cursor_state = i
        @scombo_flag = false
        chk_scombo_flag_num(sa - 10)
        next unless @scombo_flag == true
        no = @btl_ani_scombo_no
        next unless KAD_ENH.combo_all56?(no)
        KAD_ENH.arr(@btl_ani_scombo_cha).each do |c|
          j = $partyc.index(c)
          h[j] = no.to_i if j != nil
        end
      end
    rescue StandardError => e
      KAD_ENH.log("全體組合技顯示判定出錯：" + e.message.to_s) rescue nil
      h = {}
    ensure
      @@battle_cha_cursor_state = cur
      KAD56_KEYS.each_with_index { |k, n| instance_variable_set(k, snap[n]) }
    end
    @kad56_all_cache = [key, h]
    h
  end

  if (method_defined?(:run_tec_select) or private_method_defined?(:run_tec_select)) and
     !(method_defined?(:kad_enh_run_tec_select56) or private_method_defined?(:kad_enh_run_tec_select56))
    alias_method :kad_enh_run_tec_select56, :run_tec_select
    def run_tec_select(*args)
      r = kad_enh_run_tec_select56(*args)
      begin
        if $WinState == 3 and @scombo_flag == true and KAD_ENH.combo_all56?(@btl_ani_scombo_no)
          kad56_skip_target
        end
      rescue StandardError => e
        KAD_ENH.log("全體組合技略過選目標出錯：" + e.message.to_s) rescue nil
      end
      r
    end
  end

  # 等同在選目標畫面按下確定（目標＝第一個還活著的敵人），只是不播確定音效
  def kad56_skip_target
    i = @@battle_cha_cursor_state
    e = @@battle_ene_cursor_state.to_i
    if $enedead.is_a?(Array) and $enedead[e] != false
      k = (0...$battleenenum.to_i).find { |q| $enedead[q] == false }
      e = k if k != nil
    end
    $cha_set_enemy[i] = e
    @@card_set_no[@@card_set_count] = i
    @@card_set_count += 1
    if @@card_set_count != @battle_cha_num && $Cardmaxnum + 1 != @@card_set_count then
      @@battle_cha_cursor_state = chk_select_cursor_control(0, @@battle_cha_cursor_state, 0, 0, $partyc.size - 1)
      if @@battle_cha_cursor_state >= @output_cha_window_state + 6
        @output_cha_window_state += 1
        @battle_icon_syurui_hanigaimae = 0
        @battle_icon_syurui_hanigaiato = 0
      end
      if @chk_select_cursor_control_flag == true
        if @@battle_cha_cursor_state >= @output_cha_window_state + 5
          @output_cha_window_state = @@battle_cha_cursor_state - 5
        elsif @@battle_cha_cursor_state < @output_cha_window_state
          @output_cha_window_state = @@battle_cha_cursor_state
        end
      end
    end
    $WinState = 1
  end

  if (method_defined?(:output_status) or private_method_defined?(:output_status)) and
     !(method_defined?(:kad_enh_output_status56) or private_method_defined?(:kad_enh_output_status56))
    alias_method :kad_enh_output_status56, :output_status
    def output_status(*args)
      keep = nil
      begin
        h = kad56_all_members
        if h.is_a?(Hash) and !h.empty?
          keep = $cha_set_action.dup
          h.each { |j, no| $cha_set_action[j] = no + 10 if $cha_set_action[j].to_i > 10 }
        end
      rescue StandardError
        keep = nil
      end
      begin
        kad_enh_output_status56(*args)
      ensure
        if keep != nil
          keep.each_with_index { |v, n| $cha_set_action[n] = v }
        end
      end
    end
  end
end

#==============================================================================
# ■ 第五十六次 第 13 項：改名「布爾瑪／布林瑪 → 布瑪」「雅木茶 → 飲茶」
#   程式與資料檔裡的文字已直接改好；這裡只處理「舊存檔裡記住的角色名稱」，
#   讀取舊存檔後名稱也會顯示新的。
#==============================================================================
module KAD_ENH
  RENAME56 = { "雅木茶" => "飲茶", "布爾瑪" => "布瑪", "布林瑪" => "布瑪", "布尔玛" => "布玛" }
end

class Game_Actor
  if method_defined?(:name) and !method_defined?(:kad_enh_name56)
    alias_method :kad_enh_name56, :name
    def name
      n = kad_enh_name56
      r = (n.is_a?(String) ? KAD_ENH::RENAME56[n] : nil)
      r != nil ? r : n
    end
  end
end

#==============================================================================
# ■ 第五十六次（使用者指定）：我方角色等級表的防禦 ×1.5
#   1. 等級表給的防禦值整個 ×1.5（無條件捨去），例：悟空 Lv1 15→22、Lv99 140→210。
#   2. 用 ZP、道具加上去的防禦不變；裝備的防禦不變。
#   3. 不含變身型態（超賽、超2、大猿、撒旦超人、巨大化、覺醒等）：變身時照原本「原始值 × 變身倍率」，
#      原始值不再另外 ×1.5。
#   4. 敵人不變。舊存檔載入後立刻依目前等級套用。
#==============================================================================
module KAD_ENH
  DEF57_RATE = 1.5

  # 目前是否在變身型態（變身倍率不是 1）；不受「原始數值模式」影響
  def self.def57_form?(id)
    d = @raw_depth
    @raw_depth = 0
    begin
      stat_rate(id, :def) != 1.0
    ensure
      @raw_depth = d
    end
  rescue StandardError
    true
  end

  # 等級表的防禦（套用 ×1.5 之後）
  def self.def57_table(id, lv)
    v = $data_actors[id].parameters[3, lv]
    return v unless v.is_a?(Integer)
    return v if def57_form?(id)
    (v * DEF57_RATE).floor
  rescue StandardError
    ($data_actors[id].parameters[3, lv] rescue 0)
  end
end

class Game_Actor
  if (method_defined?(:base_def) or private_method_defined?(:base_def)) and !(method_defined?(:kad_enh_base_def57) or private_method_defined?(:kad_enh_base_def57))
    alias_method :kad_enh_base_def57, :base_def
    def base_def
      n = kad_enh_base_def57
      begin
        if n.is_a?(Integer) and !KAD_ENH.def57_form?(@actor_id)
          b = (respond_to?(:base_parameter, true) ? base_parameter(3) : actor.parameters[3, @level])
          n += (b * KAD_ENH::DEF57_RATE).floor - b if b.is_a?(Integer) and b > 0
        end
      rescue StandardError
      end
      n
    end
  end
end

#==============================================================================
# ■ 第五十六次 第 15、16 項：發射氣功時的姿勢修正
#   1. 全角色（含變身、大猿、撒旦、組合技成員）：發射氣功波時，一般戰鬥圖的「踢腿」姿勢
#      （第 3、4 格）改為「揮拳」（第 1、2 格）；悟飯、未來悟飯、貝吉塔等發射時用到的
#      飛撲／翻滾姿勢（第 12、13、17、18 格）改為揮拳（第 1 格）。
#      只在模擬調查出「發射中」的演出段落替換（演出編號＋格數區間），之後同一姿勢延續到爆炸結束；
#      近身連打的踢腿不變。
#   2. 悟飯（Z3 圖組）必殺技圖第 9～16 格原本是空白或受傷圖，改用同角色 ZG 必殺技圖的同一格。
#   3. 大猿（加強版大猿與托馬等原版大猿）使用大猿專用招式以外的招式時：
#      必殺技圖的踢腿、受傷、背面、空白、遠景小圖等格改用正面揮拳／正面集氣；
#      一般圖的背面改正面、受傷改揮拳。
#==============================================================================
module KAD_ENH
  FIRE57_WIN = {
    105 => [[100,128]], 107 => [[230,258]], 133 => [[86,114]], 134 => [[86,114]], 147 => [[126,154]],
    182 => [[192,219]], 191 => [[100,128]], 202 => [[100,128]], 203 => [[126,154]], 204 => [[230,258]],
    326 => [[100,128]], 329 => [[230,258]], 830 => [[300,327]], 851 => [[246,274]], 1105 => [[80,111]],
    1107 => [[190,218]], 1133 => [[45,76]], 1134 => [[45,76]], 1135 => [[0,82],[139,167]],
    1147 => [[139,167]], 1148 => [[80,111]], 1152 => [[400,1167]], 1162 => [[80,111]], 1163 => [[190,218]],
    1202 => [[45,73]], 1203 => [[80,111]], 1204 => [[190,218]], 1242 => [[45,76]], 1243 => [[139,167]],
    1326 => [[80,111]], 1329 => [[190,218]], 1808 => [[160,187]], 1809 => [[60,100]], 1814 => [[300,329]],
    1830 => [[300,327]], 1832 => [[360,389]], 1850 => [[550,577]], 1852 => [[415,443]], 1856 => [[25,119]],
    1858 => [[415,443]], 1904 => [[353,459]], 1909 => [[300,327]], 1919 => [[121,160]], 2147 => [[220,247]],
    2154 => [[399,427]], 2163 => [[215,235]], 2165 => [[129,168],[189,198]], 2175 => [[560,588]],
    2230 => [[341,377]], 2314 => [[80,112]], 2315 => [[301,338]], 2329 => [[290,318]], 2340 => [[221,248]],
    2812 => [[480,483],[491,494]], 2826 => [[280,306]], 2839 => [[966,993]], 2841 => [[170,198]],
    2843 => [[280,306]], 2845 => [[610,638]], 2854 => [[610,1167]], 2855 => [[280,306]],
    2862 => [[331,370],[391,400]], 2869 => [[282,309]], 2874 => [[280,306]], 2875 => [[280,306]],
    2882 => [[415,443]], 2886 => [[280,306]], 2887 => [[280,306]], 2888 => [[280,306]], 2889 => [[280,306]],
    2891 => [[300,329]], 2894 => [[1152,9999]], 2897 => [[1152,9999]], 2907 => [[130,490]],
    2908 => [[390,416]], 2914 => [[61,299]], 2918 => [[105,128]], 2922 => [[300,328]], 2923 => [[510,538]],
    2925 => [[60,271]], 2936 => [[300,327]], 2939 => [[620,648]], 2940 => [[620,648]], 2941 => [[180,379]],
    2942 => [[510,538]], 2952 => [[280,306]], 2953 => [[280,306]], 2954 => [[280,306]], 2955 => [[280,306]],
    2961 => [[476,491]], 2979 => [[300,329]]
  }
  APE57_CLASS = {
    "加強版_戦闘_ゴクウ(大猿)" => "...KKB.s.sssHHHH.....................",
    "加強版_戦闘_ゴクウ(超大猿)" => "...KKB.s.sssHHHH.....................",
    "加強版_戦闘_ゴハン(大猿)" => "...KKB.s.sssHHHH.....................",
    "加強版_戦闘_ゴハン(未来)(大猿)" => "...KKB.s.sssHHHH.....................",
    "加強版_戦闘_ゴハン(未来)(超大猿)" => "...KKB.s.sssHHHH.....................",
    "加強版_戦闘_ゴハン(紫)(大猿)" => "...KKB.s.sssHHHH.....................",
    "加強版_戦闘_ゴハン(紫)(超大猿)" => "...KKB.s.sssHHHH.....................",
    "加強版_戦闘_ゴハン(超大猿)" => "...KKB.s.sssHHHH.....................",
    "加強版_戦闘_セリパ(大猿)" => "...KKB.s.sssHHHH.....................",
    "加強版_戦闘_トテッポ(大猿)" => "...KKB.s.sssHHHH.....................",
    "加強版_戦闘_トランクス(大猿)" => "...KKB.s.sssHHHH.....................",
    "加強版_戦闘_トランクス(超大猿)" => "...KKB.s.sssHHHH.....................",
    "加強版_戦闘_トーマ(大猿)" => "...KKB.s.sssHHHH.....................",
    "加強版_戦闘_トーマ(超2大猿)" => "...KKB.s.sssHHHH.....................",
    "加強版_戦闘_トーマ(超大猿)" => "...KKB.s.sssHHHH.....................",
    "加強版_戦闘_バーダック(大猿)" => "...KKB.s.sssHHHH.....................",
    "加強版_戦闘_バーダック(超大猿)" => "...KKB.s.sssHHHH.....................",
    "加強版_戦闘_パンブーキン(大猿)" => "...KKB.s.sssHHHH.....................",
    "加強版_戦闘_ゴクウ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_ゴクウ(超2大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_ゴクウ(超大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_ゴハン(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_ゴハン(未来)(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_ゴハン(未来)(超大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_ゴハン(紫)(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_ゴハン(紫)(超2大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_ゴハン(紫)(超大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_ゴハン(超大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_セリパ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_トテッポ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_トランクス(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_トランクス(超大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_トーマ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_トーマ(超大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_バーダック(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_バーダック(超大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_パンブーキン(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_ゴクウ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_ゴクウ(超2大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_ゴクウ(超大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_ゴハン(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_ゴハン(未来)(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_ゴハン(未来)(超大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_ゴハン(紫)(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_ゴハン(紫)(超2大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_ゴハン(紫)(超大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_ゴハン(超大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_セリパ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_トテッポ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_トランクス(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_トランクス(超大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_トーマ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_トーマ(超大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_バーダック(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_バーダック(超大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_必殺技_パンブーキン(大猿)96×96" => "...KKB.s.sssHHHH...",
    "Z2_戦闘_セリパ(大猿)" => "...KKB.s.sssHHHH...",
    "Z2_戦闘_セリパ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "Z2_戦闘_トテッポ(大猿)" => "...KKB.s.sssHHHH...",
    "Z2_戦闘_トテッポ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "Z2_戦闘_トーマ(大猿)" => "...KKB.s.sssHHHH...",
    "Z2_戦闘_トーマ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "Z2_戦闘_パンブーキン(大猿)" => "...KKB.s.sssHHHH...",
    "Z2_戦闘_パンブーキン(大猿)96×96" => "...KKB.s.sssHHHH...",
    "Z2_戦闘_必殺技_セリパ(大猿)" => "...KKB.s.sssHHHH...",
    "Z2_戦闘_必殺技_セリパ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "Z2_戦闘_必殺技_トテッポ(大猿)" => "...KKB.s.sssHHHH...",
    "Z2_戦闘_必殺技_トテッポ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "Z2_戦闘_必殺技_トーマ(大猿)" => "...KKB.s.sssHHHH...",
    "Z2_戦闘_必殺技_トーマ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "Z2_戦闘_必殺技_パンブーキン(大猿)" => "...KKB.s.sssHHHH...",
    "Z2_戦闘_必殺技_パンブーキン(大猿)96×96" => "...KKB.s.sssHHHH...",
    "Z3_戦闘_セリパ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "Z3_戦闘_トテッポ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "Z3_戦闘_トーマ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "Z3_戦闘_パンブーキン(大猿)96×96" => "...KKB.s.sssHHHH...",
    "Z3_戦闘_必殺技_セリパ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "Z3_戦闘_必殺技_トテッポ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "Z3_戦闘_必殺技_トーマ(大猿)96×96" => "...KKB.s.sssHHHH...",
    "Z3_戦闘_必殺技_パンブーキン(大猿)96×96" => "...KKB.s.sssHHHH...",
    "加強版_戦闘_ゴクウ(超2大猿)" => "...KKB...sssHHHH.....................",
    "加強版_戦闘_ゴハン(紫)(超2大猿)" => "...KKB...sssHHHH.....................",
    "加強版_戦闘_ゴハン(超2大猿)" => "...KKB...sssHHHH.....................",
    "加強版_戦闘_ゴハン(超2大猿)96×96" => "...KKB...sssHHHH...",
    "加強版_戦闘_トーマ(超2大猿)96×96" => "...KKB...sssHHHH...",
    "加強版_戦闘_必殺技_ゴハン(超2大猿)96×96" => "...KKB...sssHHHH...",
    "加強版_戦闘_必殺技_トーマ(超2大猿)96×96" => "...KKB...sssHHHH...",
    "加強版_戦闘_必殺技_ゴクウ(大猿)" => "...KKB.s.sssHHHH.........KKK.WWWWWW..",
    "加強版_戦闘_必殺技_ゴクウ(超大猿)" => "...KKB.s.sssHHHH.........KKK.WWWWWW..",
    "加強版_戦闘_必殺技_ゴハン(紫)(大猿)" => "...KKB.s.sssHHHH.........KKK.WWWWWW..",
    "加強版_戦闘_必殺技_ゴハン(紫)(超大猿)" => "...KKB.s.sssHHHH.........KKK.WWWWWW..",
    "加強版_戦闘_必殺技_セリパ(大猿)" => "...KKB.s.sssHHHH.........KKK.WWWWWW..",
    "加強版_戦闘_必殺技_トテッポ(大猿)" => "...KKB.s.sssHHHH.........KKK.WWWWWW..",
    "加強版_戦闘_必殺技_トランクス(大猿)" => "...KKB.s.sssHHHH.........KKK.WWWWWW..",
    "加強版_戦闘_必殺技_トランクス(超大猿)" => "...KKB.s.sssHHHH.........KKK.WWWWWW..",
    "加強版_戦闘_必殺技_トーマ(大猿)" => "...KKB.s.sssHHHH.........KKK.WWWWWW..",
    "加強版_戦闘_必殺技_トーマ(超2大猿)" => "...KKB.s.sssHHHH.........KKK.WWWWWW..",
    "加強版_戦闘_必殺技_トーマ(超大猿)" => "...KKB.s.sssHHHH.........KKK.WWWWWW..",
    "加強版_戦闘_必殺技_バーダック(大猿)" => "...KKB.s.sssHHHH.........KKK.WWWWWW..",
    "加強版_戦闘_必殺技_バーダック(超大猿)" => "...KKB.s.sssHHHH.........KKK.WWWWWW..",
    "加強版_戦闘_必殺技_パンブーキン(大猿)" => "...KKB.s.sssHHHH.........KKK.WWWWWW..",
    "加強版_戦闘_必殺技_ゴクウ(超2大猿)" => "...KKB...sssHHHH.........KKK.WWWWWW..",
    "加強版_戦闘_必殺技_ゴハン(紫)(超2大猿)" => "...KKB...sssHHHH.........KKK.WWWWWW..",
    "加強版_戦闘_必殺技_ゴハン(大猿)" => "...KKB.s.sssHHHH....K................",
    "加強版_戦闘_必殺技_ゴハン(超大猿)" => "...KKB.s.sssHHHH....K................",
    "加強版_戦闘_必殺技_ゴハン(大猿)_未来" => "...KKB.s.sssHHHH............KK.......",
    "加強版_戦闘_必殺技_ゴハン(未来)(大猿)_未来" => "...KKB.s.sssHHHH............KK.......",
    "加強版_戦闘_必殺技_ゴハン(未来)(超大猿)_未来" => "...KKB.s.sssHHHH............KK.......",
    "加強版_戦闘_必殺技_ゴハン(超大猿)_未来" => "...KKB.s.sssHHHH............KK.......",
    "加強版_戦闘_必殺技_ゴハン(未来)(大猿)" => "...KKB.s.sssHHHH.............WWWWWW..",
    "加強版_戦闘_必殺技_ゴハン(未来)(超大猿)" => "...KKB.s.sssHHHH.............WWWWWW..",
    "加強版_戦闘_必殺技_ゴハン(超2大猿)" => "...KKB...sssHHHH....K................"
  }
  FIRE57_ROWS = {3 => 1, 4 => 2, 12 => 1, 13 => 1, 17 => 1, 18 => 1}
  POSE57_PARTY_RE = /\A(加強版_)?(Z[123G]_)?戦闘_(必殺技_)?(ゴクウ|ピッコロ|ゴハン|クリリン|ヤムチャ|テンシンハン|チャオズ|チチ|かめせんにん|ベジータ|トランクス|超トランクス|1[678]号|わかもの|バーダック|トーマ|セリパ|トテッポ|パンブーキン|サタン|撒旦|ネイル)/
  POSE57_GOHAN_Z3S = "Z3_戦闘_必殺技_ゴハン"
  POSE57_GOHAN_ZGS = "ZG_戦闘_必殺技_ゴハン"
  POSE57_GOHAN_Z1S = "Z1_戦闘_必殺技_ゴハン"
  @pose57_kind = {}

  # 圖片登錄：一般圖／必殺技圖、是否大猿
  def self.pose57_register(name, bmp)
    return if bmp == nil or !name.is_a?(String)
    return if name.include?("_敵_") or name.include?("背景")
    cls = APE57_CLASS[name]
    if cls != nil
      @pose57_kind[bmp.object_id] = [bmp, name, name.include?("戦闘_必殺技_"), cls]
    elsif name =~ POSE57_PARTY_RE
      old = @pose57_kind[bmp.object_id]
      return if old != nil and old[0].equal?(bmp) and old[3] != nil
      @pose57_kind[bmp.object_id] = [bmp, name, name.include?("戦闘_必殺技_"), nil]
    end
  rescue StandardError
  end

  # 直接讀原圖（不經過加強版的換圖）；讀不到回傳 nil
  @pose57_raw = {}
  def self.pose57_raw_pic(name)
    b = @pose57_raw[name]
    return b if b.is_a?(Bitmap) and !b.disposed?
    return nil if b == false
    begin
      b = Bitmap.new("Graphics/Pictures/" + name)
    rescue Exception
      b = false
    end
    @pose57_raw[name] = b
    b == false ? nil : b
  end

  # 大猿專用招式（照原版大猿演出，不換姿勢）
  def self.pose57_ape_native?(label)
    sid = label.to_i - 10
    return true if sid < 1
    return true if OOZ_BASIC.include?(sid)
    sk = $data_skills[sid]
    return true if sk != nil and sk.element_set.include?(10)
    false
  rescue StandardError
    true
  end

  # 撒旦必殺技圖第 6、12、13 列是踢腿；只在這些招式的發射區間內改用揮拳列（第 1 列）
  SAT57_WIN = {1203 => [[41, 79]], 1204 => [[141, 189]], 1242 => [[0, 44]], 1244 => [[611, 709]], 1252 => [[171, 240]], 1326 => [[41, 79]], 1865 => [[188, 279]], 1866 => [[188, 279]], 2165 => [[169, 178], [199, 208], [331, 340], [361, 370]], 2315 => [[0, 300]], 2342 => [[638, 736]], 2820 => [[188, 279]], 2827 => [[221, 281]], 2841 => [[120, 169]], 2860 => [[221, 281]], 2862 => [[371, 380], [401, 410]], 2873 => [[221, 281]], 2887 => [[188, 279]], 2908 => [[60, 389]], 2947 => [[188, 279]], 2948 => [[188, 279]], 2949 => [[188, 279]], 2969 => [[741, 790]]}
  SAT57_ROWS = {6 => 1, 12 => 1, 13 => 1}

  def self.pose57_fire_win?(sc, tab = FIRE57_WIN)
    pat = sc.instance_variable_get(:@kad57_pat)
    w = tab[pat]
    return false if w == nil
    f = sc.instance_variable_get(:@kad57_pf).to_i
    w.any? { |a| f >= a[0] and f <= a[1] }
  rescue StandardError
    false
  end

  # 回傳 [新來源圖, 新範圍] 或 nil（不換）
  def self.pose57_swap(src, rect)
    return nil if src.nil? or rect.nil?
    ent = @pose57_kind[src.object_id]
    return nil unless ent != nil and ent[0].equal?(src)
    sc = $scene
    return nil unless sc != nil and sc.class.to_s == "Scene_Db_Battle_Anime"
    return nil unless sc.instance_variable_get(:@attackcourse) == 0
    h = rect.height
    # 原版 Z1 悟飯大猿的魔光砲：借用 Z1 悟飯必殺技圖裡的大猿臉部特寫（96×112）；換成加強版大猿圖後會切到別的格子，改回原圖
    if h == 112 and rect.width == 96 and ent[3] != nil and ent[2] and src.instance_variable_get(:@kad_satan_sp) != true and ent[1].include?("ゴハン") and (rect.y == 384 or rect.y == 496)
      z1 = pose57_raw_pic(POSE57_GOHAN_Z1S)
      return [z1, Rect.new(0, rect.y, 96, 112)] if z1.is_a?(Bitmap) and !z1.disposed? and z1.height >= rect.y + 112
      return nil
    end
    return nil unless rect.x == 0 and (h == 96 or h == 192) and rect.width == src.width and rect.y >= 0 and rect.y % h == 0
    return nil unless $cha_set_action.is_a?(Array)
    label = $cha_set_action[sc.instance_variable_get(:@chanum).to_i].to_i
    return nil if label <= 10
    row = rect.y / h
    nsrc = src
    nrow = row
    # 撒旦頂替時，快取可能用別的角色名稱登記到撒旦的必殺技圖；以圖本身的撒旦標記為準
    satan_s = (src.instance_variable_get(:@kad_satan_sp) == true)
    special = (ent[2] or satan_s)
    cls = (satan_s ? nil : ent[3])
    if cls != nil
      # 大猿
      unless pose57_ape_native?(label)
        c = cls[row, 1]
        if special
          if c == "K" or c == "W" or c == "H"
            nrow = 2
          elsif c == "B" or c == "_" or c == "s" or (row >= 6 and row <= 11 and row != 8)
            nrow = 1
          end
        else
          if c == "B" or c == "W" or c == "_"
            nrow = 0
          elsif c == "H"
            nrow = 1
          end
        end
        nrow = 0 if c == nil
      end
    elsif special and !satan_s and ent[1] == POSE57_GOHAN_Z3S and row >= 9 and row <= 16
      if satan_pic_ok?(POSE57_GOHAN_ZGS)
        zg = Cache.picture(POSE57_GOHAN_ZGS)
        nsrc = zg if zg.is_a?(Bitmap) and !zg.disposed? and zg.width == src.width and zg.height >= (row + 1) * h
      end
    end
    # 撒旦必殺技圖：發射中的踢腿 → 揮拳
    if special and cls == nil and SAT57_ROWS[nrow] != nil and (satan_s or ent[1] =~ /サタン|撒旦/) and pose57_fire_win?(sc, SAT57_WIN)
      nrow = SAT57_ROWS[nrow]
    end
    # 發射中的踢腿／飛撲姿勢 → 揮拳（一般圖）
    if !special and FIRE57_ROWS[nrow] != nil
      st = sc.instance_variable_get(:@kad57_sticky)
      st = {} unless st.is_a?(Hash)
      key = [src.object_id, nrow]
      if st[key] != nil
        nrow = st[key]
      elsif pose57_fire_win?(sc)
        st[key] = FIRE57_ROWS[nrow]
        nrow = st[key]
      end
      sc.instance_variable_set(:@kad57_sticky, st)
    end
    return nil if nsrc.equal?(src) and nrow == row
    return nil if (nrow + 1) * h > nsrc.height
    [nsrc, Rect.new(0, nrow * h, rect.width, h)]
  rescue StandardError
    nil
  end
end

class << Cache
  alias_method :kad_enh_picture_pose57, :picture unless method_defined?(:kad_enh_picture_pose57) or private_method_defined?(:kad_enh_picture_pose57)
  def picture(filename)
    bmp = kad_enh_picture_pose57(filename)
    KAD_ENH.pose57_register(filename, bmp) if filename.is_a?(String)
    bmp
  end
end

class Scene_Db_Battle_Anime
  if (method_defined?(:anime_pattern) or private_method_defined?(:anime_pattern)) and !(method_defined?(:kad_enh_anime_pattern57) or private_method_defined?(:kad_enh_anime_pattern57))
    alias_method :kad_enh_anime_pattern57, :anime_pattern
    def anime_pattern(n, *args)
      @kad57_pat = n
      @kad57_pf = @battle_anime_frame
      kad_enh_anime_pattern57(n, *args)
    end
  end
  if (method_defined?(:battle_start) or private_method_defined?(:battle_start)) and !(method_defined?(:kad_enh_battle_start57) or private_method_defined?(:kad_enh_battle_start57))
    alias_method :kad_enh_battle_start57, :battle_start
    def battle_start(*args)
      @kad57_sticky = {}
      @kad57_pat = nil
      kad_enh_battle_start57(*args)
    end
  end
end

# 大猿使用超級龜派氣功／瞬間移動龜派氣功等：發射特寫大圖原本畫人形悟空，改畫大猿（嘴巴對準氣功彈的位置）
module KAD_ENH
  BIG57_RE = /\A(加強版_黒髪_)?(Z3|ZG)_必殺技_超カメハメ波[12]?\((悟空|未来悟飯)[^)]*\)\z/
  # 特寫大圖中氣功彈中心的位置（相對大圖左上角）
  BIG57_BALL = {"Z3" => [98, 76], "ZG" => [32, 102]}
  APE57_MOUTH = [140, 64]   # 大猿大圖（192 格）嘴巴位置
  @big57 = {}
  def self.big57_register(name, bmp)
    return if bmp == nil or !name.is_a?(String)
    m = BIG57_RE.match(name)
    @big57[bmp.object_id] = [bmp, m[2]] if m != nil
  rescue StandardError
  end

  # 回傳 [大猿圖, 範圍, x, y] 或 nil
  def self.big57_swap(src, rect, x, y)
    return nil if src.nil?
    ent = @big57[src.object_id]
    return nil unless ent != nil and ent[0].equal?(src)
    sc = $scene
    return nil unless sc != nil and sc.class.to_s == "Scene_Db_Battle_Anime"
    return nil unless sc.instance_variable_get(:@attackcourse) == 0
    chanum = sc.instance_variable_get(:@chanum).to_i
    id = $partyc[chanum]
    sp = swap_pic rescue nil
    id = sp[id] if sp.is_a?(Hash) and sp[id].is_a?(Integer)
    return nil unless id.is_a?(Integer) and oozaru?(id)
    nm = ape_pic(id, 1, false)
    return nil unless nm.is_a?(String) and satan_pic_ok?(nm)
    bmp = Cache.picture(nm)
    return nil unless bmp.is_a?(Bitmap) and !bmp.disposed? and bmp.width == 192 and bmp.height >= 192
    b = BIG57_BALL[ent[1]]
    [bmp, Rect.new(0, 0, 192, 192), x + b[0] - APE57_MOUTH[0], y + b[1] - APE57_MOUTH[1]]
  rescue StandardError
    nil
  end
end

# 撒旦頂替時，撒旦的圖是在較內層的貼圖步驟才換上的；在最內層再檢查一次（同一規則，重複套用結果不變）
class Bitmap
  if (method_defined?(:kad_enh_blt_s4) or private_method_defined?(:kad_enh_blt_s4)) and !(method_defined?(:kad_enh_blt_s4_57) or private_method_defined?(:kad_enh_blt_s4_57))
    alias_method :kad_enh_blt_s4_57, :kad_enh_blt_s4
    def kad_enh_blt_s4(x, y, src_bitmap, src_rect, *args)
      begin
        ent = KAD_ENH.instance_variable_get(:@pose57_kind)[src_bitmap.object_id]
        if ent != nil and (ent[1].to_s =~ /サタン|撒旦/ or src_bitmap.instance_variable_get(:@kad_satan_sp) == true)
          r = KAD_ENH.pose57_swap(src_bitmap, src_rect)
          return kad_enh_blt_s4_57(x, y, r[0], r[1], *args) if r != nil
        end
      rescue StandardError
      end
      kad_enh_blt_s4_57(x, y, src_bitmap, src_rect, *args)
    end
  end
end

class << Cache
  alias_method :kad_enh_picture_big57, :picture unless method_defined?(:kad_enh_picture_big57) or private_method_defined?(:kad_enh_picture_big57)
  def picture(filename)
    bmp = kad_enh_picture_big57(filename)
    KAD_ENH.big57_register(filename, bmp) if filename.is_a?(String)
    bmp
  end
end

class Bitmap
  alias_method :kad_enh_blt_pose57, :blt unless method_defined?(:kad_enh_blt_pose57) or private_method_defined?(:kad_enh_blt_pose57)
  def blt(x, y, src_bitmap, src_rect, opacity = 255)
    begin
      g = KAD_ENH.big57_swap(src_bitmap, src_rect, x, y)
      return kad_enh_blt_pose57(g[2], g[3], g[0], g[1], opacity) if g != nil
      r = KAD_ENH.pose57_swap(src_bitmap, src_rect)
      return kad_enh_blt_pose57(x, y, r[0], r[1], opacity) if r != nil
    rescue StandardError
    end
    kad_enh_blt_pose57(x, y, src_bitmap, src_rect, opacity)
  end
  if (method_defined?(:stretch_blt) or private_method_defined?(:stretch_blt)) and !(method_defined?(:kad_enh_stretch_blt_pose57) or private_method_defined?(:kad_enh_stretch_blt_pose57))
    alias_method :kad_enh_stretch_blt_pose57, :stretch_blt
    def stretch_blt(dest_rect, src_bitmap, src_rect, opacity = 255)
      begin
        r = KAD_ENH.pose57_swap(src_bitmap, src_rect)
        return kad_enh_stretch_blt_pose57(dest_rect, r[0], r[1], opacity) if r != nil
      rescue StandardError
      end
      kad_enh_stretch_blt_pose57(dest_rect, src_bitmap, src_rect, opacity)
    end
  end
end

#==============================================================================
# ■ 第五十六次 第 15 項：大猿「能量波」(246) 從嘴巴發射
#   原版只有托馬等 4 人的巨大大猿有嘴巴位置；加強版的大猿（悟空、悟飯、貝吉塔、特蘭克斯、巴達克等）
#   原本用一般人物的胸口位置。巨大大猿時改用嘴巴位置（與「大能量波」相同的對應）。
#==============================================================================
module KAD_ENH
  RAY2431_BIG_GOHAN = [298, 114]
  RAY2431_BIG_OTHER = [310, 112]
  def self.ray_2431(scene, x, y)
    chanum = scene.instance_variable_get(:@chanum).to_i
    id = scene.instance_variable_get(:@btl_ani_cha_chg_no)
    id = $partyc[chanum] unless id.is_a?(Integer) and id != 0
    return [x, y] unless OOZ_NEW[id] != nil and oozaru?(id)
    return [x, y] unless $cha_bigsize_on.is_a?(Array) and $cha_bigsize_on[chanum] == true
    p = ((id == 5 or id == 18) ? RAY2431_BIG_GOHAN : RAY2431_BIG_OTHER)
    [p[0], p[1]]
  rescue StandardError
    [x, y]
  end
end

#==============================================================================
# ■ 第五十七次：新必殺技、新組合技的資料（使用者指定）
#   新必殺技（一開始就學會；撒旦也學會、也能用；撒旦使用時同其他招式：KI 減半、傷害＋10）：
#     克林　66「八岐大蛇炮」KI30／300、67「八岐蛇斬波」KI80／650、68「表現地球最強給老婆看！」KI90／720
#     悟空　28「40倍界王拳」KI50／500、30「50倍界王拳」KI70／600（超悟空也有）
#     飲茶　76「狂狼破軍彈」KI80／680
#     以上全部敵方全體攻擊。
#   改名：克林 63「擴散能量波」→「雙龍炮」；組合技 820「超能力氣功炮改」→「新．超能力氣功炮」。
#   新組合技（技能 890～901，一開始就解鎖、熟練度與卡片不設限制，全部敵方全體攻擊、撒旦可頂替）：見 NEW57_COMBOS。
#     餃子＋天津飯的 8 招另加「必中＋束縛」（束縛回合數與原版超能力相同）。
#     組合技基礎值＝成員實際所出招式的基礎傷害總和（第五十四次規則）；狼鶴爆擊破、必殺．狂狼雙鶴擊依使用者指定的招式加總。
#==============================================================================
module KAD_ENH
  # 編號 => [角色, 複製來源招式, 名稱, KI, 基礎傷害, 屬性]
  NEW57_SKILLS = {
    66 => [6, 63, "八岐大蛇炮", 30, 300, [27, 28]],
    67 => [6, 63, "八岐蛇斬波", 80, 650, [28, 29]],
    68 => [6, 63, "表現地球最強給老婆看！", 90, 720, [28, 29]],
    28 => [3, 7, "30倍界王拳", 50, 500, [28, 29]],   # 第五十九次改名（原「40倍界王拳」，使用者 11/09 18:59 指定；其他不變）
    30 => [3, 7, "50倍界王拳", 70, 600, [28, 29]],
    76 => [7, 74, "狂狼破軍彈", 80, 680, [28, 29]]
  }
  NEW57_GRANT = {3 => [28, 30], 14 => [28, 30], 6 => [66, 67, 68], 7 => [76]}
  # 組合技編號 => [名稱, 成員（演出順序）, 各成員招式, 另加屬性, 基礎值加總用的招式（nil＝實際所出招式）]
  NEW57_COMBOS = {
    890 => ["超激魔．狼．鶴！！！", [4, 7, 8], [39, 74, 85], [], nil],
    891 => ["超能力四身拳", [9, 8], [92, 82], [12], nil],
    892 => ["超能力四身氣功炮", [9, 8], [92, 84], [12], nil],
    893 => ["精神氣功炮", [9, 8], [93, 83], [12], nil],
    894 => ["精神四身氣功炮", [9, 8], [93, 84], [12], nil],
    895 => ["新．精神氣功炮", [9, 8], [93, 85], [12], nil],
    896 => ["念力氣功炮", [9, 8], [94, 83], [12], nil],
    897 => ["念力四身氣功炮", [9, 8], [94, 84], [12], nil],
    898 => ["新．念力氣功炮", [9, 8], [94, 85], [12], nil],
    899 => ["狼鶴爆擊破", [7, 8], [75, 84], [], [75, 74, 84]],
    900 => ["必殺．狂狼雙鶴擊", [7, 8, 9], [74, 85, 95], [], [75, 74, 85, 95]],
    901 => ["八岐殺破狼", [6, 7], [67, 76], [], nil],
    902 => ["雙重魔空包圍彈", [4, 5], [40, 40], [], nil],
    903 => ["三重魔空包圍彈", [4, 5, 25], [40, 40, 40], [], nil],
    904 => ["四重魔空包圍彈", [4, 5, 25, 17], [40, 40, 40, 40], [], nil]
  }
  # 魔空包圍彈的組合技：比克、悟飯、未來悟飯、特蘭克斯（各型態各自一列，比照原表寫法）任 2／3／4 人；
  # 撒旦頂替任一人的列由撒旦頂替機制自動產生。
  MAKU57_PERSONS = [[4], [5, 18], [25, 26], [17, 20]]
  NEW57_COMBO_VARIANTS = {}
  # （遊戲的 Ruby 1.8.1 沒有 combination／product，自己展開）
  def self.maku57_choose(list, k)
    return [[]] if k == 0
    r = []
    for i in 0...list.size
      maku57_choose(list[(i + 1)..-1], k - 1).each { |rest| r.push([list[i]] + rest) }
    end
    r
  end

  def self.maku57_expand(ps)
    return [[]] if ps.empty?
    r = []
    ps[0].each { |a| maku57_expand(ps[1..-1]).each { |rest| r.push([a] + rest) } }
    r
  end
  [[902, 2], [903, 3], [904, 4]].each do |no, k|
    rows = []
    maku57_choose(MAKU57_PERSONS, k).each do |ps|
      maku57_expand(ps).each { |m| rows.push(m) }
    end
    NEW57_COMBOS[no][1] = rows[0]
    NEW57_COMBOS[no][2] = Array.new(k, 40)
    NEW57_COMBO_VARIANTS[no] = rows[1..-1]
  end
  NEW57_COMBO_TEMPLATE = 878      # 複製這個組合技的技能資料與組合技列（無解鎖條件）
  NEW57_RENAME = {63 => "雙龍炮"}
  COMBO_TW[820] = "新．超能力氣功炮"
  MENU_SKILL_TW[820] = "新．超能力氣功炮"
  NEW57_RENAME.each { |s, n| MENU_SKILL_TW[s] = n }
  NEW57_SKILLS.each { |s, v| MENU_SKILL_TW[s] = v[2] }
  NEW57_COMBOS.each { |s, v| COMBO_TW[s] = v[0]; MENU_SKILL_TW[s] = v[0] }
  @combo_tw_inst = nil

  # 開局全解鎖：學會、熟練度
  NEW57_GRANT.each do |a, l|
    GRANT_SKILLS[a] = (GRANT_SKILLS[a] || []) + l.reject { |s| (GRANT_SKILLS[a] || []).include?(s) }
  end
  (NEW57_SKILLS.keys + NEW57_COMBOS.keys).each { |s| LEVEL_IDS.push(s) unless LEVEL_IDS.include?(s) }

  # 撒旦也學會（排在原角色招式的後面）
  NEW57_SKILLS.each do |s, v|
    c = v[0]
    next if SAT55_LIST.include?(s)
    last = nil                       # （Ruby 1.8.1 的 rindex 不能帶區塊）
    SAT55_LIST.each_with_index { |x, i| last = i if SAT55_OWNER[x] == c }
    if last != nil
      SAT55_LIST.insert(last + 1, s)
    else
      SAT55_LIST.push(s)
    end
    SAT55_OWNER[s] = c
  end
  SAT55_ORDER.clear
  SAT55_LIST.each_with_index { |s, i| SAT55_ORDER[s] = i }
  SAT_PLUS_IDS.replace(SAT55_LIST)
  GRANT_SKILLS[SATAN] = SAT55_LIST.dup

  def self.install57
    return if $data_skills == nil or @new57_data.equal?($data_skills)
    begin; install54; rescue StandardError; end   # 先套第五十四次數值表，再套本次規則
    NEW57_SKILLS.each do |sid, v|
      src = $data_skills[v[1]]
      next if src == nil
      cur = $data_skills[sid]
      # 該格不是空的（別的修改已經用掉）就不覆蓋
      next if cur != nil and cur.name.to_s != "" and cur.name.to_s != v[2]
      sk = Marshal.load(Marshal.dump(src))
      sk.id = sid
      sk.name = v[2]
      sk.description = v[2]
      sk.mp_cost = v[3]
      sk.base_damage = v[4]
      sk.scope = 2
      sk.element_set = v[5].dup
      $data_skills[sid] = sk
    end
    values57
    NEW57_RENAME.each do |sid, n|
      sk = $data_skills[sid]
      sk.description = n if sk != nil
    end
    tpl = $data_skills[NEW57_COMBO_TEMPLATE]
    if tpl != nil
      NEW57_COMBOS.each do |sid, v|
        cur = $data_skills[sid]
        next if cur != nil and cur.name.to_s != "" and cur.name.to_s != v[0]
        sk = Marshal.load(Marshal.dump(tpl))
        sk.id = sid
        sk.name = v[0]
        sk.description = v[0]
        sk.mp_cost = 0
        sk.scope = 2
        el = tpl.element_set.dup
        v[3].each { |e| el.push(e) unless el.include?(e) }
        sk.element_set = el.sort
        sum = 0
        (v[4] || v[2]).each { |t| sum += ($data_skills[t] == nil ? 0 : $data_skills[t].base_damage.to_i) }
        sk.base_damage = sum
        $data_skills[sid] = sk
      end
    end
    @satan_gain = nil
    @new57_data = $data_skills
  rescue StandardError => e
    log("第五十七次新招式資料建立失敗 " + e.message.to_s) rescue nil
  end

  # 追加第 4 項：KI 與基礎傷害
  #   指定招式先改成指定的 KI／基礎傷害；再依 KI 套規則（只升不降）：
  #   KI60＝550；61～70＝650；71～80＝700；81～90＝750；91～100＝800；100 以上＝850
  #   （規則沒涵蓋的 KI 往上一級看齊，使用者 11/09 決定；新招式也套用）
  VALUES57_FIXED = {39 => [60, 550], 32 => [55, 500], 123 => [55, 500], 149 => [55, 500],
                    173 => [55, 500], 125 => [60, 550], 104 => [60, 550]}
  # 使用者 11/09 11:12 追加指定（優先於上面的規則；規則只升不降，不會再改動這些值）
  VALUES57_FIXED.update({
    68 => [90, 800], 76 => [80, 725],                       # 表現地球最強給老婆看！、狂狼破軍彈（KI 不變）
    176 => [50, 550], 177 => [60, 650], 178 => [70, 750], 181 => [100, 800],   # 特蘭克斯：烈焰攻擊、閃耀劍擊、烈弧攻擊、終結爆裂
    228 => [35, 400], 229 => [60, 660],                     # 龜仙人：萬國驚天掌、MAX龜派氣功
    103 => [30, 330], 104 => [60, 660], 107 => [90, 750]    # 琪琪：氣功爆彈、超級氣功爆彈、芭蕉扇
  })
  # 多重能量波（KI40／360）、大能量波（KI50／520）：所有我方角色與撒旦會用的那幾招
  [192, 202, 212, 247, 256, 266, 274, 290].each { |sid| VALUES57_FIXED[sid] = [40, 360] }
  [143, 148, 193, 203, 213, 248, 267, 275, 292].each { |sid| VALUES57_FIXED[sid] = [50, 520] }
  # 追加第 1 項：魔空包圍彈改為全體攻擊
  SCOPE57_ALL = [40]

  def self.value57_rule(ki)
    return nil if ki < 60
    return 550 if ki == 60
    return 650 if ki <= 70
    return 700 if ki <= 80
    return 750 if ki <= 90
    return 800 if ki <= 100
    850
  end

  def self.values57
    # 敵人用同編號招式時照改數值前的基礎傷害（比照第五十四次）：沒記過的先記下原值
    @orig54 = {} unless @orig54.is_a?(Hash)
    VALUES57_FIXED.each do |sid, v|
      sk = $data_skills[sid]
      next if sk == nil
      @orig54[sid] = sk.base_damage unless @orig54.has_key?(sid)
      sk.mp_cost = v[0]
      sk.base_damage = v[1]
    end
    for sid in 1...700
      sk = $data_skills[sid]
      next if sk == nil or sk.name.to_s == ""
      r = value57_rule(sk.mp_cost.to_i)
      if r != nil and sk.base_damage.to_i < r
        @orig54[sid] = sk.base_damage unless @orig54.has_key?(sid)
        sk.base_damage = r
      end
    end
    SCOPE57_ALL.each { |sid| $data_skills[sid].scope = 2 if $data_skills[sid] != nil }
  end

  # 組合技列：附加在原表後、撒旦列之前（之後撒旦頂替列會依這些列自動產生）
  def self.add_new57_rows
    return unless $scombo_no.is_a?(Array) and $scombo_cha.is_a?(Array) and $scombo_count.is_a?(Integer)
    x = nil
    for i in 0..$scombo_count
      if $scombo_no[i].to_i == NEW57_COMBO_TEMPLATE
        x = i
        break
      end
    end
    return if x == nil
    have = {}
    for i in 0..$scombo_count
      have[$scombo_no[i].to_i] = true
    end
    added = 0
    rows = []
    NEW57_COMBOS.each do |no, v|
      next if have[no]
      rows.push([no, v[1], v[2]])
      (NEW57_COMBO_VARIANTS[no] || []).each { |m| rows.push([no, m, v[2]]) }
    end
    rows.each do |no, mem, tec|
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
      $scombo_chk_scenario_progress[i] = 0
      $scombo_renban << i if $scombo_renban.is_a?(Array)
      added += 1
    end
    $scombo_renban = (0..($scombo_count + 1)).to_a if $scombo_renban.is_a?(Array)
    log("第五十七次新組合技列已加入 " + added.to_s + " 列") rescue nil
  rescue StandardError => e
    log("第五十七次新組合技列加入失敗 " + e.message.to_s) rescue nil
  end

  class << self
    alias_method :kad_enh_add_satan_combos57, :add_satan_combos unless method_defined?(:kad_enh_add_satan_combos57)
    def add_satan_combos
      begin
        install57
        add_new57_rows
      rescue StandardError
      end
      kad_enh_add_satan_combos57
    end

    alias_method :kad_enh_enforce57, :enforce unless method_defined?(:kad_enh_enforce57)
    def enforce
      kad_enh_enforce57
      install57
    end

    # 組合技基礎值：指定招式加總的組合技
    alias_method :kad_enh_combo_base57, :combo_base54 unless method_defined?(:kad_enh_combo_base57)
    def combo_base54(scene)
      r = kad_enh_combo_base57(scene)
      begin
        if r != nil
          no = $cha_set_action[scene.instance_variable_get(:@chanum).to_i].to_i - 10
          v = NEW57_COMBOS[no]
          if v != nil and v[4] != nil
            sum = 0
            v[4].each { |t| sum += $data_skills[t].base_damage.to_i }
            mem = scene.instance_variable_get(:@btl_ani_scombo_cha)
            tec = scene.instance_variable_get(:@btl_ani_scombo_flag_tec)
            if mem.is_a?(Array) and tec.is_a?(Array)
              mem.each_with_index { |c, i| sum += SAT55_PLUS if c.to_i == SATAN and SAT55_LIST.include?(tec[i].to_i) }
            end
            r = [r[0], sum]
          end
        end
      rescue StandardError
      end
      r
    end
  end
end

#==============================================================================
# ■ 第五十七次：克林「八岐大蛇炮」(66) 演出
#   前半同「雙龍炮」（Z3 圖樣 2163）；雙龍炮一分為四的氣功彈改為一分為八，每顆放大 1.5 倍；
#   後半（敵人畫面由上往下掉的氣功彈）同雙龍炮，氣功彈也放大 1.5 倍。全體攻擊第 2 個敵人起同雙龍炮只播後半。
#   一律播 Z3 版演出。撒旦使用時比照撒旦使用雙龍炮的圖替換。
#==============================================================================
module KAD_ENH
  HYDRA57_LABEL = 76            # 八岐大蛇炮（技能 66）
  HYDRA57_BASE = 73             # 雙龍炮（技能 63）的演出
  HYDRA57_PAT = 2163
  HYDRA57_N = 8
  HYDRA57_SCALE = 1.5
  HYDRA57_BALL = "Z3_必殺技_超カメハメ波(球点滅)"
  HYDRA57_GROUND = 292          # 原版：氣功彈落到 y＝356－64 就消失
  # 第 176 格時各顆氣功彈中心與畫面中央的距離（原版 4 顆：±74、±182；8 顆平均排開）
  HYDRA57_OFF = [26, 78, 130, 182, -26, -78, -130, -182]
  # 新招式演出時借用的原招式（撒旦圖替換也依原招式）
  NEW57_ANIM_SID = {66 => 63}

  def self.hydra57?(scene)
    return false unless scene.instance_variable_get(:@attackcourse) == 0
    return false unless $cha_set_action.is_a?(Array)
    lab = $cha_set_action[scene.instance_variable_get(:@chanum).to_i]
    ch = scene.instance_variable_get(:@kad_chain)
    return true if lab == HYDRA57_LABEL and ch == nil
    o = seq57_opt(scene)
    o != nil and o[:hydra] == true
  rescue StandardError
    false
  end

  def self.hydra57_ball
    pic = Cache.picture(HYDRA57_BALL)
    d = (32 * HYDRA57_SCALE).round
    grp53_scaled(HYDRA57_BALL, pic, 0, 0, 32, 32, d, d)
  rescue StandardError
    nil
  end

  # 新招式：是否為第五十七次新增、需強制 Z3 演出的標籤
  NEW57_Z3_LABELS = {HYDRA57_LABEL => true}

  class << self
    alias_method :kad_enh_chain_label57h, :chain_label unless method_defined?(:kad_enh_chain_label57h)
    def chain_label(scene, label)
      return HYDRA57_BASE if label == HYDRA57_LABEL and scene.instance_variable_get(:@kad_chain) == nil
      kad_enh_chain_label57h(scene, label)
    end

    alias_method :kad_enh_anim_progress57, :anim_progress unless method_defined?(:kad_enh_anim_progress57)
    def anim_progress(p, label)
      begin
        sc = cur_scene
        if sc != nil and sc.instance_variable_get(:@attackcourse) == 0 and $cha_set_action.is_a?(Array) and
           NEW57_Z3_LABELS[$cha_set_action[sc.instance_variable_get(:@chanum).to_i]] and ANIM_LABELS[2][label]
          return 2
        end
      rescue StandardError
      end
      kad_enh_anim_progress57(p, label)
    end

    # 撒旦使用新招式：圖替換比照借用的原招式
    alias_method :kad_enh_sat_active_sid57, :sat_active_sid unless method_defined?(:kad_enh_sat_active_sid57)
    def sat_active_sid(scene)
      r = kad_enh_sat_active_sid57(scene)
      (r != nil and NEW57_ANIM_SID[r] != nil) ? NEW57_ANIM_SID[r] : r
    end
  end
end

class Scene_Db_Battle_Anime
  if (method_defined?(:anime_pattern) or private_method_defined?(:anime_pattern)) and !(method_defined?(:kad_enh_anime_pattern_hydra57) or private_method_defined?(:kad_enh_anime_pattern_hydra57))
  alias_method :kad_enh_anime_pattern_hydra57, :anime_pattern
    def anime_pattern(n, *args)
      if n == KAD_ENH::HYDRA57_PAT and @all_attack_count.to_i <= 1 and @battle_anime_frame >= 139 and @battle_anime_frame <= 210
        begin
          if KAD_ENH.hydra57?(self)
            if @battle_anime_frame == 139
              r = kad_enh_anime_pattern_hydra57(n, *args)
              c = 320 - (32 * KAD_ENH::HYDRA57_SCALE).round / 2
              @kad57_hx = Array.new(KAD_ENH::HYDRA57_N) { c.to_f }
              @kad57_hy = 0
              return r
            end
            return kad57_hydra_frame
          end
        rescue StandardError => e
          KAD_ENH.log("八岐大蛇炮演出出錯：" + e.message.to_s) rescue nil
        end
      end
      kad_enh_anime_pattern_hydra57(n, *args)
    end
  end

  # 第 140～210 格：8 顆放大的氣功彈往左右散開、往下掉（原版雙龍炮 4 顆的軌跡等比例分配）
  def kad57_hydra_frame
    f = @battle_anime_frame
    b = KAD_ENH.hydra57_ball
    d = (32 * KAD_ENH::HYDRA57_SCALE).round
    @kad57_hx = Array.new(KAD_ENH::HYDRA57_N) { (320 - d / 2).to_f } unless @kad57_hx.is_a?(Array)
    @kad57_hy = 0 unless @kad57_hy.is_a?(Integer)
    y = @kad57_hy
    if b != nil and y < KAD_ENH::HYDRA57_GROUND
      h = KAD_ENH::HYDRA57_GROUND - y
      h = d if h > d
      for i in 0...@kad57_hx.size
        @back_window.contents.blt(@kad57_hx[i].round, y, b, Rect.new(0, 0, d, h))
      end
    end
    if f < 150
      @kad57_hy += 2
    elsif f < 160
      @kad57_hy += 4
    elsif f < 170
      @kad57_hy += 8
    elsif f < 180
      @kad57_hy += 16
    end
    for i in 0...@kad57_hx.size
      k = KAD_ENH::HYDRA57_OFF[i].to_f / 182
      @kad57_hx[i] += (f < 160 ? 4 * k : 6 * k)
    end
    output_battle_anime @output_anime_type, @output_anime_type_y, @btl_ani_cha_chg_no
    @battle_anime_result
  end

  # 敵人畫面由上往下掉的氣功彈（效果 259）：放大 1.5 倍，中心不變
  if (method_defined?(:effect_pattern) or private_method_defined?(:effect_pattern)) and !(method_defined?(:kad_enh_effect_pattern_hydra57) or private_method_defined?(:kad_enh_effect_pattern_hydra57))
  alias_method :kad_enh_effect_pattern_hydra57, :effect_pattern
    def effect_pattern(n, ray_x = 0, ray_y = 0, *args)
      if n == 259
        begin
          if KAD_ENH.hydra57?(self)
            b = KAD_ENH.hydra57_ball
            if b != nil
              d = b.width
              @back_window.contents.blt(ray_x + 16 - d / 2, ray_y + @effect_anime_frame * RAY_SPEED / 2 + 16 - d / 2, b, Rect.new(0, 0, d, d))
              @ray_anime_frame += 1
              @effect_anime_frame += 1
              return
            end
          end
        rescue StandardError
        end
      end
      kad_enh_effect_pattern_hydra57(n, ray_x, ray_y, *args)
    end
  end
end

#==============================================================================
# ■ 第五十七次：新招式／新組合技的串連演出（共用）
#   每招由數個「段落」組成，每段播放一個既有招式的演出（可只播到指定格、可略過飛入），
#   最後一段借用既有招式的流程（含傷害），把該招式本體改畫成這招的收尾演出。
#   全體攻擊：第 2 個敵人起只播「收尾」段（:short）。
#   段落選項：
#     :cut    {圖樣 => 格}  該圖樣播到這一格為止（這一格不畫，直接接下一段）
#     :no31   不重播「飛入」（同一人連續出招時）；:no32 不重播「移至發動畫面」
#     :skipfly 不播飛入與移至發動畫面（人物移出畫面，直接看敵人）；:from {圖樣 => 格} 從這一格開始播
#     :hydra  雙龍炮改為八岐版（8 顆、1.5 倍）
#     :final  收尾方法名；:host 收尾段被改畫的本體圖樣
#     :mem    組合技：此段由第幾位成員演出；:sid 撒旦演出這段時比照的招式
#==============================================================================
module KAD_ENH
  SEQ57 = {}

  def self.seq57_active?(scene)
    scene != nil and scene.instance_variable_get(:@kad_chain).is_a?(Array) and
      SEQ57[scene.instance_variable_get(:@kad_chain_src)] != nil and
      scene.instance_variable_get(:@kad57_plan).is_a?(Array)
  rescue StandardError
    false
  end

  def self.seq57_opt(scene)
    return nil unless seq57_active?(scene)
    plan = scene.instance_variable_get(:@kad57_plan)
    st = scene.instance_variable_get(:@kad_chain_stage).to_i
    e = plan[st]
    e == nil ? nil : e[1]
  rescue StandardError
    nil
  end

  def self.seq57_chain(scene, label)
    ch = scene.instance_variable_get(:@kad_chain)
    if ch == nil
      spec = SEQ57[label]
      return nil if spec == nil
      plan = (scene.instance_variable_get(:@all_attack_count).to_i >= 2 ? spec[:short] : spec[:full])
      return nil unless plan.is_a?(Array) and plan.size > 0
      plan.each { |l, o| return nil unless anim_known?(l) }
      scene.instance_variable_set(:@kad57_plan, plan)
      scene.instance_variable_set(:@kad_chain, plan.map { |l, o| l })
      scene.instance_variable_set(:@kad_chain_src, label)
      scene.instance_variable_set(:@kad_chain_stage, 0)
    elsif scene.instance_variable_get(:@kad_chain_src) != label or !scene.instance_variable_get(:@kad57_plan).is_a?(Array)
      return nil
    end
    plan = scene.instance_variable_get(:@kad57_plan)
    st = scene.instance_variable_get(:@kad_chain_stage)
    st = 0 unless st.is_a?(Integer) and st >= 0 and st < plan.size
    l, o = plan[st]
    if o[:mem] != nil
      mem = scene.instance_variable_get(:@btl_ani_scombo_cha)
      c = (mem.is_a?(Array) ? mem[o[:mem]].to_i : 0)
      scene.instance_variable_set(:@btl_ani_cha_chg_no, c)
      self.sat_sid = ((c == SATAN and o[:sid] != nil) ? o[:sid] : nil)
    else
      scene.instance_variable_set(:@btl_ani_cha_chg_no, 0)
      i = scene.instance_variable_get(:@chanum).to_i
      sat = ($partyc.is_a?(Array) and $partyc[i] == SATAN and scene.instance_variable_get(:@scombo_flag) != true)
      self.sat_sid = (sat ? o[:sid] : nil)
    end
    l
  rescue StandardError => e
    log("新招式串連演出出錯：" + e.message.to_s) rescue nil
    nil
  end

  class << self
    alias_method :kad_enh_chain_label57s, :chain_label unless method_defined?(:kad_enh_chain_label57s)
    def chain_label(scene, label)
      if SEQ57[label] != nil
        r = seq57_chain(scene, label)
        return r if r != nil
      end
      kad_enh_chain_label57s(scene, label)
    end

    alias_method :kad_enh_anim_progress57s, :anim_progress unless method_defined?(:kad_enh_anim_progress57s)
    def anim_progress(p, label)
      begin
        return 2 if ANIM_LABELS[2][label] and seq57_active?(cur_scene)
      rescue StandardError
      end
      kad_enh_anim_progress57s(p, label)
    end
  end
end

class Scene_Db_Battle_Anime
  if (method_defined?(:anime_pattern) or private_method_defined?(:anime_pattern)) and !(method_defined?(:kad_enh_anime_pattern_seq57) or private_method_defined?(:kad_enh_anime_pattern_seq57))
  alias_method :kad_enh_anime_pattern_seq57, :anime_pattern
    def anime_pattern(n, *args)
      o = nil
      begin
        o = KAD_ENH.seq57_opt(self)
      rescue StandardError
        o = nil
      end
      if o != nil
        begin
          if ((o[:final] != nil and !o[:keepfly]) or o[:skipfly]) and (n == 31 or n == 32)
            # 收尾段：不重播飛入、移至發動畫面（:keepfly 的收尾段照常飛入）
            set_chr_display_out
            @chr_cutin = false
            @chr_cutin_flag = false
            @tec_output_back = false
            anime_pattern_fromat
            return @battle_anime_result + 1
          end
          if n == 31 and o[:no31]
            # 原版飛入結束時人物停在發動位置
            @chax = TEC_CENTER_CHAX
            @chay = STANDARD_CHAY
            anime_pattern_fromat
            @output_anime_type = 1
            return @battle_anime_result + 1
          end
          if n == 32 and o[:no32]
            # 原版「移至發動畫面」結束時的狀態：發動畫面背景、特寫依旗標開啟
            anime_pattern_fromat
            @output_anime_type = 1
            @tec_output_back = true
            @chr_cutin = true if @chr_cutin_flag == true
            return @battle_anime_result + 1
          end
          fr = (o[:from].is_a?(Hash) ? o[:from][n] : nil)
          if fr != nil and @battle_anime_frame < fr
            # 只播這個圖樣的後段：直接從指定格開始（原版第 0 格的初始設定由 :ivars 補上）
            @battle_anime_frame = fr
            (o[:ivars] || {}).each { |k, v| instance_variable_set(k, v) }
            # 第六十二次：從中途起播時，敵人位置改回原版在這一格的位置（前一段若停在敵人畫面，
            #   敵人會留在畫面中央，蓋在後面成員的出招畫面上；打大猿等大型敵人時特別明顯）
            ep = (defined?(KAD_ENH::FROM62_ENEPOS) ? KAD_ENH::FROM62_ENEPOS[[n, fr]] : nil)
            if ep != nil
              @enex = ep[0] if ep[0] != nil
              @eney = ep[1] if ep[1] != nil
            end
          end
          if o[:final] != nil and n == o[:host]
            return send(o[:final])
          end
          c = (o[:cut].is_a?(Hash) ? o[:cut][n] : nil)
          if c != nil and @battle_anime_frame >= c
            @tec_output_back = false
            @ray_anime_type = 0
            @ray_anime_frame = 0
            @effect_anime_pattern = 0
            @chr_cutin = false
            @chr_cutin_flag = false
            anime_pattern_fromat
            return @battle_anime_result + 1
          end
        rescue StandardError => e
          KAD_ENH.log("新招式串連演出出錯：" + e.message.to_s) rescue nil
        end
      end
      kad_enh_anime_pattern_seq57(n, *args)
    end
  end
end

#==============================================================================
# ■ 第五十七次：克林「八岐蛇斬波」(67)
#   八岐大蛇炮播到一分為八 → 氣圓烈斬前半（到氣圓斬飛出前）→ 敵人畫面：八岐的氣功彈由上往下、
#   氣圓斬由左往右，一起打到敵人身上爆炸。
#==============================================================================
module KAD_ENH
  SNAKE57_LABEL = 77
  SNAKE57_FINAL = [73, {:final => :kad57_snake_final, :host => 2163, :hydra => true}]
  SEQ57[SNAKE57_LABEL] = {
    :full => [[73, {:hydra => true, :cut => {2163 => 170}, :sid => 63}],
              [75, {:no31 => true, :cut => {2165 => 552}, :sid => 65}],
              SNAKE57_FINAL],
    :short => [SNAKE57_FINAL]
  }
  NEW57_ANIM_SID[67] = 63
  SNAKE57_FLY = 19            # 收尾：氣功彈與氣圓斬飛行格數（同雙龍炮第 2 個敵人起的 19 格）
  SNAKE57_DISC_END = 300      # 氣圓斬最後的左緣（圓斬中心停在敵人中心，與氣功彈同時命中）
end

class Scene_Db_Battle_Anime
  # 收尾：比照雙龍炮第 2 個敵人起的畫面（只看到敵人），氣功彈從上方落下，氣圓斬同時從左邊飛到敵人身上
  def kad57_snake_final
    f = @battle_anime_frame
    if f == 0
      Audio.se_play("Audio/SE/" + "Z1 ザー")
      Audio.se_play("Audio/SE/" + "Z3 エネルギー波")
      @tec_output_back = true
      @chr_cutin = true
      @chr_cutin_flag = true
      @chr_cutin_mirror_flag = true
      @tec_output_back_no = 1
      @output_anime_type = 0
      @chay = -120
      @enex = CENTER_ENEX
      @eney = STANDARD_ENEY
      @effect_anime_pattern = 0
      @effect_anime_frame = 0
    end
    if f >= 1 and f <= KAD_ENH::SNAKE57_FLY
      @effect_anime_pattern = 259 if f == 1
      pic = Cache.picture("Z3_戦闘_必殺技_気円斬")
      x = KAD_ENH::SNAKE57_DISC_END - (KAD_ENH::SNAKE57_FLY - f) * RAY_SPEED
      @back_window.contents.blt(x, 160, pic, Rect.new(0, 30 * 4, 126, 30))
    end
    if f > KAD_ENH::SNAKE57_FLY
      anime_pattern_fromat
      return @battle_anime_result + 1
    end
    output_battle_anime @output_anime_type, @output_anime_type_y, @btl_ani_cha_chg_no
    effect_pattern(@effect_anime_pattern, 354, 0) if @effect_anime_pattern != 0
    @battle_anime_result
  end
end

class Scene_Db_Battle_Anime
  # 串連演出的眼部特寫：組合技畫「該段出招成員」（撒旦頂替時畫撒旦）
  if (method_defined?(:output_cutin) or private_method_defined?(:output_cutin)) and !(method_defined?(:kad_enh_output_cutin_seq57) or private_method_defined?(:kad_enh_output_cutin_seq57))
  alias_method :kad_enh_output_cutin_seq57, :output_cutin
    def output_cutin(*args)
      sw = nil
      begin
        o = KAD_ENH.seq57_opt(self)
        if o != nil and o[:mem] != nil and @attackcourse == 0 and $partyc.is_a?(Array)
          mem = @btl_ani_scombo_cha
          c = (mem.is_a?(Array) ? mem[o[:mem]].to_i : 0)
          i = @chanum.to_i
          if c > 0 and $partyc[i] != nil and $partyc[i] != c
            sw = [i, $partyc[i]]
            $partyc[i] = c
          end
        end
      rescue StandardError
        sw = nil
      end
      begin
        kad_enh_output_cutin_seq57(*args)
      ensure
        $partyc[sw[0]] = sw[1] if sw != nil
      end
    end
  end
end

#==============================================================================
# ■ 第五十七次 追加第 1、2 項：魔空包圍彈（40）
#   改為全體攻擊（資料見 SCOPE57_ALL）；全體攻擊第 2 個敵人起只播「氣功彈包圍、攻擊、爆炸」（第 401 格起）。
#   悟飯（悟飯、悟飯(超)〔含超賽2〕、未來悟飯、未來悟飯(超)，各種大猿狀態）與特蘭克斯（含超賽）也學會；
#   悟飯、撒旦、特蘭克斯出這招時，發射氣功波改成左、右手輪流揮出（每發一顆換一隻手；兩發之間維持揮拳姿勢）。
#   發射次數：敵人 1 個發射 8 發；每多 1 個敵人就再重複發射 8 發（第 121～330 格重播）。
#==============================================================================
module KAD_ENH
  MAKU57_LABEL = 50
  MAKU57_PAT = 2140
  MAKU57_GOHAN = [5, 18, 25, 26, 17, 20]      # 新學會的角色（悟飯各型態＋特蘭克斯；大猿是同一角色的狀態）
  MAKU57_PUNCHERS = MAKU57_GOHAN + [SATAN]
  MAKU57_LOOP_FROM = 121
  MAKU57_LOOP_AT = 331
  # 原版發射氣功波的起始格（每發 15 格）
  MAKU57_SHOTS = [121, 136, 181, 196, 241, 256, 301, 316]
  MAKU57_SHOT_LEN = 15
  MAKU57_ROW_STAND = 0
  MAKU57_ROW_PUNCH = [1, 2]       # 悟飯、撒旦必殺技圖：第 1、2 列是左右揮拳
  MAKU57_ROW_PUNCH_ACTOR = {17 => [1, 11], 20 => [1, 11]}   # 特蘭克斯：第 2 列是揮劍，改用第 11 列（另一手往前推）
  MAKU57_GOHAN.each { |a| NEW57_GRANT[a] = ((NEW57_GRANT[a] || []) + [40]).uniq }
  MAKU57_GOHAN.each do |a|
    GRANT_SKILLS[a] = (GRANT_SKILLS[a] || []) + [40] unless (GRANT_SKILLS[a] || []).include?(40)
  end
  [0, 1, 2].each { |s| ALL56_PT[[MAKU57_LABEL, s]] = [2, 401, nil, 0] }

  # 這一格出招者是不是「悟飯／撒旦」演出魔空包圍彈
  def self.maku57_punch_actor(scene)
    return nil unless scene.instance_variable_get(:@attackcourse) == 0
    c = scene.instance_variable_get(:@btl_ani_cha_chg_no).to_i
    if c == 0
      i = scene.instance_variable_get(:@chanum).to_i
      c = ($partyc.is_a?(Array) ? $partyc[i].to_i : 0)
    end
    return nil unless MAKU57_PUNCHERS.include?(c)
    i = scene.instance_variable_get(:@chanum).to_i
    return nil if $cha_bigsize_on.is_a?(Array) and $cha_bigsize_on[i] == true
    c
  rescue StandardError
    nil
  end

  def self.maku57_row(f, actor = nil)
    rows = (MAKU57_ROW_PUNCH_ACTOR[actor.to_i] || MAKU57_ROW_PUNCH)
    # 每發換一隻手，兩發之間維持上一發的揮拳姿勢（使用者 11/09 指定：發射期間都是揮拳）
    last = nil
    MAKU57_SHOTS.each_with_index { |s, k| last = k if f >= s }
    # 第 90 格（原版改成發射架式）到第一發之前：先用另一隻手的揮拳，第一發時換手
    last == nil ? rows[1] : rows[last % 2]
  end

  # 這次全體攻擊還活著的敵人數（發射輪數）
  def self.maku57_rounds
    n = 0
    m = $battleenenum.to_i
    for i in 0...m
      n += 1 unless $enedeadchk.is_a?(Array) and $enedeadchk[i] == true
    end
    n < 1 ? 1 : n
  rescue StandardError
    1
  end
end

class Scene_Db_Battle_Anime
  if (method_defined?(:anime_pattern) or private_method_defined?(:anime_pattern)) and !(method_defined?(:kad_enh_anime_pattern_maku57) or private_method_defined?(:kad_enh_anime_pattern_maku57))
  alias_method :kad_enh_anime_pattern_maku57, :anime_pattern
    def anime_pattern(n, *args)
      @kad57_maku = nil
      if n == KAD_ENH::MAKU57_PAT and @battle_anime_frame == 401
        # 包圍段開始：氣功彈管理陣列恢復成原版第 0 格的初始狀態
        # （全體攻擊第 2 個敵人起從這一格開始播，沿用上一個敵人用過的陣列會越界）
        @genkitama_kanri_frame = []
        @genkityuushin_x = []
        @genkityuushin_y = []
        @genkitama_kanri_x = [0, 0, 0, 0, 0, 0, 0, 0]
        @genkitama_kanri_y = [0, 0, 0, 0, 0, 0, 0, 0]
      end
      if n == KAD_ENH::MAKU57_PAT and @attackcourse == 0 and @all_attack_count.to_i <= 1
        begin
          if @battle_anime_frame == 0
            @kad57_maku_loops = (@all_attack_flag == true ? KAD_ENH.maku57_rounds - 1 : 0)
          elsif @battle_anime_frame == KAD_ENH::MAKU57_LOOP_AT and @kad57_maku_loops.to_i > 0
            # 每多一個敵人，再發射一輪 8 發
            @kad57_maku_loops -= 1
            @battle_anime_frame = KAD_ENH::MAKU57_LOOP_FROM
          end
        rescue StandardError
          @kad57_maku_loops = 0
        end
      end
      if n == KAD_ENH::MAKU57_PAT and @battle_anime_frame >= 90 and @battle_anime_frame < 360
        begin
          pa = KAD_ENH.maku57_punch_actor(self)
          if pa != nil
            @kad57_maku = KAD_ENH.maku57_row(@battle_anime_frame, pa)
            battle_anime_change 0, @kad57_maku
          end
        rescue StandardError
          @kad57_maku = nil
        end
      end
      begin
        kad_enh_anime_pattern_maku57(n, *args)
      ensure
        @kad57_maku = nil
      end
    end
  end

  if (method_defined?(:battle_anime_change) or private_method_defined?(:battle_anime_change)) and !(method_defined?(:kad_enh_battle_anime_change_maku57) or private_method_defined?(:kad_enh_battle_anime_change_maku57))
  alias_method :kad_enh_battle_anime_change_maku57, :battle_anime_change
    def battle_anime_change(aord, n)
      n = @kad57_maku if aord == 0 and @kad57_maku != nil
      kad_enh_battle_anime_change_maku57(aord, n)
    end
  end
end

#==============================================================================
# ■ 第五十七次 追加：組合技「雙重／三重／四重魔空包圍彈」(902／903／904)
#   比克、悟飯、未來悟飯、特蘭克斯、撒旦（各型態）任 2／3／4 人都出魔空包圍彈即可發動。
#   借用魔空包圍彈（Z3 圖樣 2140）的流程：全員一起飛入，在畫面由上而下並排（依組合技成員順序），
#   同時發射氣功波（悟飯、撒旦、特蘭克斯左右手輪流）；最後每個敵人身邊圍繞的氣功彈放大為
#   1.5 倍（雙重）、2 倍（三重）、2.5 倍（四重），攻擊、爆炸。
#   全體攻擊第 2 個敵人起只播包圍、攻擊、爆炸（第 401 格起）。
#==============================================================================
module KAD_ENH
  MULTI57_MAKU = {912 => 1.5, 913 => 2.0, 914 => 2.5}     # 標籤 => 包圍氣功彈倍率
  # 各人與原位置的上下距離（由上而下）
  MULTI57_OFFS = {2 => [-44, 44], 3 => [-60, 0, 60], 4 => [-72, -24, 24, 72]}
  DUAL57_BALL = "ZG_戦闘_必殺技_魔空包囲弾"
  MULTI57_MAKU.each do |lab, sc|
    SEQ57[lab] = {
      :full => [[MAKU57_LABEL, {:mem => 0, :sid => 40, :dual => sc}]],
      :short => [[MAKU57_LABEL, {:mem => 0, :sid => 40, :dual => sc}]]
    }
    [0, 1, 2].each { |s| ALL56_PT[[lab, s]] = [2, 401, 0, 0] }
  end
  class << self
    attr_accessor :dual57_big     # 正在畫放大的包圍氣功彈（倍率）
  end

  def self.dual57_scale(scene)
    return nil unless scene.instance_variable_get(:@attackcourse) == 0
    o = seq57_opt(scene)
    o == nil ? nil : o[:dual]
  rescue StandardError
    nil
  end

  def self.dual57_members(scene)
    mem = scene.instance_variable_get(:@btl_ani_scombo_cha)
    return [] unless mem.is_a?(Array)
    mem.map { |v| v.to_i }
  end

  def self.dual57_offs(n)
    MULTI57_OFFS[n] || MULTI57_OFFS[2]
  end

  def self.dual57_ball(sc)
    pic = Cache.picture(DUAL57_BALL)
    key = (awk_pic_name(DUAL57_BALL) || DUAL57_BALL)
    d = (32 * sc).round
    grp53_scaled(key, pic, 0, 0, 32, 32, d, d)
  rescue StandardError
    nil
  end
end

class Scene_Db_Battle_Anime
  # 全員並排：第 1 位（主畫面角色）畫在自己的位置，其他人各自上下錯開
  if (method_defined?(:output_battle_anime) or private_method_defined?(:output_battle_anime)) and !(method_defined?(:kad_enh_output_battle_anime_dual57) or private_method_defined?(:kad_enh_output_battle_anime_dual57))
  alias_method :kad_enh_output_battle_anime_dual57, :output_battle_anime
    def output_battle_anime(n = 0, y = 0, cha_chg_no = 0)
      mem = nil
      begin
        if KAD_ENH.dual57_scale(self) != nil and @chay.to_i > -100 and @chax.to_i > -200
          mem = KAD_ENH.dual57_members(self)
          mem = nil if mem.size < 2
        end
      rescue StandardError
        mem = nil
      end
      return kad_enh_output_battle_anime_dual57(n, y, cha_chg_no) if mem == nil
      offs = KAD_ENH.dual57_offs(mem.size)
      @chay += offs[0]
      begin
        kad_enh_output_battle_anime_dual57(n, y, cha_chg_no)
      ensure
        @chay -= offs[0]
      end
      begin
        for i in 1...mem.size
          c = mem[i]
          next if c <= 0
          nm = set_battle_character_name(c, n)
          big = (KAD_ENH.big_form?(c) == true)
          row = @charect.y / (@charect.height.to_i > 96 ? 192 : 96)
          if @kad57_dual_fire == true
            # 發射時：悟飯、撒旦、特蘭克斯左右手輪流；大猿用大猿圖的揮拳列（第 1、2 列）
            row = KAD_ENH.maku57_row(@battle_anime_frame, (big ? 5 : c)) if big or KAD_ENH::MAKU57_PUNCHERS.include?(c)
          end
          if big
            # 大猿等巨大型態：圖是 96 格，放大 2 倍畫（位置同原版巨大角色：往左 96、往上 48）
            b = KAD_ENH.grp53_scaled(nm + "#dual57", Cache.picture(nm), 0, row * 96, 96, 96, 192, 192)
            @back_window.contents.blt(@chax - 96, @chay + offs[i].to_i - 48, b, Rect.new(0, 0, 192, 192)) if b != nil
          else
            pic = Cache.picture(nm)
            @back_window.contents.blt(@chax, @chay + offs[i].to_i, pic, Rect.new(0, row * 96, 96, 96))
          end
        end
      rescue StandardError => e
        KAD_ENH.log("多重魔空包圍彈畫面出錯：" + e.message.to_s) rescue nil
      end
    end
  end

  if (method_defined?(:anime_pattern) or private_method_defined?(:anime_pattern)) and !(method_defined?(:kad_enh_anime_pattern_dual57) or private_method_defined?(:kad_enh_anime_pattern_dual57))
  alias_method :kad_enh_anime_pattern_dual57, :anime_pattern
    def anime_pattern(n, *args)
      @kad57_dual_fire = nil
      sc = nil
      if n == KAD_ENH::MAKU57_PAT
        begin
          sc = KAD_ENH.dual57_scale(self)
        rescue StandardError
          sc = nil
        end
      end
      return kad_enh_anime_pattern_dual57(n, *args) if sc == nil
      f = @battle_anime_frame
      @kad57_dual_fire = true if f >= 90 and f < 360
      KAD_ENH.dual57_big = sc if f >= 401
      begin
        kad_enh_anime_pattern_dual57(n, *args)
      ensure
        KAD_ENH.dual57_big = nil
        @kad57_dual_fire = nil
      end
    end
  end

  # 發射的氣功彈：每人各發一顆（位置隨各人上下錯開）
  if (method_defined?(:effect_pattern) or private_method_defined?(:effect_pattern)) and !(method_defined?(:kad_enh_effect_pattern_dual57) or private_method_defined?(:kad_enh_effect_pattern_dual57))
  alias_method :kad_enh_effect_pattern_dual57, :effect_pattern
    def effect_pattern(n, ray_x = 0, ray_y = 0, *args)
      if n == 201 and @kad57_dual_fire == true
        mem = KAD_ENH.dual57_members(self)
        if mem.size >= 2
          offs = KAD_ENH.dual57_offs(mem.size)
          ef = @effect_anime_frame
          rf = @ray_anime_frame
          e2 = ef
          r2 = rf
          for i in 0...mem.size
            @effect_anime_frame = ef
            @ray_anime_frame = rf
            kad_enh_effect_pattern_dual57(n, ray_x, ray_y + offs[i].to_i, *args)
            e2 = @effect_anime_frame
            r2 = @ray_anime_frame
          end
          @effect_anime_frame = e2
          @ray_anime_frame = r2
          return
        end
      end
      kad_enh_effect_pattern_dual57(n, ray_x, ray_y, *args)
    end
  end
end

class Bitmap
  # 包圍敵人的氣功彈依倍率放大（中心不變；被地面切掉的高度也等比例）
  if (method_defined?(:blt) or private_method_defined?(:blt)) and !(method_defined?(:kad_enh_blt_dual57) or private_method_defined?(:kad_enh_blt_dual57))
  alias_method :kad_enh_blt_dual57, :blt
    def blt(x, y, src_bitmap, src_rect, opacity = 255)
      sc = KAD_ENH.dual57_big
      if sc != nil and src_rect.is_a?(Rect) and src_rect.x == 0 and src_rect.y == 0 and src_rect.width == 32 and src_rect.height <= 32
        begin
          if src_bitmap.equal?(Cache.picture(KAD_ENH::DUAL57_BALL))
            b = KAD_ENH.dual57_ball(sc)
            if b != nil
              d = b.width
              h = (src_rect.height * sc).round
              h = d if h > d
              return kad_enh_blt_dual57(x + 16 - d / 2, y + 16 - d / 2, b, Rect.new(0, 0, d, h), opacity)
            end
          end
        rescue StandardError
        end
      end
      kad_enh_blt_dual57(x, y, src_bitmap, src_rect, opacity)
    end
  end
end

#==============================================================================
# ■ 第五十七次 第 10 項＋追加第 5 項：比克「全功率魔貫光殺炮」(41) 演出
#   飛入、集氣、激烈光彈集氣的特殊大圖（不發射激烈光彈）→ 轉為魔貫光殺炮的演出（不重播飛入）→
#   最後發射出去的魔貫光殺炮放大為 3 倍（追加第 5 項，取代第 10 項的 1.75 倍）。
#   比克覺醒（含覺醒．巨大化）時魔貫光殺炮沿用既有的覺醒橘色圖。
#   全體攻擊第 2 個敵人起只播「魔貫光殺炮飛向敵人＋爆炸」。
#==============================================================================
module KAD_ENH
  FPMK57_LABEL = 51
  FPMK57_SCALE = 3
  FPMK57_BEAM = "Z3_戦闘_必殺技_魔貫光殺砲"
  SEQ57[FPMK57_LABEL] = {
    :full => [[49, {:cut => {2139 => 251}, :sid => 39}],
              [46, {:no31 => true, :no32 => true, :big255 => FPMK57_SCALE, :sid => 36}]],
    :short => [[46, {:skipfly => true, :from => {2136 => 261}, :big255 => FPMK57_SCALE, :sid => 36}]]
  }

  def self.fpmk57_beam(sc)
    pic = Cache.picture(FPMK57_BEAM)
    key = (awk_pic_name(FPMK57_BEAM) || FPMK57_BEAM)    # 覺醒（橘色）與一般分開快取
    grp53_scaled(key, pic, 0, 0, 400, 64, 400 * sc, 64 * sc)
  rescue StandardError
    nil
  end
end

class Scene_Db_Battle_Anime
  if (method_defined?(:effect_pattern) or private_method_defined?(:effect_pattern)) and !(method_defined?(:kad_enh_effect_pattern_fpmk57) or private_method_defined?(:kad_enh_effect_pattern_fpmk57))
  alias_method :kad_enh_effect_pattern_fpmk57, :effect_pattern
    def effect_pattern(n, ray_x = 0, ray_y = 0, *args)
      if n == 255 and @attackcourse == 0
        begin
          o = KAD_ENH.seq57_opt(self)
          sc = (o != nil ? o[:big255] : nil)
          if sc != nil
            b = KAD_ENH.fpmk57_beam(sc)
            if b != nil
              # 光束前端位置、上下中心與原版相同
              tip = -400 + @effect_anime_frame * RAY_SPEED + 400
              @back_window.contents.blt(tip - 400 * sc, ray_y + 32 - 32 * sc, b, Rect.new(0, 0, 400 * sc, 64 * sc))
              @ray_anime_frame += 1
              @effect_anime_frame += 1
              return
            end
          end
        rescue StandardError
        end
      end
      kad_enh_effect_pattern_fpmk57(n, ray_x, ray_y, *args)
    end
  end
end

#==============================================================================
# ■ 第五十七次：共用收尾「多種氣功一起飛向敵人爆炸」
#   畫面同雙龍炮第 2 個敵人起（只看到敵人），各種氣功在第 :n 格同時打到敵人身上，接著借用的招式爆炸。
#   :parts 可用 :makou（爆裂魔光炮綠色大氣功波）、:sokin（一般操氣彈）、:hydra（八岐 1.5 倍氣功彈由上落下）、:disc（氣圓斬由左飛入）、
#          :soki（超級操氣彈由左飛入）、:beam（氣功波由左飛入）
#   各物件的終點與原版各自的命中段終點相同（操氣彈、氣功波）或對準敵人中心（氣功彈、氣圓斬）。
#==============================================================================
module KAD_ENH
  MULTI57_END = {:hydra_y => 140, :disc_x => 300, :soki_x => 236, :beam_x => 172, :beam_y => 56, :geki_x => -320, :geki_y => 50, :dodon_x => -22, :dodon_y => 60, :makou_x => -52, :makou_y => 86, :sokin_x => 220, :sokin_y => 120}
  MULTI57_FLASH = Color.new(255, 255, 255, 260) rescue nil
end

class Scene_Db_Battle_Anime
  def kad57_multi_final
    o = KAD_ENH.seq57_opt(self) || {}
    nn = (o[:n] || 19).to_i
    parts = (o[:parts] || [])
    f = @battle_anime_frame
    if f == 0
      Audio.se_play("Audio/SE/" + "Z1 エネルギー波")
      if o[:psy]
        # 超能力／念力的敵人畫面：左右兩側藍色線條（同超能力第 119 格起）
        @tec_output_back = true
        @tec_output_back_no = 1
        @chr_cutin = false
        @chr_cutin_flag = false
      elsif o[:mental]
        # 精神攻擊的敵人畫面（衝擊波線條、餃子在敵人身旁；第六十一次）
        @tec_output_back = false
        @chr_cutin = false
        @chr_cutin_flag = false
        @tec_output_back_no = 0
      elsif o[:flash]
        # 氣功炮的閃光畫面（同新氣功炮第 330 格起）
        Audio.se_play("Audio/SE/" + "Z1 ザー")
        @tec_output_back = false
        @chr_cutin = false
        @chr_cutin_flag = false
        @tec_output_back_no = 0
      else
        @tec_output_back = true
        @chr_cutin = true
        @chr_cutin_flag = true
        @chr_cutin_mirror_flag = true
        @tec_output_back_no = 1
      end
      @output_anime_type = 0
      @chay = -120
      @enex = CENTER_ENEX
      @eney = STANDARD_ENEY
      @effect_anime_pattern = 0
      @effect_anime_frame = 0
      @ray_color = 0
    end
    if o[:boom] and f > nn
      # 先在敵人身上爆炸一次（同縱向爆炸傷害的爆炸，不扣血），接著下一段
      if f == nn + 1
        Audio.se_play("Audio/SE/" + "Z3 光線系ヒット")
        @effect_anime_pattern = 101
        @effect_anime_frame = 0
        battle_anime_change 1, 17
      end
      if f <= nn + 35
        output_battle_anime @output_anime_type, @output_anime_type_y, @btl_ani_cha_chg_no
        effect_pattern(101, 0, 0)
        return @battle_anime_result
      end
      battle_anime_change 1, 0
      @effect_anime_pattern = 0
      @effect_anime_frame = 0
    end
    if f > nn
      anime_pattern_fromat
      return @battle_anime_result + 1
    end
    back_anime_pattern 1 if o[:back1] or o[:mental]   # 氣功炮的上下線條／精神攻擊的衝擊波線條
    kad61_draw_mental if o[:mental] and f >= 1
    if o[:shake] and f >= 1
      # 敵人身體振動（原版連打時的左右晃動幅度）
      @gx = ((f % 4) < 2 ? 4 : -4)
    end
    if o[:flash]
      back_anime_pattern 9
      if f % 40 >= 30 and f % 40 <= 33 and !KAD_ENH::MULTI57_FLASH.nil?
        @back_window.contents.fill_rect(0, 0, 640, FLASH_Y_SIZE_CUTIN_ON, KAD_ENH::MULTI57_FLASH)
      end
    end
    if f >= 1
      left = nn - f
      e = KAD_ENH::MULTI57_END
      top = $btl_top_file_name.to_s
      top = "Z3_" if top == ""
      if parts.include?(:beam)
        # 氣功波稍微往上，與操氣彈上下錯開、兩個都看得到
        pic = Cache.picture(top + "戦闘_必殺技_エネルギー弾4")
        @back_window.contents.blt(e[:beam_x] - left * RAY_SPEED, e[:beam_y], pic, Rect.new(0, 0, 190, 126))
      end
      if parts.include?(:geki)
        # 激烈光彈（比克的綠色半圓氣功波；覺醒時沿用既有的橘色圖）
        pic = Cache.picture(top + "戦闘_必殺技_エネルギー波_半円(緑)")
        @back_window.contents.blt(e[:geki_x] - left * RAY_SPEED, e[:geki_y], pic, Rect.new(0, 128, 700, 128))
      end
      if parts.include?(:dodon)
        # 全力洞洞波（同洞洞波命中段的氣功波）
        pic = Cache.picture(top + "戦闘_必殺技_エネルギー波_中")
        @back_window.contents.blt(e[:dodon_x] - left * RAY_SPEED, e[:dodon_y], pic, Rect.new(0, 0, 400, 80))
      end
      if parts.include?(:makou)
        # 爆裂魔光炮（綠色大氣功波；同魔．狼．鶴原本收尾的上方氣功波）
        pic = Cache.picture("Z3_戦闘_必殺技_エネルギー波_大(緑)")
        @back_window.contents.blt(e[:makou_x] - left * RAY_SPEED, e[:makou_y], pic, Rect.new(0, 0, 400, 92))
      end
      if parts.include?(:sokin)
        # 操氣彈（一般；同魔．狼．鶴原本收尾的中間操氣彈）
        pic = Cache.picture("Z3_戦闘_必殺技_繰気弾")
        @back_window.contents.blt(e[:sokin_x] - left * RAY_SPEED, e[:sokin_y], pic, Rect.new(256, 0, 128, 128))
      end
      if parts.include?(:soki)
        pic = Cache.picture(top + "戦闘_必殺技_繰気弾")
        @back_window.contents.blt(e[:soki_x] - left * RAY_SPEED, 114, pic, Rect.new(4 * 128, 0, 128, 128))
      end
      if parts.include?(:disc)
        pic = Cache.picture("Z3_戦闘_必殺技_気円斬")
        @back_window.contents.blt(e[:disc_x] - left * RAY_SPEED, 160, pic, Rect.new(0, 30 * 4, 126, 30))
      end
      if parts.include?(:hydra)
        b = KAD_ENH.hydra57_ball
        if b != nil
          d = b.width
          @back_window.contents.blt(354 + 16 - d / 2, e[:hydra_y] - left * RAY_SPEED / 2 + 16 - d / 2, b, Rect.new(0, 0, d, d))
        end
      end
    end
    output_battle_anime @output_anime_type, @output_anime_type_y, @btl_ani_cha_chg_no
    @gx = 0
    if o[:yon] and f >= 1
      # 四身拳：四個天津飯飛到敵人身前（同四身拳第 351 格起）
      @effect_anime_pattern = 223 if f == 1
      effect_pattern(223, CENTER_CHAX, STANDARD_CHAY)
    end
    @battle_anime_result
  end
end

#==============================================================================
# ■ 第五十七次：飲茶「狂狼破軍彈」(76)
#   超級操氣彈：飛入、集氣、特殊大圖、把操氣彈射出（到敵人畫面之前）→
#   新狼牙風風拳：衝上去連打、把敵人擊飛、特殊大圖集氣、發射氣功波（到敵人畫面之前，不重播飛入）→
#   收尾：操氣彈和氣功波一起飛向敵人身上爆炸。全體攻擊第 2 個敵人起只播收尾。
#==============================================================================
module KAD_ENH
  KYORO57_LABEL = 86
  KYORO57_FINAL = [85, {:final => :kad57_multi_final, :host => 2175, :parts => [:soki, :beam], :n => 27}]
  SEQ57[KYORO57_LABEL] = {
    :full => [[84, {:cut => {2174 => 460}, :sid => 74}],
              [85, {:no31 => true, :cut => {2175 => 560}, :sid => 75}],
              KYORO57_FINAL],
    # 全體攻擊第 2 個敵人起：新狼牙風風拳對每個敵人各衝上去連打一次（到把敵人擊飛），
    # 接著操氣彈與氣功波一起飛向敵人爆炸（使用者 11/09 指定；操氣彈只在第 1 個敵人時發招）
    :short => [[85, {:skipfly => true, :from => {2175 => 71}, :cut => {2175 => 380},
                     :ivars => {:@chax => 266, :@chay => -200, :@output_anime_type => 1, :@ray_color => 0}, :sid => 75}],
               KYORO57_FINAL]
  }
  NEW57_ANIM_SID[76] = 74

#==============================================================================
# ■ 第五十七次：組合技「八岐殺破狼」(901) ＝ 克林．八岐蛇斬波＋飲茶．狂狼破軍彈
#   飲茶超級操氣彈（到特殊大圖、射出）→ 克林八岐大蛇炮（到一分為八）→
#   飲茶新狼牙風風拳（到發射氣功波）→ 克林氣圓烈斬（到氣圓斬飛出前）→
#   收尾：八岐氣功彈、操氣彈、氣功波、氣圓斬一起打到敵人身上爆炸。全體攻擊第 2 個敵人起只播收尾。
#==============================================================================
  HAKARO57_LABEL = 911
  HAKARO57_FINAL = [73, {:final => :kad57_multi_final, :host => 2163, :parts => [:soki, :beam, :disc, :hydra], :n => 27, :mem => 0}]
  SEQ57[HAKARO57_LABEL] = {
    :full => [[84, {:mem => 1, :cut => {2174 => 460}, :sid => 74}],
              [73, {:mem => 0, :hydra => true, :cut => {2163 => 170}, :sid => 63}],
              [85, {:mem => 1, :no31 => true, :cut => {2175 => 560}, :sid => 75}],
              [75, {:mem => 0, :no31 => true, :cut => {2165 => 552}, :sid => 65}],
              HAKARO57_FINAL],
    # 全體攻擊第 2 個敵人起：飲茶的新狼牙風風拳對每個敵人各打一次，接著全部氣功一起爆炸（使用者 11/09 指定）
    :short => [[85, {:mem => 1, :skipfly => true, :from => {2175 => 71}, :cut => {2175 => 380},
                     :ivars => {:@chax => 266, :@chay => -200, :@output_anime_type => 1, :@ray_color => 0}, :sid => 75}],
               HAKARO57_FINAL]
  }
end

#==============================================================================
# ■ 第五十七次 第 4 項：組合技「超激魔．狼．鶴！！！」(890) ＝ 比克．激烈光彈＋飲茶．超級操氣彈＋天津飯．新氣功炮
#   比克飛入、集氣、特殊大圖 → 飲茶飛入、集氣、特殊大圖 → 天津飯集氣、發動新氣功炮（敵人進入氣功炮閃光畫面）→
#   比克射出氣功波 → 飲茶射出超級操氣彈 → 閃光畫面中所有氣功一起飛向敵人、一起爆炸。
#   全體攻擊第 2 個敵人起只播收尾。
#==============================================================================
module KAD_ENH
  MLT57_LABEL = 900
  MLT57_FINAL = [95, {:final => :kad57_multi_final, :host => 2185, :parts => [:geki, :soki], :n => 27, :flash => true, :mem => 2}]
  SEQ57[MLT57_LABEL] = {
    :full => [[49, {:mem => 0, :cut => {2139 => 251}, :sid => 39}],
              [84, {:mem => 1, :cut => {2174 => 354}, :sid => 74}],
              [95, {:mem => 2, :cut => {2185 => 400}, :sid => 85}],
              [49, {:mem => 0, :no31 => true, :no32 => true, :from => {2139 => 251}, :cut => {2139 => 289}, :ivars => {:@ray_color => 1}, :sid => 39}],
              [84, {:mem => 1, :no31 => true, :no32 => true, :from => {2174 => 354}, :cut => {2174 => 460}, :ivars => {:@ray_color => 0}, :sid => 74}],
              MLT57_FINAL],
    :short => [MLT57_FINAL]
  }
end

#==============================================================================
# ■ 第五十七次 第 5 項：餃子＋天津飯的新組合技（891～898，全部必中＋束縛、全體攻擊）
#   超能力系：餃子超能力正面集氣 → 天津飯出招 → 收尾。
#   精神攻擊系：餃子飛到敵人身後 → 天津飯出招（原招本身的敵人畫面＋爆炸）；第 2 個敵人起兩段都只播敵人畫面。
#   念力系：餃子念力到特殊大圖 → 天津飯出招到特殊大圖（或閃光畫面前）→ 收尾。
#==============================================================================
module KAD_ENH
  CT57_PSY = [102, {:mem => 0, :cut => {2192 => 119}, :sid => 92}]          # 超能力：正面集氣
  CT57_KIN = [104, {:mem => 0, :cut => {2194 => 221}, :sid => 94}]          # 念力：到特殊大圖
  CT57_ATK = [103, {:mem => 0, :cut => {193 => 134}, :sid => 93}]           # 精神攻擊：飛到敵人身後
  CT57_ATK_S = [103, {:mem => 0, :skipfly => true, :from => {193 => 72}, :cut => {193 => 134}, :sid => 93}]
  # 收尾
  def self.ct57_final(host, pat, opts)
    [host, {:final => :kad57_multi_final, :host => pat, :mem => 1}.merge(opts)]
  end
  CT57 = {
    # (2) 超能力四身拳：超能力震動畫面中，四身拳飛到敵人身前擊中爆炸
    901 => [[CT57_PSY, [92, {:mem => 1, :cut => {2182 => 341}, :sid => 82}]],
            ct57_final(92, 2182, {:psy => true, :shake => true, :yon => true, :n => 31})],
    # (3) 超能力四身氣功炮：超能力震動＋氣功炮閃光畫面中爆炸
    902 => [[CT57_PSY, [94, {:mem => 1, :cut => {2184 => 490}, :sid => 84}]],
            ct57_final(94, 2184, {:flash => true, :shake => true, :n => 50})],
    # (7) 念力氣功炮：念力的藍色線條＋氣功炮上下線條中振動、爆炸
    906 => [[CT57_KIN, [93, {:mem => 1, :cut => {2183 => 230}, :sid => 83}]],
            ct57_final(93, 2183, {:psy => true, :back1 => true, :shake => true, :n => 50})],
    # (8) 念力四身氣功炮：四身拳氣功炮閃光畫面中振動、爆炸
    907 => [[CT57_KIN, [94, {:mem => 1, :cut => {2184 => 490}, :sid => 84}]],
            ct57_final(94, 2184, {:flash => true, :shake => true, :n => 50})],
    # (9) 新．念力氣功炮：新氣功炮閃光畫面中振動、爆炸
    908 => [[CT57_KIN, [95, {:mem => 1, :cut => {2185 => 330}, :sid => 85}]],
            ct57_final(95, 2185, {:flash => true, :shake => true, :n => 50})]
  }
  CT57.each do |lab, v|
    SEQ57[lab] = {:full => v[0] + [v[1]], :short => [v[1]]}
  end
  # (4)(5)(6) 精神攻擊系：天津飯原招的敵人畫面與爆炸照原版
  SEQ57[903] = {:full => [CT57_ATK, [93, {:mem => 1, :sid => 83}]],
                :short => [CT57_ATK_S, [93, {:mem => 1, :skipfly => true, :from => {2183 => 230}, :sid => 83}]]}
  SEQ57[904] = {:full => [CT57_ATK, [94, {:mem => 1, :sid => 84}]],
                :short => [CT57_ATK_S, [94, {:mem => 1, :skipfly => true, :from => {2184 => 490}, :sid => 84}]]}
  SEQ57[905] = {:full => [CT57_ATK, [95, {:mem => 1, :sid => 85}]],
                :short => [CT57_ATK_S, [95, {:mem => 1, :skipfly => true, :from => {2185 => 330}, :sid => 85}]]}
end

#==============================================================================
# ■ 第五十七次 第 6 項：飲茶＋天津飯（＋餃子）的新組合技
#   (1) 狼鶴爆擊破 (899)：新狼牙風風拳到把敵人擊飛 → 天津飯四身拳氣功炮到特殊大圖 →
#       飲茶發射氣功波 → 敵人在氣功炮閃光畫面中被氣功波擊中，一起爆炸。
#   (2) 必殺．狂狼雙鶴擊 (900)：狼牙風風拳到把敵人擊飛 → 飲茶超級操氣彈特殊大圖 → 餃子全力洞洞波飛入、集氣 →
#       天津飯新氣功炮到特殊大圖 → 餃子全力洞洞波特殊大圖 → 氣功炮閃光畫面中全力洞洞波與超級操氣彈一起爆炸。
#   全體攻擊第 2 個敵人起：新狼牙風風拳對每個敵人各打一次，再播收尾。
#==============================================================================
module KAD_ENH
  RYO57_A_FINAL = [94, {:final => :kad57_multi_final, :host => 2184, :mem => 1, :flash => true, :parts => [:beam], :n => 27}]
  SEQ57[909] = {
    :full => [[85, {:mem => 0, :cut => {2175 => 380}, :sid => 75}],
              [94, {:mem => 1, :cut => {2184 => 490}, :sid => 84}],
              [85, {:mem => 0, :no31 => true, :no32 => true, :from => {2175 => 510}, :cut => {2175 => 560},
                    :ivars => {:@ray_color => 0, :@output_anime_type => 1}, :sid => 75}],
              RYO57_A_FINAL],
    # 全體攻擊第 2 個敵人起：飲茶的新狼牙風風拳對每個敵人各打一次，再播收尾（使用者 11/09 11:59 指定）
    :short => [[85, {:mem => 0, :skipfly => true, :from => {2175 => 71}, :cut => {2175 => 380},
                     :ivars => {:@chax => 266, :@chay => -200, :@output_anime_type => 1, :@ray_color => 0}, :sid => 75}],
               RYO57_A_FINAL]
  }
  RYO57_B_FINAL = [95, {:final => :kad57_multi_final, :host => 2185, :mem => 1, :flash => true, :parts => [:dodon, :soki], :n => 27}]
  SEQ57[910] = {
    :full => [[85, {:mem => 0, :cut => {2175 => 380}, :sid => 75}],
              [84, {:mem => 0, :no31 => true, :no32 => true, :from => {2174 => 129}, :cut => {2174 => 354},
                    :ivars => {:@ray_color => 0, :@output_anime_type => 1}, :sid => 74}],
              [105, {:mem => 2, :cut => {2195 => 200}, :sid => 95}],
              [95, {:mem => 1, :cut => {2185 => 250}, :sid => 85}],
              [105, {:mem => 2, :no31 => true, :no32 => true, :from => {2195 => 200}, :cut => {2195 => 311},
                     :ivars => {:@ray_color => 0, :@output_anime_type => 1}, :sid => 95}],
              RYO57_B_FINAL],
    # 全體攻擊第 2 個敵人起：飲茶的新狼牙風風拳對每個敵人各打一次，再播收尾（使用者 11/09 11:59 指定）
    :short => [[85, {:mem => 0, :skipfly => true, :from => {2175 => 71}, :cut => {2175 => 380},
                     :ivars => {:@chax => 266, :@chay => -200, :@output_anime_type => 1, :@ray_color => 0}, :sid => 75}],
               RYO57_B_FINAL]
  }
end

#==============================================================================
# ■ 第五十七次 第 8 項 (4)：克林「表現地球最強給老婆看！」(68)
#   八岐蛇斬波前半（到氣功彈、氣圓斬飛向敵人之前）→ 悟空版超級龜派氣功（特寫大圖換成克林發射龜派氣功的姿勢，放大 2 倍）
#   → 八岐氣功彈與氣圓斬先一起在敵人身上爆炸一次 → 超級龜派氣功飛過去再炸飛第二次。
#   全體攻擊第 2 個敵人起：先爆炸一次 → 龜派氣功飛過去再炸第二次。撒旦使用時特寫用撒旦的超級龜派氣功圖。
#==============================================================================
module KAD_ENH
  WIFE57_LABEL = 78
  WIFE57_ROW = 9                                   # 克林必殺技圖第 9 列：雙手往前發射龜派氣功
  WIFE57_GOKU = ["Z3_必殺技_超カメハメ波(悟空)", "Z3_必殺技_超カメハメ波(悟空_ボロボロ)",
                 "Z3_必殺技_超カメハメ波(悟空_さらにボロボロ)", "Z3_必殺技_超カメハメ波(悟空_バトルスーツ)"]
  WIFE57_BOOM = [73, {:final => :kad57_multi_final, :host => 2163, :parts => [:hydra, :disc], :n => 19, :boom => true}]
  WIFE57_KAME = [36, {:skipfly => true, :from => {1126 => 211}, :sid => 26}]
  SEQ57[WIFE57_LABEL] = {
    :full => [[73, {:hydra => true, :cut => {2163 => 170}, :sid => 63}],
              [75, {:no31 => true, :cut => {2165 => 552}, :sid => 65}],
              [36, {:no31 => true, :cut => {1126 => 211}, :krkame => true, :sid => 26}],
              WIFE57_BOOM, WIFE57_KAME],
    :short => [WIFE57_BOOM, WIFE57_KAME]
  }
  NEW57_ANIM_SID[68] = 63
  class << self
    attr_accessor :wife57_on
  end

  def self.wife57_pic
    pic = Cache.picture("Z3_戦闘_必殺技_クリリン")
    grp53_scaled("Z3_戦闘_必殺技_クリリン#wife57", pic, 0, WIFE57_ROW * 96, 96, 96, 192, 192)
  rescue StandardError
    nil
  end
end

class Scene_Db_Battle_Anime
  if (method_defined?(:anime_pattern) or private_method_defined?(:anime_pattern)) and !(method_defined?(:kad_enh_anime_pattern_wife57) or private_method_defined?(:kad_enh_anime_pattern_wife57))
  alias_method :kad_enh_anime_pattern_wife57, :anime_pattern
    def anime_pattern(n, *args)
      on = false
      if n == 1126 and @attackcourse == 0
        begin
          o = KAD_ENH.seq57_opt(self)
          if o != nil and o[:krkame]
            c = $partyc[@chanum.to_i].to_i
            c = @btl_ani_cha_chg_no.to_i if @btl_ani_cha_chg_no.to_i > 0
            on = (c != KAD_ENH::SATAN)
          end
        rescue StandardError
          on = false
        end
      end
      return kad_enh_anime_pattern_wife57(n, *args) unless on
      KAD_ENH.wife57_on = true
      begin
        kad_enh_anime_pattern_wife57(n, *args)
      ensure
        KAD_ENH.wife57_on = nil
      end
    end
  end
end

class Bitmap
  # 悟空的超級龜派氣功特寫（104×180）→ 克林發射龜派氣功的姿勢放大 2 倍（腳底與左右中心對齊原圖）
  if (method_defined?(:blt) or private_method_defined?(:blt)) and !(method_defined?(:kad_enh_blt_wife57) or private_method_defined?(:kad_enh_blt_wife57))
  alias_method :kad_enh_blt_wife57, :blt
    def blt(x, y, src_bitmap, src_rect, opacity = 255)
      if KAD_ENH.wife57_on == true and src_rect.is_a?(Rect) and src_rect.width == 104 and src_rect.height == 180
        begin
          if KAD_ENH::WIFE57_GOKU.any? { |nm| src_bitmap.equal?(Cache.picture(nm)) }
            b = KAD_ENH.wife57_pic
            return kad_enh_blt_wife57(x + 52 - 96, y + 180 - 192, b, Rect.new(0, 0, 192, 192), opacity) if b != nil
          end
        rescue StandardError
        end
      end
      kad_enh_blt_wife57(x, y, src_bitmap, src_rect, opacity)
    end
  end
end

#==============================================================================
# ■ 第五十七次 第 9 項：悟空「40倍界王拳」(28)、「50倍界王拳」(30)
#   40 倍：前半＝Z1 元氣彈的集氣（Z1 圖樣 118，到發射前）；50 倍：前半＝Z1 琪琪超級氣功爆彈的集氣（Z1 圖樣 204，到發射前）；
#   後半＝組合技「超級賽亞人孫悟空」飛向敵人那一段（圖樣 1906 第 661 格起，含命中與傷害）。
#   集氣段：背景與氣的特效用 Z1 的圖；人物用悟空當下的型態（使用者 11/09 決定）：
#     40 倍＝舉起雙手（一般型態必殺技圖第 5 列；超賽改用「元氣玉吸收」圖第 1 列）
#     50 倍＝正面集氣（超賽用「元氣玉吸收」圖第 4 列；一般型態沒有正面集氣圖，改用舉起雙手第 5 列）
#   飛向敵人段沿用原版界王拳圖（超賽自動換超悟空圖；撒旦、大猿沿用既有替換）。全體攻擊第 2 個敵人起只播飛向敵人段。
#==============================================================================
module KAD_ENH
  KK57_FLY = [816, {:skipfly => true, :from => {1906 => 661}, :sid => 6}]
  SEQ57[38] = {:full => [[28, {:series => 0, :cut => {118 => 311}, :z1back => true, :pose => :armsup, :sid => 18}], KK57_FLY],
               :short => [KK57_FLY]}
  SEQ57[40] = {:full => [[114, {:series => 0, :cut => {204 => 161}, :z1back => true, :pose => :front, :sid => 18}], KK57_FLY],
               :short => [KK57_FLY]}
  NEW57_ANIM_SID[28] = 18
  NEW57_ANIM_SID[30] = 18
  KK57_ROW = {:armsup => [5, 1], :front => [5, 4]}    # [一般型態的列, 超賽元氣玉吸收圖的列]
  KK57_ABSORB = ["元気玉吸収", "_元気玉吸収"]
  KK57_APE_ROW = 8       # 大猿必殺技圖：正面站姿
  KK57_SATAN_ROW = 0     # 撒旦必殺技圖：正面站姿

  # 集氣段的人物圖：回傳 [圖名, 列]；不改時回傳 nil
  def self.kk57_pose(scene, name)
    o = seq57_opt(scene)
    return nil if o == nil or o[:pose] == nil or !name.is_a?(String)
    i = scene.instance_variable_get(:@chanum).to_i
    c = scene.instance_variable_get(:@btl_ani_cha_chg_no).to_i
    c = $partyc[i].to_i if c == 0 and $partyc.is_a?(Array)
    sat = (c == SATAN or name =~ /サタン|撒旦/)
    if ($cha_bigsize_on.is_a?(Array) and $cha_bigsize_on[i] == true) or big_form?(c) == true or name =~ /大猿/
      # 大猿等巨大型態：用正面站姿放大 2 倍（大猿必殺技圖第 8 列；巨大撒旦用第 0 列）。
      # 大猿沒有舉雙手、正面集氣的圖；第 0 列是背對畫面的姿勢，不用（使用者 11/09 指出）
      return [name, (sat ? KK57_SATAN_ROW : KK57_APE_ROW), true]
    end
    # 撒旦：一律用必殺技圖的正面站姿（使用者 11/09 指定）
    return [name, KK57_SATAN_ROW, false, true] if sat
    return nil unless name =~ /戦闘_必殺技_ゴクウ/
    # 播 Z1 演出時取到的是 Z1 的圖名；人物要用目前章節（當下型態）的圖
    top = $btl_top_file_name.to_s
    if name =~ /\A(Z1|Z2)_/ and top != "" and top != $1 + "_"
      alt = name.sub(/\A(Z1|Z2)_/, top)
      name = alt if satan_pic_ok?(alt)
    end
    rows = KK57_ROW[o[:pose]]
    if name =~ /ゴクウ\(超/
      KK57_ABSORB.each do |suf|
        nm = name + suf
        return [nm, rows[1]] if satan_pic_ok?(nm)
      end
      return [name, rows[0]]
    end
    [name, rows[0]]
  rescue StandardError
    nil
  end

  class << self
    alias_method :kad_enh_anim_progress57k, :anim_progress unless method_defined?(:kad_enh_anim_progress57k)
    def anim_progress(p, label)
      begin
        o = seq57_opt(cur_scene)
        return o[:series] if o != nil and o[:series] != nil and ANIM_LABELS[o[:series]][label]
      rescue StandardError
      end
      kad_enh_anim_progress57k(p, label)
    end
  end
end

class Scene_Db_Battle_Anime
  # 集氣段的背景、氣的特效：用 Z1 的圖
  if (method_defined?(:back_anime_pattern) or private_method_defined?(:back_anime_pattern)) and !(method_defined?(:kad_enh_back_anime_pattern_kk57) or private_method_defined?(:kad_enh_back_anime_pattern_kk57))
  alias_method :kad_enh_back_anime_pattern_kk57, :back_anime_pattern
    def back_anime_pattern(*args)
      o = nil
      begin
        o = KAD_ENH.seq57_opt(self)
      rescue StandardError
        o = nil
      end
      return kad_enh_back_anime_pattern_kk57(*args) unless o != nil and o[:z1back]
      sv = $btl_top_file_name
      $btl_top_file_name = "Z1_"
      begin
        kad_enh_back_anime_pattern_kk57(*args)
      ensure
        $btl_top_file_name = sv
      end
    end
  end

  # 集氣段的悟空：依當下型態換成舉雙手／正面集氣的圖與列
  if (method_defined?(:output_battle_anime) or private_method_defined?(:output_battle_anime)) and !(method_defined?(:kad_enh_output_battle_anime_kk57) or private_method_defined?(:kad_enh_output_battle_anime_kk57))
  alias_method :kad_enh_output_battle_anime_kk57, :output_battle_anime
    def output_battle_anime(n = 0, y = 0, cha_chg_no = 0)
      pz = nil
      orig = nil
      if n == 1 and @attackcourse == 0 and @chay.to_i > -100
        begin
          c = (cha_chg_no.to_i == 0 ? $partyc[@chanum.to_i] : cha_chg_no)
          nm = set_battle_character_name(c, 1)
          pz = KAD_ENH.kk57_pose(self, nm)
          orig = Cache.picture(nm) if pz != nil
        rescue StandardError
          pz = nil
        end
      end
      return kad_enh_output_battle_anime_kk57(n, y, cha_chg_no) if pz == nil
      # 原本那一格的人物不畫，改在同位置（移動後）畫換過的圖
      KAD_ENH.kk57_hide = orig
      begin
        kad_enh_output_battle_anime_kk57(n, y, cha_chg_no)
      ensure
        KAD_ENH.kk57_hide = nil
      end
      begin
        if pz[2] == true
          b = KAD_ENH.grp53_scaled(pz[0] + "#kk57", Cache.picture(pz[0]), 0, pz[1] * 96, 96, 96, 192, 192)
          @back_window.contents.blt(@chax - 96, @chay - 48, b, Rect.new(0, 0, 192, 192)) if b != nil
        else
          # 播 Z1 演出時快取會把人物圖換成 Z1 版（列號對 Z1）；這裡要的是目前章節的圖，直接讀檔
          pic = (pz[3] == true ? nil : KAD_ENH.pose57_raw_pic(pz[0]))
          pic = Cache.picture(pz[0]) if pic == nil
          @back_window.contents.blt(@chax, @chay, pic, Rect.new(0, pz[1] * 96, 96, 96))
        end
      rescue StandardError
      end
    end
  end
end

class Bitmap
  # 集氣段：原本那一格悟空的圖不畫（由上面換過的圖取代）
  if (method_defined?(:blt) or private_method_defined?(:blt)) and !(method_defined?(:kad_enh_blt_kk57) or private_method_defined?(:kad_enh_blt_kk57))
  alias_method :kad_enh_blt_kk57, :blt
    def blt(x, y, src_bitmap, src_rect, opacity = 255)
      if KAD_ENH.kk57_hide != nil and src_bitmap.equal?(KAD_ENH.kk57_hide)
        return
      end
      kad_enh_blt_kk57(x, y, src_bitmap, src_rect, opacity)
    end
  end
end

module KAD_ENH
  class << self
    attr_accessor :kk57_hide
  end
end

#==============================================================================
# ■ 第五十七次 追加：招式清單排序（使用者 11/09 12:28 指定）
#   各角色的「一瞬八方」(298) 一律放第一招（撒旦也只出現一次、放第一招）。
#   撒旦以外的我方角色：其餘必殺技依 KI（技能資料的消費 KI）由小到大；KI 相同依招式編號。
#   撒旦：先依「必殺技的原角色」分組——撒旦自己的招式在最前面，接著依悟空、比克、悟飯、克林……
#         （SAT55_LIST 的角色順序）；每一組內再依 KI 由小到大，KI 相同依招式編號。
#   變身類（超賽變身、大猿變身、比克／撒旦的型態切換）不是必殺技，維持原本順序放在清單最後。
#   排序鍵只用技能資料的固定 KI，不用戰鬥中浮動的實際消費（熟練度折抵、湧き出る力等），
#   以免同一回合中清單順序變動、游標選到別招。
#==============================================================================
module KAD_ENH
  # 變身類：新、舊變身招式，以及 15 號角色的巨大化、其他角色的大猿變身
  SORT57_TF = (TF_ALL + TF_OLD + TF_OLD_PIC + TF_OLD_SAT + [262, 270, 278, 296]).uniq
  # 撒旦「自己本來就會的」：第 55 次起撒旦原專屬招式已併入原角色招式，剩加強版的全員招式「一瞬八方」(298)
  SORT57_SAT_OWN = SATAN_BASE + [ALL_ATK_SKILL]

  def self.sort57_owner_rank
    if @sort57_rank == nil or @sort57_rank_n != SAT55_LIST.size
      h = {}
      n = 1
      SAT55_LIST.each do |s|
        c = SAT55_OWNER[s]
        next if c == nil or h.has_key?(c)
        h[c] = n
        n += 1
      end
      @sort57_rank = h
      @sort57_rank_n = SAT55_LIST.size
    end
    @sort57_rank
  end

  # 排好後各招在原清單中的位置（索引陣列）
  def self.sort57_order(actor_id, list)
    sat = (actor_id == SATAN)
    rank = (sat ? sort57_owner_rank : nil)
    keyed = []
    list.each_with_index do |s, i|
      if s == nil
        keyed.push([3, 0, 0, i])
      elsif s.id == ALL_ATK_SKILL
        # 一瞬八方：每個角色都放第一招（使用者 11/09 12:41 指定）
        keyed.push([-1, 0, 0, i])
      elsif SORT57_TF.include?(s.id)
        keyed.push([2, 0, 0, i])
      else
        g = 0
        if sat and !SORT57_SAT_OWN.include?(s.id)
          c = SAT55_OWNER[s.id]
          g = (c != nil and rank[c] != nil) ? rank[c] : 999
        end
        keyed.push([0, g, s.mp_cost.to_i * 10000 + s.id.to_i, i])
      end
    end
    keyed.sort { |x, y| x <=> y }.map { |k| k[3] }
  end

  # 同一份清單（招式與 KI 都沒變）直接沿用上次的順序。快取放在模組裡、只記索引
  # （不存進存檔，也不留舊的技能物件）
  def self.sort57_skills(actor_id, list)
    return list unless list.is_a?(Array)
    @sort57_cache ||= {}
    sig = list.map { |s| s == nil ? nil : [s.id, s.mp_cost] }
    c = @sort57_cache[actor_id]
    if c == nil or c[0] != sig
      c = [sig, sort57_order(actor_id, list)]
      @sort57_cache[actor_id] = c
    end
    c[1].map { |i| list[i] }
  rescue StandardError
    list
  end
end

class Game_Actor
  if (method_defined?(:skills) or private_method_defined?(:skills)) and !(method_defined?(:kad_enh_skills57s) or private_method_defined?(:kad_enh_skills57s))
  alias_method :kad_enh_skills57s, :skills
    def skills
      r = kad_enh_skills57s
      begin
        r = KAD_ENH.sort57_skills(@actor_id, r)
      rescue StandardError
      end
      r
    end
  end
end

module KAD_ENH
  #----------------------------------------------------------------------------
  # 作戰的必殺技規則（使用者 11/09 12:41～13:08 指定）
  #   1. 作戰「自動」「不使用KI」：存活敵人 2 個以上 → 一瞬八方；只剩 1 個 → KI 最低的單體攻擊必殺技
  #      （KI 最低的有好幾招時取基礎傷害高的；再相同取招式編號小的）。龜仙人一律用殘像拳。
  #      （原本是存活敵人 3 個以上才用一瞬八方，2 個以下在 KI 0 單體招中隨機選）
  #   2. 作戰「使用指定的招式」而指定的招式不存在時：依同一規則自動補上；
  #      自動補上的招式之後每回合依存活敵人數來回切換。玩家在作戰畫面自己選過招式，就不再自動切換。
  #      「自動補上」的記錄存在 $game_system（隨存檔保存；舊版本讀檔會忽略它）。
  #----------------------------------------------------------------------------
  TAC57_KAME = 24          # 龜仙人
  TAC57_KAME_SKILL = 225   # 殘像拳

  def self.tac57_alive_enemies
    alive_enemies
  rescue StandardError
    1
  end

  # 候選招式中取 KI 最低、再取基礎傷害高、再取編號小的
  def self.tac57_best(list, &cost)
    list.min do |a, b|
      [cost.call(a), -a.base_damage.to_i, a.id] <=> [cost.call(b), -b.base_damage.to_i, b.id]
    end
  end

  # 作戰「使用指定的招式」自動補上的招式（用技能資料的固定 KI）
  def self.tac57_pick(chano)
    a = $game_actors[chano]
    return nil if a == nil
    l = a.skills.compact
    return TAC57_KAME_SKILL if chano == TAC57_KAME and l.any? { |s| s.id == TAC57_KAME_SKILL }
    if tac57_alive_enemies >= 2
      return ALL_ATK_SKILL if l.any? { |s| s.id == ALL_ATK_SKILL }
    end
    single = l.select { |s| single_attack_skill?(s) and !SORT57_TF.include?(s.id) }
    if single.empty?
      return ALL_ATK_SKILL if l.any? { |s| s.id == ALL_ATK_SKILL }
      return nil
    end
    tac57_best(single) { |s| s.mp_cost.to_i }.id
  rescue StandardError
    nil
  end

  # 自動補上的記錄：{角色編號 => 自動填入的招式}
  def self.tac57_auto
    return {} if $game_system == nil
    h = $game_system.instance_variable_get(:@kad57_tac_auto)
    unless h.is_a?(Hash)
      h = {}
      $game_system.instance_variable_set(:@kad57_tac_auto, h)
    end
    h
  rescue StandardError
    {}
  end

  # 作戰「自動」「不使用KI」的選招（取代第三十四次的規則）
  class << self
    alias_method :kad_enh_auto_isshun57, :auto_isshun unless method_defined?(:kad_enh_auto_isshun57)
    def auto_isshun(scene, chano, orderno)
      return false unless $cha_tactics.is_a?(Array) and $cha_tactics[1].is_a?(Array)
      tac = $cha_tactics[1][chano]
      tac = 0 if tac == nil
      return false unless tac == 0 or tac == 1
      a = $game_actors[chano]
      return false if a == nil
      if chano == TAC57_KAME and $data_skills[TAC57_KAME_SKILL] != nil and a.skill_learn?($data_skills[TAC57_KAME_SKILL])
        $cha_set_action[orderno] = TAC57_KAME_SKILL + 10
        return true
      end
      sk98 = $data_skills[ALL_ATK_SKILL]
      return false if sk98 == nil or !a.skill_learn?(sk98)
      if alive_enemies >= 2
        $cha_set_action[orderno] = ALL_ATK_SKILL + 10
        return true
      end
      cand = []
      for sk in a.skills
        next unless single_attack_skill?(sk)
        cand.push(sk)
      end
      return false if cand.empty?
      zero = cand.select { |sk| scene.get_mp_cost(chano, sk.id) == 0 }
      if zero.empty?
        zero = cand.select { |sk| scene.get_mp_cost(chano, sk.id) <= a.mp }
        return false if zero.empty?
      end
      pick = tac57_best(zero) { |sk| scene.get_mp_cost(chano, sk.id) }
      $cha_set_action[orderno] = pick.id + 10
      true
    rescue StandardError
      false
    end
  end
end

module Share
  if (method_defined?(:set_tactec_learn) or private_method_defined?(:set_tactec_learn)) and !(method_defined?(:kad_enh_set_tactec_learn57s) or private_method_defined?(:kad_enh_set_tactec_learn57s))
  alias_method :kad_enh_set_tactec_learn57s, :set_tactec_learn
    def set_tactec_learn(chano, tactecno, kizerotecno)
      auto = nil
      pick = nil
      begin
        auto = KAD_ENH.tac57_auto
        pick = KAD_ENH.tac57_pick(chano)
      rescue StandardError
        pick = nil
      end
      begin
        if auto != nil and auto.has_key?(chano)
          if auto[chano] != tactecno
            auto.delete(chano)          # 已經不是自動補上的那一招（被改過）
          elsif pick != nil and pick != tactecno
            $cha_tactics[7][chano] = pick   # 依目前存活敵人數切換
            auto[chano] = pick
            return
          end
        end
      rescue StandardError
      end
      before = nil
      begin
        before = $cha_tactics[7][chano]
      rescue StandardError
      end
      kizerotecno = pick if pick != nil
      kad_enh_set_tactec_learn57s(chano, tactecno, kizerotecno)
      begin
        after = $cha_tactics[7][chano]
        auto[chano] = after if auto != nil and pick != nil and after == pick and before != after
      rescue StandardError
      end
    end
  end
end

class Scene_Db_Tactics_Menu
  # 作戰畫面：移動游標時原版直接把「不存在的指定招式」改成清單第 1 招（現在是一瞬八方），
  # 先用上面的規則補好，原版那段就不會再動它
  if (method_defined?(:update) or private_method_defined?(:update)) and !(method_defined?(:kad_enh_update_tac57) or private_method_defined?(:kad_enh_update_tac57))
  alias_method :kad_enh_update_tac57, :update
    def update
      begin
        # 只在按上、下鍵（原版那段只在這時執行）時檢查，避免每格畫面都讀招式清單
        if (Input.trigger?(Input::UP) or Input.trigger?(Input::DOWN)) and
           $partyc.is_a?(Array) and $cha_tactics.is_a?(Array) and $cha_tactics[7].is_a?(Array)
          for c in $partyc
            next if c == nil or $game_actors[c] == nil
            ids = $game_actors[c].skills.compact.map { |sk| sk.id }
            set_tactec_learn(c, $cha_tactics[7][c], 0) unless ids.include?($cha_tactics[7][c])
          end
        end
      rescue StandardError
      end
      kad_enh_update_tac57
    end
  end

  # 玩家自己在作戰畫面選招式：之後不再自動切換
  if (method_defined?(:chgcha_tactics) or private_method_defined?(:chgcha_tactics)) and !(method_defined?(:kad_enh_chgcha_tactics57) or private_method_defined?(:kad_enh_chgcha_tactics57))
  alias_method :kad_enh_chgcha_tactics57, :chgcha_tactics
    def chgcha_tactics(no, cursor, value, houkou)
      r = kad_enh_chgcha_tactics57(no, cursor, value, houkou)
      begin
        KAD_ENH.tac57_auto.delete($partyc[cursor]) if no == 7
      rescue StandardError
      end
      r
    end
  end
end

#==============================================================================
# ■ 第五十七次 追加：組合技「魔．狼．鶴」(878，標籤 888) 演出重做（使用者 11/09 13:48 指定）
#   比克飛入、集氣（爆裂魔光炮到發射前）→ 飲茶飛入、集氣（操氣彈到大圖前）→
#   天津飯飛入、集氣、施展四身拳氣功炮（到閃光畫面前）→ 比克發射氣功波 → 飲茶發射操氣彈（大圖操控到丟出）→
#   敵人在四身拳氣功炮閃光畫面中，爆裂魔光炮與操氣彈一起飛來擊中、爆炸（接四身拳氣功炮的爆炸傷害）。
#   全體攻擊第 2 個敵人起只播收尾。第三十八次的舊演出（三道氣功波同時飛出）停用。
#==============================================================================
module KAD_ENH
  MLT57B_LABEL = 888
  MLT57B_FINAL = [94, {:final => :kad57_multi_final, :host => 2184, :parts => [:makou, :sokin], :n => 27, :flash => true, :mem => 2}]
  SEQ57[MLT57B_LABEL] = {
    :full => [[45, {:mem => 0, :cut => {1135 => 90}, :sid => 35}],
              [83, {:mem => 1, :cut => {2173 => 129}, :sid => 73}],
              [94, {:mem => 2, :cut => {2184 => 490}, :sid => 84}],
              [45, {:mem => 0, :no31 => true, :no32 => true, :from => {1135 => 90}, :cut => {1135 => 129},
                    :ivars => {:@ray_color => 1, :@output_anime_type => 1}, :sid => 35}],
              [83, {:mem => 1, :no31 => true, :no32 => true, :from => {2173 => 129}, :cut => {2173 => 260},
                    :ivars => {:@ray_color => 0, :@output_anime_type => 1}, :sid => 73}],
              MLT57B_FINAL],
    :short => [MLT57B_FINAL]
  }
  # 舊演出（第三十八次）與它的全體攻擊串連設定停用，改由上面的新演出處理
  remove_const(:MLT_LABEL)
  MLT_LABEL = -1
  ALL52_CHAIN.delete(MLT57B_LABEL)
  [0, 1, 2].each { |s| ALL56_PT.delete([MLT57B_LABEL, s]) }
  CHAIN_ANIM.delete(MLT57B_LABEL)
  CHAIN_ACTOR.delete(MLT57B_LABEL) if defined?(CHAIN_ACTOR) and CHAIN_ACTOR.is_a?(Hash)
end

#==============================================================================
# ■ 第五十七次 追加：人造人衝擊（圖樣 2892，17號＋18號）原版瑕疵修正（使用者 11/09 14:08 指定）
#   原版第 60 格起才每格把人物往上移 100，特殊大圖出現的第 60 格人物還在畫面內，會疊在大圖上 1 格。
#   第 60 格先多移 100（之後原版繼續每格上移，第 211 格原版重設位置），只影響這 1 格。
#==============================================================================
class Scene_Db_Battle_Anime
  if (method_defined?(:anime_pattern) or private_method_defined?(:anime_pattern)) and !(method_defined?(:kad_enh_anime_pattern_and57) or private_method_defined?(:kad_enh_anime_pattern_and57))
  alias_method :kad_enh_anime_pattern_and57, :anime_pattern
    def anime_pattern(n, *args)
      begin
        @chay -= 100 if n == 2892 and @battle_anime_frame == 60 and @chay.is_a?(Integer)
      rescue StandardError
      end
      kad_enh_anime_pattern_and57(n, *args)
    end
  end
end

#==============================================================================
# ■ 第五十九次：新必殺技、新組合技的資料（使用者 11/09 17:12 指定）
#   琪琪　108「殘像氣功爆彈」KI45／500、全體攻擊（複製氣功爆彈，含氣圓斬效果屬性）
#   龜仙人 231「殘像龜派氣功」KI45／500、全體攻擊（複製元祖龜派氣功）
#   兩招一開始入隊、讀檔就學會；撒旦也學會（KI 減半、傷害＋10，同其他招式），也能頂替組合技成員。
#   新組合技 905「殘像霰彈波」＝龜仙人（殘像龜派氣功）＋琪琪（殘像氣功爆彈），全體攻擊，
#   一開始就解鎖；基礎值＝超級氣功爆彈＋MAX龜派氣功（使用者指定）。
#==============================================================================
module KAD_ENH
  ZAN59_CHICHI = 10
  ZAN59_KAME = 24
  ZAN59_CHICHI_SKILL = 108
  ZAN59_KAME_SKILL = 231
  ZAN59_COMBO = 905
  # 編號 => [角色, 複製來源招式, 名稱, KI, 基礎傷害, 屬性]（屬性：小技＋大技，同 KI40 的多重能量波；殘像氣功爆彈另保留氣功爆彈的氣圓斬效果）
  NEW57_SKILLS[ZAN59_CHICHI_SKILL] = [ZAN59_CHICHI, 103, "殘像氣功爆彈", 45, 500, [27, 28]]   # 第六十一次取消斷尾（25）
  NEW57_SKILLS[ZAN59_KAME_SKILL] = [ZAN59_KAME, 226, "殘像龜派氣功", 45, 500, [27, 28]]
  NEW57_COMBOS[ZAN59_COMBO] = ["殘像霰彈波", [ZAN59_KAME, ZAN59_CHICHI], [ZAN59_KAME_SKILL, ZAN59_CHICHI_SKILL], [], [104, 229]]
  ZAN59_NEW = [ZAN59_CHICHI_SKILL, ZAN59_KAME_SKILL]
  ZAN59_GRANT = {ZAN59_CHICHI => [ZAN59_CHICHI_SKILL], ZAN59_KAME => [ZAN59_KAME_SKILL]}

  ZAN59_NEW.each { |s| MENU_SKILL_TW[s] = NEW57_SKILLS[s][2] }
  COMBO_TW[ZAN59_COMBO] = NEW57_COMBOS[ZAN59_COMBO][0]
  MENU_SKILL_TW[ZAN59_COMBO] = NEW57_COMBOS[ZAN59_COMBO][0]
  @combo_tw_inst = nil

  # 開局全解鎖：學會、熟練度
  ZAN59_GRANT.each do |a, l|
    NEW57_GRANT[a] = ((NEW57_GRANT[a] || []) + l).uniq
    GRANT_SKILLS[a] = (GRANT_SKILLS[a] || []) + l.reject { |s| (GRANT_SKILLS[a] || []).include?(s) }
  end
  (ZAN59_NEW + [ZAN59_COMBO]).each { |s| LEVEL_IDS.push(s) unless LEVEL_IDS.include?(s) }

  # 撒旦也學會（排在原角色招式的後面；招式清單另依原角色分組、KI 排序）
  ZAN59_NEW.each do |s|
    c = NEW57_SKILLS[s][0]
    next if SAT55_LIST.include?(s)
    last = nil
    SAT55_LIST.each_with_index { |x, i| last = i if SAT55_OWNER[x] == c }
    if last != nil
      SAT55_LIST.insert(last + 1, s)
    else
      SAT55_LIST.push(s)
    end
    SAT55_OWNER[s] = c
  end
  SAT55_ORDER.clear
  SAT55_LIST.each_with_index { |s, i| SAT55_ORDER[s] = i }
  SAT_PLUS_IDS.replace(SAT55_LIST)
  GRANT_SKILLS[SATAN] = SAT55_LIST.dup

  # 撒旦演出這兩招時，圖的替換比照原招式（氣功爆彈、元祖龜派氣功）
  NEW57_ANIM_SID[ZAN59_CHICHI_SKILL] = 103
  NEW57_ANIM_SID[ZAN59_KAME_SKILL] = 226
end

#==============================================================================
# ■ 第五十九次：殘像氣功爆彈（琪琪）、殘像龜派氣功（龜仙人）、組合技「殘像霰彈波」的演出
#   單招：飛入 → 在飛入的原位置閃動殘像：先 1 組 → 分裂成 2 組（由上而下第 1、3 組）→
#         再分裂成 4 組（第 2、4 組）；4 組由上而下「前、後、前、後」排列 → 集氣 →
#         第 1、3 組發射 → 約 0.4 秒後第 2、4 組發射（各 1 發，共 4 發）→
#         敵人畫面：1 發飛來擊中，接原招式（氣功爆彈／龜派氣功）的爆炸與傷害。
#         （第六十一次改：不再先移動到敵人面前閃動，使用者 11/11 指定）
#   （第六十二次改：組合技兩人同時飛入，發招的人在前、搭檔在後，見 k57_u）
#   組合技：龜仙人飛入 → 琪琪飛入 → 兩人各在自己的位置同樣 1 組 → 2 組 → 4 組閃動
#         （龜仙人在前、琪琪在後，各自 4 組也是「前、後、前、後」）→ 集氣 →
#         第 1 波：龜仙人第 1、3 組＋琪琪第 2、4 組發射；約 0.4 秒後第 2 波：龜仙人第 2、4 組＋琪琪第 1、3 組發射 →
#         敵人畫面：2 發相隔約 0.4 秒飛來，第 1 發擊中先爆炸一次，第 2 發擊中接原招式的爆炸與傷害。
#   全體攻擊第 2 個敵人起只播敵人畫面。
#==============================================================================
module KAD_ENH
  ZAN59_GAP = 24                 # 兩波發射的間隔（24 格＝0.4 秒）
  ZAN59_Y = [8, 70, 132, 194]    # 4 組殘像由上而下的位置
  ZAN59_X_FRONT = 300            # 單招：前（靠近敵人）
  ZAN59_X_BACK = 236             # 單招：後
  ZAN59_X_ROW = [340, 196]       # 組合技：[龜仙人, 琪琪] 各自 4 組的中心
  ZAN59_X_HALF = 32              # 組合技：每人 4 組「前、後」與中心的距離
  ZAN59_JITTER = [0, -16, -32]   # 殘像拳的閃動（原版殘像拳是在 3 個位置間隨機跳動）
  ZAN59_START = [266, 120]       # 飛入後的位置（原版飛入、移至發動畫面結束的位置）
  # 時間軸（格）
  ZAN59_F_MOVE = 8               # 組合技：兩人從飛入位置移到各自位置
  ZAN59_F_SPLIT2 = 60            # 1 組分裂成 2 組（第六十七次：到位→1 分 2、1 分 2→2 分 4 的間隔都由 0.5 秒改 1 秒，使用者 11/17 指定）
  ZAN59_F_SPLIT4 = 120           # 2 組分裂成 4 組
  ZAN59_SPLIT_LEN = 8            # 分裂移動的格數
  ZAN59_F_CHARGE = 158           # 集氣（隨分化延後 60 格）
  ZAN59_F_FIRE1 = 188            # 第 1 波
  ZAN59_F_FIRE2 = ZAN59_F_FIRE1 + ZAN59_GAP
  ZAN59_F_ENEMY = ZAN59_F_FIRE2 + 26   # 敵人畫面開始（第 2 波飛出畫面後）
  ZAN59_HIT_LEN = 30             # 敵人畫面：氣功從左邊飛到敵人身上的格數（同原版龜派氣功命中段）

  def self.zan59_final(label, host, extra)
    [label, {:final => :kad59_zan_final, :host => host}.update(extra)]
  end
  # 組合技：成員依序飛入（飛入、移至發動畫面之後直接接下一段）
  def self.zan59_fly(label, host, extra)
    [label, {:final => :kad59_fly_end, :host => host, :keepfly => true}.update(extra)]
  end
  ZAN59_SEQ = {
    # 殘像氣功爆彈（標籤 118）：收尾借用氣功爆彈（圖樣 1203）的流程與傷害
    ZAN59_CHICHI_SKILL + 10 => {
      :full => [zan59_final(113, 1203, {:sid => 103, :keepfly => true})],
      :short => [zan59_final(113, 1203, {:sid => 103, :eonly => true})]},
    # 殘像龜派氣功（標籤 241）：收尾借用元祖龜派氣功（圖樣 1326）
    ZAN59_KAME_SKILL + 10 => {
      :full => [zan59_final(236, 1326, {:sid => 226, :keepfly => true})],
      :short => [zan59_final(236, 1326, {:sid => 226, :eonly => true})]},
    # 殘像霰彈波（標籤 915）：成員 0＝龜仙人、1＝琪琪
    ZAN59_COMBO + 10 => {
      :full => [zan59_fly(236, 1326, {:mem => 0, :sid => 226}),
                zan59_final(113, 1203, {:mem => 1, :sid => 103, :keepfly => true, :combo => true, :noenemy => true}),
                zan59_final(236, 1326, {:mem => 0, :sid => 226, :combo => true, :eonly => true})],
      :short => [zan59_final(236, 1326, {:mem => 0, :sid => 226, :combo => true, :eonly => true})]}
  }
  ZAN59_SEQ.each { |l, v| SEQ57[l] = v }
  # 演出一律用 Z3 版（同原版氣功爆彈、龜派氣功；琪琪在 Z1 章節的圖沒有特寫臉）
  ZAN59_SEQ.each_key { |l| NEW57_Z3_LABELS[l] = true }

  # 撒旦的必殺技圖：第 3 列（發射）原版是空的，換成第 2 列（同 SAT_SP_SWAP，供縮小貼圖時使用）
  def self.zan59_row(pic, row)
    begin
      if pic.instance_variable_get(:@kad_satan_sp) == true and SAT_SP_SWAP[row] != nil
        return SAT_SP_SWAP[row]
      end
    rescue StandardError
    end
    row
  end
end

class Scene_Db_Battle_Anime
  # 一個殘像：c＝角色編號，row＝必殺技圖的列
  def kad59_draw_zan(c, x, y, row, keep = false)
    nm = set_battle_character_name(c, 1)
    pic = Cache.picture(nm)
    if keep
      # 組合技（第六十二次，使用者 11/12 指定）：殘像照一般貼圖流程畫，
      #   巨大型態不縮小、同場一般成員照組合技既有規則縮小，維持兩人應有的大小比例
      if pic.width >= 192
        @back_window.contents.blt(x - 48, y - 48, pic, Rect.new(0, 192 * row, 192, 192))
      else
        @back_window.contents.blt(x, y, pic, Rect.new(0, 96 * row, 96, 96))
      end
    elsif pic.width >= 192 and pic.height >= 192 * (row + 1)
      # 192 格的巨大型態圖：縮成一般大小（4 個殘像才排得下）
      r = KAD_ENH.zan59_row(pic, row)
      b = KAD_ENH.grp53_scaled(nm + "#zan59_" + r.to_s, pic, 0, 192 * r, 192, 192, 96, 96)
      @back_window.contents.blt(x, y, b, Rect.new(0, 0, 96, 96)) if b != nil
    else
      # 一般 96 格的圖：複製成獨立的小圖再貼，不經過巨大型態的放大處理（巨大撒旦的殘像也用原尺寸，才排得下 4 個）
      r = KAD_ENH.zan59_row(pic, row)
      b = KAD_ENH.grp53_scaled(nm + "#zan59", pic, 0, 96 * r, 96, 96, 96, 96)
      @back_window.contents.blt(x, y, b, Rect.new(0, 0, 96, 96)) if b != nil
    end
  end

  # 組合技：前一位成員飛入、移至發動畫面後，直接接下一段
  def kad59_fly_end
    anime_pattern_fromat
    @battle_anime_result + 1
  end

  # 殘像各組的位置：k＝第幾組（0～3，由上而下），c＝組合技的第幾位成員（單招 nil），f＝格
  #   第 1 段：1 組（第 1 組的位置還在飛入處）；分裂成 2 組：第 1、3 組從同一處分開；
  #   分裂成 4 組：第 2 組從第 1 組、第 4 組從第 3 組分出來。
  def kad59_zan_pos(k, cx, f)
    e = KAD_ENH
    ys = e::ZAN59_Y
    hx = (cx == nil ? nil : e::ZAN59_X_HALF)
    fx = (cx == nil ? e::ZAN59_X_FRONT : cx + hx)
    bx = (cx == nil ? e::ZAN59_X_BACK : cx - hx)
    start = (cx == nil ? e::ZAN59_START : [cx, e::ZAN59_START[1]])
    tgt = [[fx, ys[0]], [bx, ys[1]], [fx, ys[2]], [bx, ys[3]]]
    lerp = lambda { |a, b, t| [(a[0] + (b[0] - a[0]) * t).round, (a[1] + (b[1] - a[1]) * t).round] }
    sl = e::ZAN59_SPLIT_LEN.to_f
    if k == 0 or k == 2
      return nil if k == 2 and f < e::ZAN59_F_SPLIT2
      return start if f < e::ZAN59_F_SPLIT2
      t = [(f - e::ZAN59_F_SPLIT2) / sl, 1.0].min
      return lerp.call(start, tgt[k], t)
    end
    return nil if f < e::ZAN59_F_SPLIT4
    t = [(f - e::ZAN59_F_SPLIT4) / sl, 1.0].min
    lerp.call(tgt[k - 1], tgt[k], t)
  end

  def kad59_zan_final
    o = KAD_ENH.seq57_opt(self) || {}
    f = @battle_anime_frame
    combo = (o[:combo] == true)
    fe = (o[:eonly] ? 0 : KAD_ENH::ZAN59_F_ENEMY)
    if f == 0
      @output_anime_type = 1
      @ray_color = 0
      @effect_anime_pattern = 0
      @effect_anime_frame = 0
      if o[:eonly]
        set_chr_display_out
        @tec_output_back = false
        @chr_cutin = false
        @chr_cutin_flag = false
      else
        # 發動畫面：原本的人物不畫（改畫殘像）
        @tec_output_back = true
        @tec_output_back_no = 0
        @chr_cutin = true
        @chr_cutin_flag = true
        @chr_cutin_mirror_flag = false     # 我方特寫臉
        @chax = KAD_ENH::ZAN59_START[0]
        @chay = -200
        Audio.se_play("Audio/SE/" + "DB3 残像拳")
      end
    end
    pic = Cache.picture($btl_top_file_name.to_s + "戦闘_必殺技_エネルギー弾2")
    shot = Rect.new(0, 0, 96, 64)
    if f < fe
      # ───── 發動畫面：殘像閃動、分裂、集氣、兩波發射 ─────
      e = KAD_ENH
      Audio.se_play("Audio/SE/" + "DB3 残像拳") if f == e::ZAN59_F_SPLIT2 or f == e::ZAN59_F_SPLIT4
      Audio.se_play("Audio/SE/" + "Z1 気を溜める") if f == e::ZAN59_F_CHARGE
      if f == e::ZAN59_F_FIRE1 or f == e::ZAN59_F_FIRE2
        Audio.se_stop
        Audio.se_play("Audio/SE/" + "Z3 エネルギー波")
      end
      if combo
        mem = (@btl_ani_scombo_cha.is_a?(Array) ? @btl_ani_scombo_cha : [])
        if o[:pair] != nil
          # 第六十二次：發招的人在前、搭檔在後（兩人同時飛入）
          cols = [[mem[o[:mem]].to_i, e::ZAN59_X_ROW[0], [0, 2]],
                  [mem[o[:pair]].to_i, e::ZAN59_X_ROW[1], [1, 3], @kad62_pair_pos]]
        else
          cols = [[mem[0].to_i, e::ZAN59_X_ROW[0], [0, 2]],    # 龜仙人：第 1 波＝第 1、3 組
                  [mem[1].to_i, e::ZAN59_X_ROW[1], [1, 3]]]    # 琪琪：第 1 波＝第 2、4 組
        end
      else
        c0 = (@btl_ani_cha_chg_no.to_i != 0 ? @btl_ani_cha_chg_no.to_i : $partyc[@chanum.to_i].to_i)
        cols = [[c0, nil, [0, 2]]]
      end
      shots = []
      cols.each do |c, colx, w1, sp|
        next if c == 0
        cx = colx
        dy = 0
        if combo and f < e::ZAN59_F_MOVE
          # 兩人從飛入的位置移到各自的位置（搭檔從跟在後方的位置）
          sx = (sp.is_a?(Array) ? sp[0] : e::ZAN59_START[0])
          cx = (sx + (colx - sx) * f / e::ZAN59_F_MOVE.to_f).round
          dy = ((sp[1] - e::ZAN59_START[1]) * (1 - f / e::ZAN59_F_MOVE.to_f)).round if sp.is_a?(Array)
        end
        for k in 0...4
          pos = kad59_zan_pos(k, cx, f)
          next if pos == nil
          x, y = pos
          y += dy
          fire_at = (w1.include?(k) ? e::ZAN59_F_FIRE1 : e::ZAN59_F_FIRE2)
          if f < e::ZAN59_F_CHARGE
            row = 0
            x += e::ZAN59_JITTER[rand(e::ZAN59_JITTER.size)]
          elsif f < fire_at
            row = 2
          else
            row = 3
            shots.push([x + 70 + (f - fire_at) * RAY_SPEED, y + 16])
          end
          kad59_draw_zan(c, x, y, row, combo)
        end
      end
      shots.each { |sx, sy| @back_window.contents.blt(sx, sy, pic, shot) if sx < 640 }
      return @battle_anime_result
    end
    if o[:noenemy]
      # 組合技：發射完接下一段（敵人畫面）
      anime_pattern_fromat
      return @battle_anime_result + 1
    end
    # ───── 敵人畫面：氣功飛來擊中 ─────
    g = f - fe
    if g == 0 and !o[:eonly]
      set_chr_display_out
      @tec_output_back = false
      @chr_cutin = false
      @chr_cutin_flag = false
    end
    if g == 0
      @output_anime_type = 0
      @chay = -120
      @enex = CENTER_ENEX
      @eney = STANDARD_ENEY
    end
    len = KAD_ENH::ZAN59_HIT_LEN
    total = (combo ? len + KAD_ENH::ZAN59_GAP : len)
    if combo and g == len
      # 第 1 發擊中：先爆炸一次（不扣血），第 2 發隨後飛到
      Audio.se_play("Audio/SE/" + "Z3 光線系ヒット")
      @effect_anime_pattern = 101
      @effect_anime_frame = 0
      battle_anime_change 1, 17
    end
    if g >= total
      battle_anime_change 1, 0 if combo
      @effect_anime_pattern = 0
      @effect_anime_frame = 0
      anime_pattern_fromat
      return @battle_anime_result + 1
    end
    starts = (combo ? [0, KAD_ENH::ZAN59_GAP] : [0])
    starts.each do |s|
      k = g - s
      next if k < 0 or k > len
      @back_window.contents.blt(-128 + k * RAY_SPEED, 144, pic, shot)
    end
    output_battle_anime @output_anime_type, @output_anime_type_y, @btl_ani_cha_chg_no
    effect_pattern(101, 0, 0) if combo and g >= len
    @battle_anime_result
  end
end
#==============================================================================
# ■ 第五十九次：必殺技清單拿掉「同名、基礎傷害沒有比較高、也沒有任何組合技用到」的重複招式
#   巴達克（一般 16、超賽 32，使用者 11/09 18:19 指定）：
#     能量波 159（保留 147）、大能量波 160（保留 148）、爆發波 161（保留 149）、復仇標槍 163（保留 151）。
#   悟飯（一般 5、超賽 18，使用者 11/09 18:40 指定）：
#     魔光炮 31（與比克共用的那一招；第五十五次起「沉睡的力量」改用悟飯自己的魔光炮 46，31 已沒有組合技），保留 46。
#   只從該角色的清單隱藏（舊存檔已學會的也一樣不顯示、不能用）；技能資料不刪，
#   比克、撒旦（比克組）的魔光炮 31 與敵人用同編號招式都不受影響。
#==============================================================================
module KAD_ENH
  DROP59 = {16 => [159, 160, 161, 163], 32 => [159, 160, 161, 163], 5 => [31], 18 => [31]}
  BARDOCK59_ACTORS = [16, 32]
  BARDOCK59_DROP = [159, 160, 161, 163]
  DROP59.each do |a, l|
    GRANT_SKILLS[a] = (GRANT_SKILLS[a] || []) - l
  end
end

class Game_Actor
  if (method_defined?(:skills) or private_method_defined?(:skills)) and !(method_defined?(:kad_enh_skills59b) or private_method_defined?(:kad_enh_skills59b))
  alias_method :kad_enh_skills59b, :skills
    def skills
      r = kad_enh_skills59b
      begin
        d = KAD_ENH::DROP59[@actor_id]
        if d != nil and r.is_a?(Array)
          r = r.reject { |s| s != nil and d.include?(s.id) }
        end
      rescue StandardError
      end
      r
    end
  end
end

#==============================================================================
# ■ 第五十九次：16號「火箭飛拳」(214) 改為 KI55／基礎傷害 550、敵方全體攻擊（使用者 11/09 18:44 指定）
#   第 1 個敵人：演出維持原版；第 2 個敵人起：只播飛拳飛向敵人、擊中那一段（圖樣 2314 第 80 格起）。
#   敵人使用同編號招式時照原值（比照第五十四次）。
#==============================================================================
module KAD_ENH
  ROCKET59 = 214
  VALUES57_FIXED[ROCKET59] = [55, 550]
  ALL_SCOPE54.push(ROCKET59) unless ALL_SCOPE54.include?(ROCKET59)
  ALL52_LABELS[ROCKET59 + 10] = true unless ALL52_CHAIN.has_key?(ROCKET59 + 10)
  [0, 1, 2].each { |s| ALL56_PT[[ROCKET59 + 10, s]] = [2, 80, nil, 0] }
end

#   用到火箭飛拳的組合技「沉睡的力量」(723)、「相信的心」(841) 也改為全體攻擊（第五十四次規則，使用者 11/09 確認）。
module KAD_ENH
  ROCKET59_COMBOS = [723, 841]
  ROCKET59_COMBOS.each do |s|
    ALL_COMBO54.push(s) unless ALL_COMBO54.include?(s)
    ALL52_LABELS[s + 10] = true unless ALL52_CHAIN.has_key?(s + 10)
  end
  # 第 2 個敵人起：只播火箭飛拳飛出去那段（沉睡的力量 圖樣 2823 第 401 格起、相信的心 圖樣 2941 第 351 格起）＋命中
  [0, 1, 2].each do |sr|
    ALL56_PT[[733, sr]] = [2, 401, nil, 0]
    ALL56_PT[[851, sr]] = [2, 351, nil, 0]
  end
end

#==============================================================================
# ■ 第五十九次：組合技一覽（Scene_Db_Scombo_Menu）不列出已停用的組合技列（使用者 11/09 19:36 回報）
#   已停用的列（撒旦頂替時用的不是被頂替者那一招的寫法、作者標註廢案的 771 等）把劇情進度條件設成不可能達成，
#   戰鬥中本來就不會發動；但原版一覽畫面只有在「有開關／變數條件」的列才檢查劇情進度，
#   這些列沒有條件，所以仍被列出，撒旦的一覽就可能挑到停用的寫法（例：親子亂舞(悟飯) 顯示撒旦用大能量波）。
#   改為：一覽取得清單時先排除停用的列，再交給第四十三次「同一組合技只列一次」挑要顯示的寫法。
#   只影響一覽畫面的顯示，戰鬥中的判定與發動不變。
#==============================================================================
class Scene_Db_Scombo_Menu
  if (method_defined?(:kad_enh_get_technique43) or private_method_defined?(:kad_enh_get_technique43)) and !(method_defined?(:kad_enh_get_technique59o) or private_method_defined?(:kad_enh_get_technique59o))
    alias_method :kad_enh_get_technique59o, :kad_enh_get_technique43
    def kad_enh_get_technique43(*args)
      r = kad_enh_get_technique59o(*args)
      begin
        if @scombo_cha_no.is_a?(Array) and $scombo_chk_scenario_progress.is_a?(Array)
          off = KAD_ENH::FIX53_OFF_PROGRESS
          @scombo_cha_no = @scombo_cha_no.reject { |x| x.is_a?(Integer) and $scombo_chk_scenario_progress[x].to_i >= off }
          @scombo_cha_num = @scombo_cha_no.size
        end
      rescue StandardError
      end
      r
    end
  end
end

#==============================================================================
# ■ 第六十次：集氣時角色對準光圈中心（使用者 11/09 21:30 指定；範圍＝新招 30／50 倍界王拳＋我方大猿／巨大撒旦等巨大角色）
#   做法：移動角色（光圈不動）。每一格記下畫面上集氣光圈（気を溜める系列，不含「手に」）的中心，
#   巨大角色（畫出來 180 點以上）與 30／50 倍界王拳集氣段的悟空（撒旦頂替時為撒旦），往「屬於自己」的最近光圈中心移動
#   （光圈離旁邊別的角色比較近時，算那個角色的，不拿來對齊）。
#   每格最多移動 8 點：光圈出現時逐格移進去、光圈消失後逐格移回原位，不會一下子跳過去。
#   差距 3 點以內不動（避免跟著動作圖抖動）；離光圈太遠（左右 150、上下 130 點以上）、或光圈比角色窄很多（不到角色寬度的 9 成，
#   例如組合技中大猿身旁一般體型成員的光圈）的不算。
#   火焰狀的光圈只對齊左右；環狀光圈（中間有空洞）與全畫面的光對齊左右和上下。
#   角色被移動時，畫在角色身上（原位置範圍內）的特效（手上的氣球等）跟著移動，不會脫離角色。
#   在最內層（實際畫上畫面那一步）處理，前面各層的換圖、放大、隱藏都已完成，量到的是真正畫出來的圖。
#   角色連續 8 格沒畫出來（換場）就直接歸零；畫面外（刻意藏起來）的角色不處理。
#   一般體型角色的原有招式、組合技不變（使用者指定範圍）。
#==============================================================================
module KAD_ENH
  # 光圈（気を溜める系列）每一格的中心：名稱 => [[圖寬, 圖高], { [sx, sy, sw, sh] => [種類, x, y] }]
  #   種類 1＝環狀光圈的中空處中心（x、y 都對齊；Z1 元氣彈集氣光以實際畫面上背景與光合成後的暗區中心為準）、2＝火焰狀（只對齊 x）、3＝全畫面圖的中心
  AURA60_TAB = {
    "Z1_戦闘_必殺技_気を溜める4" => [[640, 1080], {
      [0, 0, 640, 356] => [1, 311, 176],
      [0, 360, 640, 356] => [1, 311, 176],
      [0, 720, 640, 356] => [1, 311, 176]
    }],
    "Z1_戦闘_必殺技_気を溜める9" => [[640, 1134], {
      [0, 0, 640, 356] => [1, 319, 198],
      [0, 378, 640, 356] => [1, 319, 198],
      [0, 756, 640, 356] => [1, 319, 198]
    }],
    "Z2_戦闘_必殺技_気を溜める(超元気玉全開)" => [[816, 960], {
      [0, 0, 816, 320] => [1, 432, 175],
      [0, 320, 816, 320] => [1, 432, 175],
      [0, 640, 816, 320] => [1, 432, 175]
    }],
    "Z3_戦闘_必殺技_気を溜める" => [[272, 142], {
      [0, 0, 136, 142] => [2, 76, 68],
      [136, 0, 136, 142] => [2, 68, 71]
    }],
    "Z3_戦闘_必殺技_気を溜める(緑)" => [[272, 142], {
      [0, 0, 136, 142] => [2, 76, 68],
      [136, 0, 136, 142] => [2, 68, 71]
    }],
    "Z3_戦闘_必殺技_気を溜める(青)" => [[272, 142], {
      [0, 0, 136, 142] => [2, 76, 68],
      [136, 0, 136, 142] => [2, 68, 71]
    }],
    "Z3_戦闘_必殺技_気を溜める2" => [[456, 192], {
      [0, 0, 152, 192] => [1, 76, 115],
      [152, 0, 152, 192] => [1, 76, 115],
      [304, 0, 152, 192] => [1, 76, 115]
    }],
    "Z3_戦闘_必殺技_気を溜める2(緑)" => [[456, 192], {
      [0, 0, 152, 192] => [1, 76, 115],
      [152, 0, 152, 192] => [1, 76, 115],
      [304, 0, 152, 192] => [1, 76, 115]
    }],
    "Z3_戦闘_必殺技_気を溜める3" => [[552, 240], {
      [0, 0, 184, 240] => [1, 92, 147],
      [184, 0, 184, 240] => [1, 92, 147],
      [368, 0, 184, 240] => [1, 92, 147]
    }],
    "Z3_戦闘_必殺技_気を溜める3(緑)" => [[552, 240], {
      [0, 0, 184, 240] => [1, 92, 147],
      [184, 0, 184, 240] => [1, 92, 147],
      [368, 0, 184, 240] => [1, 92, 147]
    }],
    "Z3_戦闘_必殺技_気を溜める4(緑)" => [[672, 288], {
      [0, 0, 224, 288] => [1, 112, 183],
      [224, 0, 224, 288] => [1, 112, 183],
      [448, 0, 224, 288] => [1, 112, 183]
    }],
    "Z3_戦闘_必殺技_気を溜める4(青)" => [[672, 288], {
      [0, 0, 224, 288] => [1, 112, 183],
      [224, 0, 224, 288] => [1, 112, 183],
      [448, 0, 224, 288] => [1, 112, 183]
    }],
    "Z3_戦闘_必殺技_気を溜める5" => [[2360, 254], {
      [0, 0, 236, 254] => [1, 118, 127],
      [236, 0, 236, 254] => [1, 118, 127],
      [472, 0, 236, 254] => [1, 117, 127],
      [708, 0, 236, 254] => [1, 118, 127],
      [944, 0, 236, 254] => [1, 118, 127],
      [1180, 0, 236, 254] => [1, 118, 127],
      [1416, 0, 236, 254] => [1, 118, 126],
      [1652, 0, 236, 254] => [2, 118, 128],
      [1888, 0, 236, 254] => [2, 118, 128],
      [2124, 0, 236, 254] => [2, 118, 128]
    }],
    "Z3_戦闘_必殺技_気を溜める9" => [[640, 1134], {
      [0, 0, 640, 378] => [1, 319, 198],
      [0, 378, 640, 378] => [1, 319, 198],
      [0, 756, 640, 378] => [1, 319, 198]
    }]
  }
end

module KAD_ENH
  AURA60_STEP = 8
  AURA60_DEAD = 3
  AURA60_MAXDX = 150
  AURA60_MAXDY = 130
  AURA60_MATCH = 60
  AURA60_FORGET = 8
  AURA60_BIG = 180
  AURA60_MINW = 0.9
  AURA60_NAME_RE = /気を溜める/
  AURA60_SKIP_RE = /手に/
  AURA60_FX_SKIP_RE = /数字|ウインドウ|window|顔|ステータス|カード|フォント|文字/i
  AURA60_FX_MAXW = 400
  AURA60_CHR_RE = /\A(加強版_)?(Z[123G]_|DB3_)?戦闘_(必殺技_)?(ゴクウ|ピッコロ|ゴハン|クリリン|ヤムチャ|テンシンハン|チャオズ|チチ|かめせんにん|ベジータ|トランクス|超トランクス|1[678]号|わかもの|バーダック|トーマ|セリパ|トテッポ|パンブーキン|サタン|ネイル|.*大猿)/
  @aura60_bmp = {}
  @aura60_chr = {}
  @aura60_fx = {}
  @aura60_bb = {}
  @aura60_cur = []
  @aura60_prev = []
  @aura60_chars = []
  @aura60_pchars = []
  @aura60_st = []
  @aura60_tick = 0
  @aura60_target = nil
  class << self
    attr_accessor :aura60_target
    attr_reader :aura60_st
  end

  def self.aura60_size_ok?(bmp, wh)
    bmp.width == wh[0] and bmp.height == wh[1]
  end

  # 讀圖時登錄：光圈圖、我方角色圖
  def self.aura60_reg(name, bmp)
    return if bmp.nil? or !name.is_a?(String)
    nm = name.sub(/#.*\z/m, "")
    if nm =~ AURA60_NAME_RE
      return if nm =~ AURA60_SKIP_RE
      t = AURA60_TAB[nm]
      @aura60_bmp[bmp.object_id] = [bmp, t] if t != nil
      return
    end
    return if nm.include?("_敵_") or nm.include?("背景") or nm.include?("カットイン")
    if nm !~ AURA60_CHR_RE
      # 其他特效圖（手上的氣球、火花等）：角色被移動時，畫在角色身上的跟著移動
      return if nm =~ AURA60_FX_SKIP_RE
      if @aura60_fx.size > 3000
        @aura60_fx.delete_if { |k, v| v.disposed? }
        @aura60_fx = {} if @aura60_fx.size > 3000
      end
      @aura60_fx[bmp.object_id] = bmp
      return
    end
    if @aura60_chr.size > 3000
      # 已釋放的暫存圖不再保留
      @aura60_chr.delete_if { |k, v| v[0].disposed? }
      @aura60_chr = {} if @aura60_chr.size > 3000
    end
    @aura60_chr[bmp.object_id] = [bmp, nm]
  rescue StandardError
  end

  def self.aura60_reset
    @aura60_cur = []
    @aura60_prev = []
    @aura60_chars = []
    @aura60_pchars = []
    @aura60_st = []
    @aura60_target = nil
    @aura60_bb = {} if @aura60_bb.size > 2000
  rescue StandardError
  end

  # 每一格開始（清畫面、畫背景）時呼叫
  def self.aura60_tick(scene)
    @aura60_tick += 1
    @aura60_prev = @aura60_cur
    @aura60_cur = []
    @aura60_pchars = @aura60_chars
    @aura60_chars = []
    @aura60_st = @aura60_st.reject { |s| s[4] < @aura60_tick - AURA60_FORGET }
    w = scene.instance_variable_get(:@back_window)
    @aura60_target = (w != nil ? w.contents : nil)
  rescue StandardError
    @aura60_target = nil
  end

  # 貼圖時：光圈記下中心；角色回傳要移動的 [x, y]（不移動回傳 nil）
  def self.aura60_blt(src, rect, x, y, drect)
    oid = src.object_id
    a = @aura60_bmp[oid]
    if a != nil and a[0].equal?(src)
      aura60_rec(a[1], src, rect, x, y, drect)
      return nil
    end
    c = @aura60_chr[oid]
    return aura60_char(src, rect, x, y, drect) if c != nil and c[0].equal?(src)
    return nil if @aura60_st.empty?
    f = @aura60_fx[oid]
    return nil unless f != nil and f.equal?(src)
    aura60_fx(src, rect, x, y, drect)
  rescue StandardError
    nil
  end

  # 特效的中心落在被移動角色（原位置）的範圍內：跟著角色移動
  def self.aura60_fx(src, rect, x, y, drect)
    g = aura60_geom(src, rect, x, y, drect)
    return nil if g[2] <= 0 or g[3] <= 0 or g[2] >= AURA60_FX_MAXW
    mx = g[0] + g[2] / 2.0
    my = g[1] + g[3] / 2.0
    @aura60_st.each do |q|
      next if q[2] == 0 and q[3] == 0
      # 只跟這一格已經畫出來的角色（換場後新畫面的圖不受影響）
      next if q[4] != @aura60_tick
      b = q[6]
      return [q[2], q[3]] if mx >= b[0] and mx < b[2] and my >= b[1] and my < b[3]
    end
    nil
  end

  def self.aura60_geom(src, rect, x, y, drect)
    return [drect.x, drect.y, drect.width, drect.height] unless drect.nil?
    [x, y, rect.width, rect.height]
  end

  def self.aura60_rec(t, src, rect, x, y, drect)
    return unless aura60_size_ok?(src, t[0])
    e = t[1][[rect.x, rect.y, rect.width, rect.height]]
    return if e == nil
    g = aura60_geom(src, rect, x, y, drect)
    return if g[2] <= 0 or g[3] <= 0
    ax = g[0] + e[1] * g[2] / rect.width.to_f
    oy = g[1] + e[2] * g[3] / rect.height.to_f
    ay = (e[0] == 2 ? nil : oy)
    # oy：火焰狀光圈只用來判斷是誰的光圈（不對齊上下）
    @aura60_cur.push([ax, ay, oy, g[2]])
  end

  # 角色格子實際有圖的範圍（取樣）：回傳 [左, 上, 右, 下]（格子內座標）
  def self.aura60_bbox(src, rect)
    k = [src.object_id, rect.x, rect.y, rect.width, rect.height]
    v = @aura60_bb[k]
    return v[1] if v != nil and v[0].equal?(src)
    st = (rect.width >= 192 ? 4 : 2)
    l = nil; t = nil; r = nil; b = nil
    yy = 0
    while yy < rect.height
      xx = 0
      while xx < rect.width
        if src.get_pixel(rect.x + xx, rect.y + yy).alpha > 0
          l = xx if l == nil or xx < l
          r = xx if r == nil or xx > r
          t = yy if t == nil
          b = yy
        end
        xx += st
      end
      yy += st
    end
    bb = (l == nil ? nil : [l, t, r + 1, b + 1])
    @aura60_bb = {} if @aura60_bb.size > 2000
    @aura60_bb[k] = [src, bb]
    bb
  rescue StandardError
    nil
  end

  def self.aura60_char(src, rect, x, y, drect)
    sc = $scene
    return nil unless sc.instance_variable_get(:@attackcourse) == 0
    w = rect.width
    return nil unless w == rect.height and (w == 96 or w == 192)
    g = aura60_geom(src, rect, x, y, drect)
    return nil if g[2] <= 0 or g[3] <= 0
    # 要移動的角色：巨大角色；一般體型只有 30／50 倍界王拳的集氣段
    target = (g[2] >= AURA60_BIG)
    if !target
      o = seq57_opt(sc)
      target = (o.is_a?(Hash) and o[:pose] != nil)
    end
    noaura = (@aura60_cur.empty? and @aura60_prev.empty?)
    return nil if noaura and (!target or @aura60_st.empty?)
    bb = aura60_bbox(src, rect)
    return nil if bb == nil
    kx = g[2] / w.to_f
    ky = g[3] / rect.height.to_f
    cx = g[0] + (bb[0] + bb[2]) * kx / 2.0
    cy = g[1] + (bb[1] + bb[3]) * ky / 2.0
    # 畫面外（演出中刻意藏起來）不處理
    return nil if cx < 0 or cx >= 640 or cy < 0 or cy >= 480
    if !target
      # 不移動的角色也記下位置：光圈離這個角色比較近時，不會被旁邊的巨大角色拿去對齊
      @aura60_chars.push([nil, cx, cy])
      return nil
    end
    # 找上一格的同一個角色（以原本要畫的位置比對；換姿勢圖時位置不變）
    s = nil
    bd = nil
    @aura60_st.each do |q|
      d = (q[0] - g[0]).abs + (q[1] - g[1]).abs
      # 這一格已被別的角色認領的不共用（同一個角色同一格畫第二次時位置相同）
      next if q[4] == @aura60_tick and d > 8
      if d <= AURA60_MATCH and (bd == nil or d < bd)
        s = q
        bd = d
      end
    end
    if s == nil
      s = [g[0], g[1], 0, 0, @aura60_tick, -1, nil, cx, cy]
      @aura60_st.push(s)
    end
    s[0] = g[0]
    s[1] = g[1]
    s[4] = @aura60_tick
    s[6] = [g[0], g[1], g[0] + g[2], g[1] + g[3]]
    s[7] = cx
    s[8] = cy
    @aura60_chars.push([s, cx, cy])
    if s[5] == @aura60_tick
      # 同一格已算過（同一個角色畫第二次）：用同樣的位移
      return nil if s[2] == 0 and s[3] == 0
      return [s[2], s[3]]
    end
    s[5] = @aura60_tick
    # 最近的光圈中心（同一格先畫的＋上一格的）
    best = nil
    (@aura60_cur + @aura60_prev).each do |ax, ay, oy, aw|
      # 光圈比角色窄很多：是旁邊一般體型角色的光圈（例如組合技中大猿身旁的成員），不拿來對齊
      next if aw < g[2] * AURA60_MINW
      dx = ax - cx
      dy = (ay == nil ? 0 : ay - cy)
      next if dx.abs > AURA60_MAXDX or dy.abs > AURA60_MAXDY
      dd = dx.abs + dy.abs
      # 這個光圈離別的角色比較近：不是這個角色的（火焰狀光圈以圖的中心上下位置判斷）
      md = dx.abs + (oy - cy).abs
      mine = true
      (@aura60_chars + @aura60_pchars).each do |q, qx, qy|
        next if q.equal?(s)
        od = (ax - qx).abs + (oy - qy).abs
        if od < md
          mine = false
          break
        end
      end
      next unless mine
      best = [dx, dy, dd] if best == nil or dd < best[2]
    end
    if best != nil
      tx = best[0].round
      ty = best[1].round
      s[2] = aura60_step(s[2], tx, true)
      s[3] = aura60_step(s[3], ty, true)
    else
      s[2] = aura60_step(s[2], 0, false)
      s[3] = aura60_step(s[3], 0, false)
    end
    return nil if s[2] == 0 and s[3] == 0
    [s[2], s[3]]
  rescue StandardError
    nil
  end

  def self.aura60_step(cur, tgt, dead)
    d = tgt - cur
    return cur if dead and d.abs <= AURA60_DEAD
    d = AURA60_STEP if d > AURA60_STEP
    d = -AURA60_STEP if d < -AURA60_STEP
    cur + d
  end

  class << self
    alias_method :kad_enh_zoom_register60, :zoom_register unless method_defined?(:kad_enh_zoom_register60)
    def zoom_register(name, bmp)
      aura60_reg(name, bmp)
      kad_enh_zoom_register60(name, bmp)
    end
    alias_method :kad_enh_grp53_scaled60, :grp53_scaled unless method_defined?(:kad_enh_grp53_scaled60)
    def grp53_scaled(nm, pic, sx, sy, w, h, dw, dh)
      b = kad_enh_grp53_scaled60(nm, pic, sx, sy, w, h, dw, dh)
      aura60_reg(nm, b) if b != nil
      b
    end
    alias_method :kad_enh_pose57_raw_pic60, :pose57_raw_pic unless method_defined?(:kad_enh_pose57_raw_pic60)
    def pose57_raw_pic(name)
      b = kad_enh_pose57_raw_pic60(name)
      aura60_reg(name, b) if b != nil
      b
    end
  end
end

class << Cache
  alias_method :kad_enh_picture_aura60, :picture unless method_defined?(:kad_enh_picture_aura60) or private_method_defined?(:kad_enh_picture_aura60)
  def picture(filename)
    bmp = kad_enh_picture_aura60(filename)
    begin
      if filename.is_a?(String) and bmp != nil
        oid = bmp.object_id
        e1 = KAD_ENH.instance_variable_get(:@aura60_bmp)[oid]
        e2 = KAD_ENH.instance_variable_get(:@aura60_chr)[oid]
        KAD_ENH.aura60_reg(filename, bmp) unless (e1 != nil and e1[0].equal?(bmp)) or (e2 != nil and e2[0].equal?(bmp))
      end
    rescue StandardError
    end
    bmp
  end
end

class Scene_Db_Battle_Anime
  if (method_defined?(:output_back) or private_method_defined?(:output_back)) and !(method_defined?(:kad_enh_output_back_aura60) or private_method_defined?(:kad_enh_output_back_aura60))
  alias_method :kad_enh_output_back_aura60, :output_back
    def output_back(*args)
      KAD_ENH.aura60_tick(self)
      kad_enh_output_back_aura60(*args)
    end
  end
  if (method_defined?(:battle_start) or private_method_defined?(:battle_start)) and !(method_defined?(:kad_enh_battle_start_aura60) or private_method_defined?(:kad_enh_battle_start_aura60))
  alias_method :kad_enh_battle_start_aura60, :battle_start
    def battle_start(*args)
      KAD_ENH.aura60_reset
      begin
        kad_enh_battle_start_aura60(*args)
      ensure
        KAD_ENH.aura60_reset
      end
    end
  end
end

class Bitmap
  # 最內層（實際畫上畫面的那一步）：前面各層的換圖、放大、隱藏都已處理完，這裡拿到的是真正要畫的圖與位置
  if (method_defined?(:kad_enh_blt_zoom) or private_method_defined?(:kad_enh_blt_zoom)) and !(method_defined?(:kad_enh_blt_c60) or private_method_defined?(:kad_enh_blt_c60))
  alias_method :kad_enh_blt_c60, :kad_enh_blt_zoom
    def kad_enh_blt_zoom(x, y, src_bitmap, src_rect, opacity = 255)
      t = KAD_ENH.aura60_target
      if t != nil and t.equal?(self) and !src_bitmap.nil? and !src_rect.nil?
        d = KAD_ENH.aura60_blt(src_bitmap, src_rect, x, y, nil)
        if d != nil
          x += d[0]
          y += d[1]
        end
      end
      kad_enh_blt_c60(x, y, src_bitmap, src_rect, opacity)
    end
  end
  if (method_defined?(:kad_enh_stretch_blt_pose57) or private_method_defined?(:kad_enh_stretch_blt_pose57)) and !(method_defined?(:kad_enh_stretch_blt_c60) or private_method_defined?(:kad_enh_stretch_blt_c60))
  alias_method :kad_enh_stretch_blt_c60, :kad_enh_stretch_blt_pose57
    def kad_enh_stretch_blt_pose57(dest_rect, src_bitmap, src_rect, opacity = 255)
      t = KAD_ENH.aura60_target
      if t != nil and t.equal?(self) and !src_bitmap.nil? and !src_rect.nil? and !dest_rect.nil?
        d = KAD_ENH.aura60_blt(src_bitmap, src_rect, 0, 0, dest_rect)
        if d != nil
          dest_rect = Rect.new(dest_rect.x + d[0], dest_rect.y + d[1], dest_rect.width, dest_rect.height)
        end
      end
      kad_enh_stretch_blt_c60(dest_rect, src_bitmap, src_rect, opacity)
    end
  end
end

#==============================================================================
# ■ 第六十一次：悟飯發射姿勢又變成奇怪姿勢的修正（使用者 11/10 回報：Z1 章節對貝吉塔使用龜派氣功）
#   第五十七次的修正：「Z3 悟飯必殺技圖第 9～16 列（Z3 圖這幾列是遠方小人／飛行姿勢）改用 ZG 圖同一列的正確姿勢」。
#   以下情況這個修正沒有生效：
#   1. Z1／Z2 章節使用只有 Z3 版演出的招式（加強版會把圖換成 Z3 圖），判斷時看的是換圖前的檔名（Z1_／Z2_）；
#      而且讀 ZG 圖時也被換回 Z3 圖。
#   2. 撒旦頂替任一成員的組合技（各章節都有）：為了換撒旦圖，ZG 圖的讀取被轉成 Z3 圖，等於沒換。
#   3. Z2 章節穿戰鬥服的悟飯（Z2／Z3 戰鬥服圖、Z2 一般圖第 9～16 列同樣是小人姿勢）不在原本的修正範圍。
#   修正：直接以「畫的是不是這幾張悟飯必殺技圖本身」判斷，ZG 圖直接讀原檔，不經過任何換圖。
#   另外 Z1／Z2 章節的組合技中，悟飯以另一型態出招時（第四十六次補好的「動作」圖組），
#   同樣因為檔名是 Z1_／Z2_ 而找不到補好的圖組，改以換圖後的檔名再找一次。
#   撒旦頂替的組合技中，圖改讀 Z3_ 的圖時同樣以實際讀到的檔名再找一次。
#   Z3 章節原本正確的演出不受影響。
#==============================================================================
module KAD_ENH
  # 第 9～16 列是遠方小人／飛行姿勢的悟飯必殺技圖（Z3 一般、Z2／Z3 戰鬥服、Z2 一般；Z1 圖的格子排法不同，不在此列）。
  # 改用 ZG 圖同一列（第四十六次補的戰鬥服動作圖組，這幾列同樣是用 ZG 圖的姿勢）。
  GOHAN61_SHEETS = ["Z3_戦闘_必殺技_ゴハン", "Z2_戦闘_必殺技_ゴハン_バトルスーツ", "Z3_戦闘_必殺技_ゴハン(バトルスーツ)", "Z2_戦闘_必殺技_ゴハン"]
  # 直接讀原圖（RGSS 原本的 Cache，不經過加強版任何換圖）；讀不到回傳 nil
  def self.raw61_pic(name)
    b = Cache.kad_enh_picture(name)
    (b.is_a?(Bitmap) and !b.disposed?) ? b : nil
  rescue StandardError
    nil
  end

  class << self
    alias_method :kad_enh_pose57_swap61, :pose57_swap unless method_defined?(:kad_enh_pose57_swap61)
    def pose57_swap(src, rect)
      r = kad_enh_pose57_swap61(src, rect)
      begin
        return r unless r.nil? or r[0].equal?(src)
        return r if src.nil? or rect.nil?
        return r if src.instance_variable_get(:@kad_satan_sp) == true
        # 先以登錄的檔名過濾（只有悟飯的圖才往下比對，不多讀圖）
        ent = @pose57_kind[src.object_id]
        return r unless ent != nil and ent[0].equal?(src) and ent[1].to_s.include?("ゴハン")
        hit = false
        GOHAN61_SHEETS.each do |n|
          b = raw61_pic(n)
          if b != nil and src.equal?(b)
            hit = true
            break
          end
        end
        return r unless hit
        # 與第五十七次相同的前提
        sc = $scene
        return r unless sc != nil and sc.class.to_s == "Scene_Db_Battle_Anime"
        return r unless sc.instance_variable_get(:@attackcourse) == 0
        rr = (r.nil? ? rect : r[1])
        h = rr.height
        return r unless rr.x == 0 and h == 96 and rr.width == src.width and rr.y >= 0 and rr.y % h == 0
        return r unless $cha_set_action.is_a?(Array) and $cha_set_action[sc.instance_variable_get(:@chanum).to_i].to_i > 10
        row = rr.y / h
        return r unless row >= 9 and row <= 16
        zg = raw61_pic(POSE57_GOHAN_ZGS)
        return r unless zg != nil and zg.width == src.width and zg.height >= (row + 1) * h
        return [zg, Rect.new(0, row * h, rr.width, h)]
      rescue StandardError
        r
      end
    end
  end
end

module Share
  alias_method :kad_enh_btlname61, :set_battle_character_name unless method_defined?(:kad_enh_btlname61) or private_method_defined?(:kad_enh_btlname61)
  def set_battle_character_name(cha_no, pic_mode = 0)
    nm = kad_enh_btlname61(cha_no, pic_mode)
    begin
      return nm if KAD_ENH.form_sheet46_busy or !nm.is_a?(String)
      return nm if nm.index(KAD_ENH::FORM_SHEET46_PFX) == 0
      # 實際讀到的圖：同系列對齊後的檔名；撒旦頂替的組合技中，Z1_／Z2_／ZG_ 的圖會改讀 Z3_ 的圖（第五十三次）
      al = KAD_ENH.align_picture_name(nm)
      if al == nm and nm.size > 3 and ["Z1_", "Z2_", "ZG_"].include?(nm[0, 3])
        z3 = "Z3_" + nm[3..-1]
        sc = KAD_ENH.cur_scene
        al = z3 if KAD_ENH::SAT_COMBO_PIC.has_key?(z3) and !KAD_ENH::SAT_COMBO_PIC.has_key?(nm) and sc != nil and KAD_ENH.satan_combo_member(sc) != nil
      end
      return nm if al == nm
      pr = KAD_ENH.form_sheet46_pair(cha_no)
      return nm if pr == nil
      keep = KAD_ENH.swap_pic
      KAD_ENH.form_sheet46_busy = true
      an = nil
      begin
        KAD_ENH.swap_pic = nil
        an = kad_enh_btlname61(pr[1], pic_mode)
      ensure
        KAD_ENH.swap_pic = keep
        KAD_ENH.form_sheet46_busy = false
      end
      return nm unless an.is_a?(String)
      a2 = KAD_ENH.align_picture_name(an)
      return nm if a2 == al
      # 演出型態的圖組缺檔時，遊戲依序改用 Z3_、ZG_、Z2_、Z1_ 的同名圖（同「圖片缺檔保護」的順序）
      # 實際型態的圖：換圖後的檔名；該系列沒有這張圖時（例：Z2 戰鬥服）用原檔名
      stem = a2[3..-1]
      [al, nm].uniq.each do |n1|
        ["", "Z3_", "ZG_", "Z2_", "Z1_"].each do |p|
          a3 = (p == "" ? a2 : p + stem)
          cn = KAD_ENH::FORM_SHEET46_PFX + n1 + KAD_ENH::FORM_SHEET46_MID + a3
          return cn if KAD_ENH.satan_pic_ok?(cn)
        end
      end
    rescue StandardError
      KAD_ENH.form_sheet46_busy = false
    end
    nm
  end
end

#==============================================================================
# ■ 第六十一次：追加效果（使用者 11/10 指定）
#   1. 斷尾：克林「八岐蛇斬波」(67)、特蘭克斯「閃耀劍擊」(177)、「烈弧攻擊」(178)。
#      取消斷尾：琪琪「氣功爆彈」(103)、「超級氣功爆彈」(104)、「殘像氣功爆彈」(108)、組合技「不可能躲開噠！」(744)。
#      特蘭克斯「劍擊」(172) 原版就有斷尾，不變。
#   2. 強制束縛 2 回合（命中就束縛，不看卡片）：龜仙人「萬國驚天掌」(228)。
#      原本的流派一致束縛照常另外計算後相加（卡片流派一致時共 3 回合）。
#      天津飯「四身拳」(82)：改為「必中＋束縛」（束縛同餃子超能力：1 回合，卡片流派一致再 +1）；
#      「四身拳氣功炮」(84)：改為「必中＋25％束縛」（原 15％）。（使用者 11/11 更正）
#   3. 組合技繼承成員招式的追加效果（成員實際所出招式，撒旦頂替時為被頂替者那一招）：
#      束縛（超能力）、束縛（太陽拳）、流派一致的束縛、機率束縛、斷尾、強制束縛 2 回合。
#      組合技本身已有的同一種效果不重複計算；不同招式的束縛各自計算後相加（同一種效果來自兩招時也各算一次）。
#      「流派一致」：組合技發動者的卡片流派，與任一組合技成員的流派相同即算一致。
#      機率束縛的機率用該成員招式的機率。必中：會用到的組合技原本都已必中，不用另外處理。
#   4. 必殺技說明的追加效果：列出以上效果（萬國驚天掌顯示「強制束縛2回合」與「流派一致的束縛」兩行；
#      組合技選單的說明列出該寫法繼承來的效果）。
#   撒旦學會的同編號招式效果相同；沒有敵人使用這幾個編號的招式（已核對敵人資料）。
#==============================================================================
module KAD_ENH
  TAIL61_SKILLS = [67, 177, 178]
  TAIL61_ELEM = 25
  FORCE61_SKILLS = [228]
  # 追加屬性：招式 => 屬性；機率：招式 => 機率（％）
  ELEM61_ADD = {82 => [12, 29]}
  # 取消斷尾：琪琪「氣功爆彈」(103)、「超級氣功爆彈」(104)、「殘像氣功爆彈」(108)、組合技「不可能躲開噠！」(744)（使用者 11/11 指定）
  #   （「不要欺負媽媽！」「媽媽由我來保護！」「不要緊吧 琪琪！？」「殘像霰彈波」的斷尾是從這幾招繼承的，跟著取消）
  ELEM61_DEL = {103 => [25], 104 => [25], 108 => [25], 744 => [25]}
  VAR61 = {84 => 25}
  FORCE61_TURN = 2
  FORCE61_TEXT = "強制束縛2回合"
  INHERIT61_ELEMS = [12, 14, 13, 61, 25]

  # 招式資料加上斷尾屬性（每份 $data_skills 都檢查；重複呼叫不會重複加）
  def self.tail61_install
    return if $data_skills == nil
    add = {}
    TAIL61_SKILLS.each { |sid| add[sid] = [TAIL61_ELEM] }
    ELEM61_ADD.each { |sid, l| add[sid] = (add[sid] || []) + l }
    add.each do |sid, l|
      sk = $data_skills[sid]
      next if sk == nil
      el = sk.element_set
      nl = l.reject { |e| el.include?(e) }
      next if nl.empty?
      sk.element_set = (el + nl).sort
    end
    ELEM61_DEL.each do |sid, l|
      sk = $data_skills[sid]
      next if sk == nil
      next if (sk.element_set & l).empty?
      sk.element_set = sk.element_set - l
    end
    VAR61.each do |sid, v|
      sk = $data_skills[sid]
      sk.variance = v if sk != nil
    end
  rescue StandardError
  end

  class << self
    alias_method :kad_enh_install57_61, :install57 unless method_defined?(:kad_enh_install57_61)
    def install57(*args)
      r = kad_enh_install57_61(*args)
      tail61_install
      r
    end
  end

  def self.skill61_elems(sid)
    sk = ($data_skills == nil ? nil : $data_skills[sid.to_i])
    (sk == nil or !sk.element_set.is_a?(Array)) ? [] : sk.element_set
  rescue StandardError
    []
  end

  # 組合技從成員招式繼承的效果：[[招式, 屬性], ...]（組合技本身已有的屬性不算）
  def self.inherit61(combo_sid, tec)
    out = []
    return out unless tec.is_a?(Array)
    own = skill61_elems(combo_sid)
    tec.each do |t|
      next if t.to_i <= 0 or t.to_i == combo_sid.to_i
      (skill61_elems(t) & INHERIT61_ELEMS).each { |e| out.push([t.to_i, e]) unless own.include?(e) }
    end
    out
  end

  # 強制束縛的次數（招式本身＋組合技成員招式）
  def self.force61_count(sid, tec)
    n = (FORCE61_SKILLS.include?(sid.to_i) ? 1 : 0)
    if tec.is_a?(Array)
      tec.each { |t| n += 1 if t.to_i != sid.to_i and FORCE61_SKILLS.include?(t.to_i) }
    end
    n
  end

  # 說明欄的追加效果各行（與原版文字相同的寫法）
  def self.help61_lines(sid, tec)
    own = skill61_elems(sid)
    inh = inherit61(sid, tec)
    lines = []
    flag = false
    lines.push("必中") if own.include?(29)
    src = lambda { |e| (own.include?(e) ? [sid] : []) + inh.select { |t, x| x == e }.map { |t, x| t } }
    [12, 14].each do |e|
      src.call(e).each do
        lines.push("束縛")
        lines.push("流派一致的加強束縛")
        flag = true
      end
    end
    force61_count(sid, tec).times do
      lines.push(FORCE61_TEXT)
      flag = true
    end
    src.call(13).each do
      lines.push("流派一致的束縛")
      flag = true
    end
    src.call(61).each do |t|
      v = ($data_skills[t] == nil ? 0 : $data_skills[t].variance.to_i)
      lines.push(v.to_s + (flag ? "％加強束縛" : "％束縛"))
    end
    lines.push("斷尾") if !src.call(25).empty?
    # 同樣文字重複時合併成「×次數」
    res = []
    lines.each do |l|
      if res.last != nil and res.last[0] == l
        res.last[1] += 1
      else
        res.push([l, 1])
      end
    end
    res.map { |l, n| n > 1 ? l + "×" + n.to_s : l }
  rescue StandardError
    nil
  end

  # 原版說明欄依屬性印出的行數：用來決定暫時要用哪些屬性讓原版印出剛好的行數
  HELP61_SETS = [[], [29], [29, 13], [29, 13, 61], [29, 13, 61, 25], [29, 12, 13, 61], [29, 12, 13, 61, 25],
                 [29, 12, 14, 13, 61], [29, 12, 14, 13, 61, 25]]
  @help61 = nil
  class << self
    attr_accessor :help61, :help61_widen
  end

  # 說明欄開始：需要改寫時，暫時換掉屬性（只在畫說明欄的這段時間），回傳還原用資料
  def self.help61_begin(sid, tec)
    @help61 = nil
    return nil if $data_skills == nil or $data_skills[sid.to_i] == nil
    sk = $data_skills[sid.to_i]
    lines = help61_lines(sid, tec)
    return nil if lines == nil or lines.empty?
    # 與原版印出的內容完全相同就不動
    orig = help61_orig(sid)
    return nil if orig == lines
    lines = lines[0, HELP61_SETS.size - 1]
    keep = [sk, sk.element_set, sk.variance]
    # 追加效果以外的屬性（小技／大技等）保留，只換追加效果的屬性
    sk.element_set = ((sk.element_set - [29, 12, 14, 13, 61, 25]) + HELP61_SETS[lines.size]).sort
    sk.variance = 100
    @help61 = {:lines => lines, :i => -1}
    keep
  rescue StandardError
    @help61 = nil
    nil
  end

  def self.help61_end(keep)
    @help61 = nil
    @help61_widen = nil
    if keep != nil
      keep[0].element_set = keep[1]
      keep[0].variance = keep[2]
    end
  rescue StandardError
  end

  # 原版會印出的行（未改寫的招式）
  def self.help61_orig(sid)
    el = skill61_elems(sid)
    lines = []
    flag = false
    lines.push("必中") if el.include?(29)
    if el.include?(12)
      lines.push("束縛"); lines.push("流派一致的加強束縛"); flag = true
    end
    if el.include?(14)
      lines.push("束縛"); lines.push("流派一致的加強束縛"); flag = true
    end
    if el.include?(13)
      lines.push("流派一致的束縛"); flag = true
    end
    if el.include?(61)
      v = $data_skills[sid.to_i].variance.to_i
      lines.push(v.to_s + (flag ? "％加強束縛" : "％束縛"))
    end
    lines.push("斷尾") if el.include?(25)
    lines
  rescue StandardError
    []
  end

  # 原版說明欄每印一個字串時呼叫：「・追加效果」之後的各行換成要顯示的文字
  def self.help61_text(mozi)
    h = @help61
    return mozi if h == nil
    if mozi == "・追加效果"
      h[:i] = 0
      return mozi
    end
    i = h[:i]
    return mozi if i < 0 or i >= h[:lines].size
    h[:i] = i + 1
    t = h[:lines][i]
    # 原版依原字串長度截取，文字比原字串長時放寬
    @help61_widen = 16 * t.split(//u).size
    t
  rescue StandardError
    mozi
  end
end

class Bitmap
  if (method_defined?(:blt) or private_method_defined?(:blt)) and !(method_defined?(:kad_enh_blt_help61) or private_method_defined?(:kad_enh_blt_help61))
  alias_method :kad_enh_blt_help61, :blt
    def blt(x, y, src_bitmap, src_rect, *args)
      w = KAD_ENH.help61_widen
      if w != nil and src_bitmap.equal?($tec_mozi) and !src_rect.nil?
        KAD_ENH.help61_widen = nil
        src_rect = Rect.new(src_rect.x, src_rect.y, w, src_rect.height) if w > src_rect.width
      end
      kad_enh_blt_help61(x, y, src_bitmap, src_rect, *args)
    end
  end
end

class Scene_Db_Battle_Anime
  if (method_defined?(:chk_battle_damage) or private_method_defined?(:chk_battle_damage)) and !(method_defined?(:kad_enh_cbd_bind61) or private_method_defined?(:kad_enh_cbd_bind61))
    alias_method :kad_enh_cbd_bind61, :chk_battle_damage
    def chk_battle_damage(*args)
      r = kad_enh_cbd_bind61(*args)
      begin
        kad61_after_hit if @attackcourse == 0 and @attack_hit == true
      rescue StandardError
      end
      r
    end
  end

  # 我方出招命中後：強制束縛、組合技繼承的效果
  def kad61_after_hit
    return unless $cha_set_action.is_a?(Array) and $ene_stop_num.is_a?(Array)
    ch = @chanum.to_i
    sid = $cha_set_action[ch].to_i - 10
    return if sid <= 0
    i = @enenum.to_i
    return if i < 0 or !$ene_stop_num[i].is_a?(Integer)
    tec = nil
    mem = []
    if @scombo_flag == true and @btl_ani_scombo_flag_tec.is_a?(Array)
      tec = @btl_ani_scombo_flag_tec
      mem = (@btl_ani_scombo_cha.is_a?(Array) ? @btl_ani_scombo_cha : [])
    end
    add = KAD_ENH.force61_count(sid, tec) * KAD_ENH::FORCE61_TURN
    if tec != nil
      inh = KAD_ENH.inherit61(sid, tec)
      unless inh.empty?
        styles = mem.map { |c| ($game_actors[c.to_i].class_id - 1 rescue nil) }.compact
        cards = []
        for x in 0..$Cardmaxnum.to_i
          cards.push($cardi[x]) if $cardset_cha_no[x] == ch
        end
        tail = false
        inh.each do |t, e|
          case e
          when 12   # 超能力：每張卡片 +1，流派一致再 +1（同原版）
            cards.each { |c| add += STOP_TURN; add += STOP_TURN if styles.include?(c) }
          when 14   # 太陽拳
            cards.each { add += STOP_TURN }
          when 13   # 流派一致的束縛
            cards.each { |c| add += STOP_TURN if styles.include?(c) }
          when 61   # 機率束縛（成員招式的機率）
            k = $data_skills[t].variance.to_i
            if rand(100) + 1 < k
              add += 1
              $tmp_run_hit_skill << 706 if $tmp_run_hit_skill.is_a?(Array)
            end
          when 25
            tail = true
          end
        end
        if tail and $battleenemy.is_a?(Array)
          # 斷尾（同原版）
          $battleenemy[i] = 12 if $battleenemy[i] == 26
          $battleenemy[i] = 233 if $battleenemy[i] == 222
          $battleenemy[i] = 59 if $battleenemy[i] == 70
        end
      end
    end
    $ene_stop_num[i] += add if add > 0
  end
end

# 必殺技說明（戰鬥中選招、組合技選單）
class Scene_Db_Battle
  if (method_defined?(:output_tec_help) or private_method_defined?(:output_tec_help)) and !(method_defined?(:kad_enh_output_tec_help61) or private_method_defined?(:kad_enh_output_tec_help61))
    alias_method :kad_enh_output_tec_help61, :output_tec_help
    def output_tec_help(*args)
      keep = nil
      begin
        sid = $game_actors[$partyc[@@battle_cha_cursor_state]].skills[$MenuCursorState + @tecput_page * @tecput_max].id
        keep = KAD_ENH.help61_begin(sid, nil)
      rescue StandardError
        keep = nil
      end
      begin
        kad_enh_output_tec_help61(*args)
      ensure
        KAD_ENH.help61_end(keep)
      end
    end
  end
  if (method_defined?(:output_mozi) or private_method_defined?(:output_mozi)) and !(method_defined?(:kad_enh_output_mozi61) or private_method_defined?(:kad_enh_output_mozi61))
    alias_method :kad_enh_output_mozi61, :output_mozi
    def output_mozi(mozi, *args)
      kad_enh_output_mozi61(KAD_ENH.help61_text(mozi), *args)
    end
  end
end

class Scene_Db_Scombo_Menu
  if (method_defined?(:output_tec_help) or private_method_defined?(:output_tec_help)) and !(method_defined?(:kad_enh_output_tec_help61) or private_method_defined?(:kad_enh_output_tec_help61))
    alias_method :kad_enh_output_tec_help61, :output_tec_help
    def output_tec_help(sel_tecid, *args)
      keep = nil
      begin
        tec = nil
        x = @scombo_cha_no[@cursor_scombo_select + @tecput_page * @tecput_max]
        tec = $scombo_flag_tec[x] if x.is_a?(Integer) and $scombo_no[x].to_i == sel_tecid.to_i
        keep = KAD_ENH.help61_begin(sel_tecid, tec)
      rescue StandardError
        keep = nil
      end
      begin
        kad_enh_output_tec_help61(sel_tecid, *args)
      ensure
        KAD_ENH.help61_end(keep)
      end
    end
  end
  if (method_defined?(:output_mozi) or private_method_defined?(:output_mozi)) and !(method_defined?(:kad_enh_output_mozi61) or private_method_defined?(:kad_enh_output_mozi61))
    alias_method :kad_enh_output_mozi61, :output_mozi
    def output_mozi(mozi, *args)
      kad_enh_output_mozi61(KAD_ENH.help61_text(mozi), *args)
    end
  end
end

#==============================================================================
# ■ 第六十一次：新組合技「精神四身拳」(906)、「念力四身拳」(907)；
#   「精神四身拳」「超能力四身拳」「念力四身拳」依章節用該章節的圖演出（使用者 11/11 指定）
#   資料比照「超能力四身拳」：基礎值＝成員招式基礎傷害總和，必中＋束縛，敵方全體攻擊，一開始解鎖，撒旦可頂替。
#   演出：
#     精神四身拳：餃子飛入、精神攻擊（飛到敵人身邊攻擊）→ 天津飯飛入、四身拳 →
#                 敵人在精神攻擊的狀態（衝擊波線條、餃子在敵人身旁）下被飛來的四身拳擊中。
#     念力四身拳：餃子飛入、念力（到特殊大圖）→ 天津飯飛入、四身拳 →
#                 敵人在念力震動的狀態（超能力的線條、敵人振動）下被飛來的四身拳擊中。
#   章節：Z1 用 Z1 圖、Z2 用 Z2 圖、Z3 以後用 Z3 圖。該段沒有該章節的演出時用 Z3 版
#         （餃子的念力只有 Z3 版：Z1／Z2 章節念力用 Z3 版，四身拳用該章節版，使用者指定）。
#         Z1／Z2 的收尾用該章節四身拳原本的敵人畫面（天津飯們飛到敵人身前擊中），再加上精神攻擊／超能力的狀態。
#         撒旦頂替的組合技一律用 Z3 版（撒旦只有 Z3 版的圖）。
#         精神攻擊的狀態：餃子停在敵人身旁；撒旦頂替時改用撒旦必殺技圖第 8 列的姿勢（使用者指定）。
#   全體攻擊第 2 個敵人起只播收尾（敵人畫面）。
#==============================================================================
module KAD_ENH
  YON61_COMBOS = {
    906 => ["精神四身拳", [9, 8], [93, 82], [12], nil],
    907 => ["念力四身拳", [9, 8], [94, 82], [12], nil]
  }
  YON61_COMBOS.each do |no, v|
    NEW57_COMBOS[no] = v
    COMBO_TW[no] = v[0]
    MENU_SKILL_TW[no] = v[0]
    LEVEL_IDS.push(no) unless LEVEL_IDS.include?(no)
  end
  @combo_tw_inst = nil

  MENTAL61_SATAN_ROW = 8
  # 各章節四身拳：圖樣 => 敵人畫面開始的格（Z1 182、Z2 1182）
  YON61_ENEMY = {182 => 192, 1182 => 227}
  # 各章節超能力：集氣結束的格（同 Z3 的「正面集氣」到第 119 格）
  PSY61_CUT = {192 => 126, 1192 => 119}

  # Z3 版（同超能力四身拳）
  YON61_Z3_PSY = ct57_final(92, 2182, {:psy => true, :shake => true, :yon => true, :n => 31})
  YON61_Z3_MENTAL = ct57_final(92, 2182, {:mental => true, :yon => true, :n => 31})
  YON61_Z3_TIEN = [92, {:mem => 1, :cut => {2182 => 341}, :sid => 82}]
  SEQ57[916] = {:full => [CT57_ATK, YON61_Z3_TIEN, YON61_Z3_MENTAL], :short => [YON61_Z3_MENTAL]}
  SEQ57[917] = {:full => [CT57_KIN, YON61_Z3_TIEN, YON61_Z3_PSY], :short => [YON61_Z3_PSY]}

  # Z1／Z2 版：天津飯四身拳整段照該章節原版，敵人畫面加上狀態
  def self.yon61_tien(s, ovl, extra)
    [92, {:mem => 1, :ser => s, :ovl => ovl, :ovl_from => YON61_ENEMY, :sid => 82}.update(extra)]
  end

  def self.yon61_series(ovl)
    h = {}
    [0, 1].each do |s|
      first = yield(s)
      h[s] = {:full => [first, yon61_tien(s, ovl, {})],
              :short => [yon61_tien(s, ovl, {:skipfly => true, :from => YON61_ENEMY})]}
    end
    h
  end
  # 超能力四身拳（標籤 901）
  SEQ57[901][:series] = yon61_series(:psy) { |s| [102, {:mem => 0, :ser => s, :cut => PSY61_CUT, :sid => 92}] }
  # 精神四身拳（916）：精神攻擊各章節共用圖樣 193，圖依章節
  SEQ57[916][:series] = yon61_series(:mental) { |s| [103, {:mem => 0, :ser => s, :cut => {193 => 134}, :sid => 93}] }
  # 念力四身拳（917）：念力只有 Z3 版
  SEQ57[917][:series] = yon61_series(:psy) { |s| CT57_KIN }

  class << self
    # 依章節選演出（Z3 以後、撒旦頂替時用原本的 Z3 版）
    alias_method :kad_enh_seq57_chain61, :seq57_chain unless method_defined?(:kad_enh_seq57_chain61)
    def seq57_chain(scene, label)
      spec = SEQ57[label]
      if spec.is_a?(Hash) and spec[:series].is_a?(Hash) and scene.instance_variable_get(:@kad_chain) == nil
        p = $btl_progress.to_i
        p = 2 if p > 2
        p = 0 if p < 0
        alt = spec[:series][p]
        mem = scene.instance_variable_get(:@btl_ani_scombo_cha)
        sat = (mem.is_a?(Array) and mem.map { |c| c.to_i }.include?(SATAN))
        if alt != nil and !sat
          SEQ57[label] = alt
          begin
            return kad_enh_seq57_chain61(scene, label)
          ensure
            SEQ57[label] = spec
          end
        end
      end
      kad_enh_seq57_chain61(scene, label)
    end

    # 段落指定了章節（:ser）且該章節有這段演出：用該章節的演出
    alias_method :kad_enh_anim_progress61, :anim_progress unless method_defined?(:kad_enh_anim_progress61)
    def anim_progress(p, label)
      begin
        o = seq57_opt(cur_scene)
        if o.is_a?(Hash) and o[:ser].is_a?(Integer) and ANIM_LABELS[o[:ser]][label]
          return o[:ser]
        end
      rescue StandardError
      end
      kad_enh_anim_progress61(p, label)
    end
  end
end

class Scene_Db_Battle_Anime
  # 精神攻擊的狀態：餃子在敵人身旁（同精神攻擊敵人畫面的最後姿勢）
  def kad61_draw_mental
    mem = (@btl_ani_scombo_cha.is_a?(Array) ? @btl_ani_scombo_cha : [])
    c = mem[0].to_i
    return if c == 0
    if c == KAD_ENH::SATAN
      # 撒旦頂替：必殺技圖第 8 列（蹲低、雙手往前的姿勢，使用者 11/11 指定）；
      # 用 1:1 複製圖貼上，不經過撒旦圖的列替換（巨大型態的 192 格圖縮成一般大小）
      kad59_draw_zan(c, 382, 112, KAD_ENH::MENTAL61_SATAN_ROW)
      return
    end
    nm = set_battle_character_name(c, 1)
    pic = Cache.picture(nm)
    @back_window.contents.blt(382, 112, pic, Rect.new(0, 96 * 5, 96, 96)) if pic.height >= 96 * 6
  rescue StandardError
  end

  if (method_defined?(:anime_pattern) or private_method_defined?(:anime_pattern)) and !(method_defined?(:kad_enh_anime_pattern_yon61) or private_method_defined?(:kad_enh_anime_pattern_yon61))
  alias_method :kad_enh_anime_pattern_yon61, :anime_pattern
    def anime_pattern(n, *args)
      ov = nil
      begin
        o = KAD_ENH.seq57_opt(self)
        if o.is_a?(Hash) and o[:ovl] != nil and o[:ovl_from].is_a?(Hash)
          fr = o[:ovl_from][n]
          ov = o[:ovl] if fr != nil and @battle_anime_frame > fr
        end
        # 敵人畫面不帶前一段（念力的特殊大圖等）的發動畫面背景
        @tec_output_back_no = 0 if ov != nil
        if ov == :psy
          # 超能力（該章節超能力敵人畫面的線條）＋敵人振動
          back_anime_pattern 9
          @gx = ((@battle_anime_frame % 4) < 2 ? 4 : -4)
        elsif ov == :mental
          back_anime_pattern 1
          kad61_draw_mental
        end
      rescue StandardError
        ov = nil
      end
      r = kad_enh_anime_pattern_yon61(n, *args)
      @gx = 0 if ov == :psy and r.is_a?(Integer) and @battle_anime_result.is_a?(Integer) and r > @battle_anime_result
      r
    end
  end
end

#==============================================================================
# ■ 第六十二次（使用者 11/12 指定）
#   1. 組合技「殘像霰彈波」：琪琪、龜仙人同時飛入，一前一後（發招的人在前、搭檔在後），
#      之後的分身、發射、敵人畫面照第六十一次。
#   2. 克林「表現地球最強給老婆看！」(68) 追加「斷尾」。
#   3. 串連演出從中途起播的段落（超激魔．狼．鶴等），敵人位置改回原版在那一格的位置
#      （之前前一段停在敵人畫面時，敵人會留在畫面中央，蓋在後面成員的出招畫面上，打大猿時特別明顯）。
#   4. 組合技有大猿／巨大化成員時，同場一般成員的縮小倍率 0.25 → 0.35（使用者 11/12 指定，所有這類組合技）。
#==============================================================================
module KAD_ENH
  # ── 4. 組合技有巨大成員時一般成員的縮小倍率
  remove_const(:COMBO_NORMAL_RATE45) if const_defined?(:COMBO_NORMAL_RATE45)
  COMBO_NORMAL_RATE45 = 0.35

  # ── 3. 中途起播時的敵人位置：{[圖樣, 起播格] => [敵人 x（nil＝不改）, 敵人 y]}
  #   y＝-200 為原版「敵人在畫面外」；數值是各招式單獨施展時，原版在這一格的敵人位置。
  FROM62_ENEPOS = {
    [2139, 251] => [nil, -200],    # 激烈光彈（超激魔．狼．鶴）
    [2174, 354] => [nil, -200],    # 超級操氣彈（超激魔．狼．鶴）
    [2174, 129] => [nil, -200],    # 超級操氣彈（標籤 910）
    [2195, 200] => [nil, -200],    # 標籤 910 的第 5 段
    [1135, 90] => [nil, -200],     # 標籤 888 的第 4 段
    [2173, 129] => [nil, -200],    # 標籤 888 的第 5 段
    [2175, 510] => [704, 120]      # 新狼牙風風拳後段（標籤 909）
  }

  # ── 2. 斷尾
  ELEM62_ADD = {68 => [25]}
  class << self
    alias_method :kad_enh_install57_62, :install57 unless method_defined?(:kad_enh_install57_62)
    def install57(*a)
      r = kad_enh_install57_62(*a)
      begin
        ELEM62_ADD.each do |sid, l|
          sk = $data_skills[sid]
          next if sk == nil
          l.each { |e| sk.element_set.push(e) unless sk.element_set.include?(e) }
        end
      rescue StandardError => e
        log("第六十二次斷尾設定失敗 " + e.message.to_s) rescue nil
      end
      r
    end
  end

  # ── 1. 殘像霰彈波：同時飛入
  ZAN62_DIST = 112               # 搭檔跟在發招者後方的距離
  ZAN62_LABEL = ZAN59_COMBO + 10
  # 發招者＝成員 0（龜仙人位置）／成員 1（琪琪位置）時的段落
  ZAN62_PLAN = {
    0 => [zan59_final(236, 1326, {:mem => 0, :sid => 226, :keepfly => true, :combo => true, :noenemy => true, :pair => 1}),
          zan59_final(236, 1326, {:mem => 0, :sid => 226, :combo => true, :eonly => true})],
    1 => [zan59_final(113, 1203, {:mem => 1, :sid => 103, :keepfly => true, :combo => true, :noenemy => true, :pair => 0}),
          zan59_final(236, 1326, {:mem => 0, :sid => 226, :combo => true, :eonly => true})]
  }
  SEQ57[ZAN62_LABEL] = {:full => ZAN62_PLAN[0], :short => SEQ57[ZAN62_LABEL][:short]}

  class << self
    alias_method :kad_enh_seq57_chain62, :seq57_chain unless method_defined?(:kad_enh_seq57_chain62)
    def seq57_chain(scene, label)
      if label == ZAN62_LABEL and scene.instance_variable_get(:@kad_chain) == nil
        spec = SEQ57[label]
        begin
          mem = scene.instance_variable_get(:@btl_ani_scombo_cha)
          me = $partyc[scene.instance_variable_get(:@chanum).to_i]
          i = (mem.is_a?(Array) ? mem.index(me) : nil)
          i = 0 if i == nil or ZAN62_PLAN[i] == nil
          scene.instance_variable_set(:@kad62_pair_pos, nil)
          scene.instance_variable_set(:@kad62_pair_v, nil)
          scene.instance_variable_set(:@kad62_cap_prev, nil)
          SEQ57[label] = {:full => ZAN62_PLAN[i], :short => spec[:short]}
          return kad_enh_seq57_chain62(scene, label)
        ensure
          SEQ57[label] = spec
        end
      end
      kad_enh_seq57_chain62(scene, label)
    end
  end
end

# 記錄發招者這一格實際畫在哪裡（最外層，座標是演出本身指定的位置）
class Bitmap
  unless method_defined?(:kad_enh_blt_zan62)
    alias_method :kad_enh_blt_zan62, :blt
    def blt(x, y, src, rect, *a)
      c = nil
      begin
        c = $kad62_cap
        if c != nil and c[:in] != true and c[:dst].equal?(self) and (src.equal?(c[:pic][0]) or src.equal?(c[:pic][1]))
          c[:hit] = [x, y, rect.y, rect.height, (src.equal?(c[:pic][1]) ? 1 : 0)]
        else
          c = nil
        end
      rescue StandardError
        c = nil
      end
      return kad_enh_blt_zan62(x, y, src, rect, *a) if c == nil
      # 巨大型態等在內層改用放大貼圖的，不再重複記錄
      c[:in] = true
      begin
        kad_enh_blt_zan62(x, y, src, rect, *a)
      ensure
        c[:in] = false
      end
    end
  end
  if (method_defined?(:stretch_blt) or private_method_defined?(:stretch_blt)) and !method_defined?(:kad_enh_stretch_blt_zan62)
    alias_method :kad_enh_stretch_blt_zan62, :stretch_blt
    def stretch_blt(dr, src, sr, *a)
      begin
        c = $kad62_cap
        if c != nil and c[:dst].equal?(self) and (src.equal?(c[:pic][0]) or src.equal?(c[:pic][1]))
          if c[:in] == true
            # 內層（巨大型態放大、組合技有巨大成員時一般成員縮小）實際的縮放倍率
            c[:scale] = dr.width.to_f / sr.width.to_f if sr.width.to_i > 0
          else
            c[:hit] = [dr.x, dr.y, sr.y, sr.height, (src.equal?(c[:pic][1]) ? 1 : 0), dr.width, dr.height, sr.width]
          end
        end
      rescue StandardError
      end
      kad_enh_stretch_blt_zan62(dr, src, sr, *a)
    end
  end
end

class Scene_Db_Battle_Anime
  if (method_defined?(:anime_pattern) or private_method_defined?(:anime_pattern)) and !(method_defined?(:kad_enh_anime_pattern_zan62) or private_method_defined?(:kad_enh_anime_pattern_zan62))
  alias_method :kad_enh_anime_pattern_zan62, :anime_pattern
    def anime_pattern(n, *args)
      o = nil
      if n == 31 or n == 32
        begin
          o = KAD_ENH.seq57_opt(self)
          o = nil unless o.is_a?(Hash) and o[:pair] != nil
        rescue StandardError
          o = nil
        end
      end
      return kad_enh_anime_pattern_zan62(n, *args) if o == nil
      mem = (@btl_ani_scombo_cha.is_a?(Array) ? @btl_ani_scombo_cha : [])
      me = mem[o[:mem]].to_i
      pt = mem[o[:pair]].to_i
      begin
        $kad62_cap = {:dst => @back_window.contents,
                      :pic => [Cache.picture(set_battle_character_name(me, 0)), Cache.picture(set_battle_character_name(me, 1))],
                      :hit => nil}
      rescue StandardError
        $kad62_cap = nil
      end
      r = nil
      begin
        r = kad_enh_anime_pattern_zan62(n, *args)
      ensure
        cap = $kad62_cap
        $kad62_cap = nil
        kad62_draw_pair(pt, cap) if cap != nil and pt != 0
      end
      r
    end
  end

  # 搭檔：沿發招者移動方向跟在後方 ZAN62_DIST 的位置，用同一列的姿勢
  def kad62_draw_pair(pt, cap)
    h = cap[:hit]
    return if h == nil
    x, y, ry, rh, t, dw, dh, sw = h
    prev = @kad62_cap_prev
    @kad62_cap_prev = [x, y, t]
    v = @kad62_pair_v
    if prev != nil and prev[2] == t and (prev[0] != x or prev[1] != y)
      v = [x - prev[0], y - prev[1], t]
    elsif v != nil and v[2] != t
      v = nil
    end
    v = [(t == 1 ? 1 : -1), 0, t] if v == nil   # 換畫面的第 1 格：發動畫面往右飛、戰鬥畫面往左
    @kad62_pair_v = v
    d = Math.sqrt(v[0] * v[0] + v[1] * v[1])
    d = 1.0 if d == 0
    # 距離：發招者被縮小時同比例縮短；發招者或搭檔是巨大型態時各多拉開半個身位
    sc = (cap[:scale].is_a?(Float) ? cap[:scale] : 1.0)
    dist = KAD_ENH::ZAN62_DIST * (sc < 1.0 ? sc : 1.0)
    dist += 48 if sc > 1.0
    big = (KAD_ENH.big_form?(pt) rescue false)
    dist += 48 if big
    px = (x - dist * v[0] / d).round
    py = (y - dist * v[1] / d).round
    @kad62_pair_pos = [px, py]
    pic = Cache.picture(set_battle_character_name(pt, t))
    cell = (pic.width >= 192 ? 192 : 96)
    row = (rh.to_i > 0 ? ry.to_i / rh.to_i : 0)
    return if pic.height < cell * (row + 1)
    src = Rect.new(0, cell * row, cell, cell)
    if dw != nil
      # 原版直接縮放貼上的段落：搭檔照同樣大小
      @back_window.contents.stretch_blt(Rect.new(px, py, dw, dh), pic, src)
    elsif cell == 192
      @back_window.contents.blt(px - 48, py - 48, pic, src)
    else
      # 照一般貼圖流程：巨大型態照常放大、組合技有巨大成員時一般成員照常縮小（使用者 11/12 指定維持應有比例）
      @back_window.contents.blt(px, py, pic, src)
    end
  rescue StandardError => e
    KAD_ENH.log("殘像霰彈波搭檔飛入出錯：" + e.message.to_s) rescue nil
  end
end

#==============================================================================
# ■ 第六十三次（使用者 11/13 指定）：F5 修改選單改配色
#   各章節視窗底色都是淺色系（米色、粉色、黃色），原本白色文字很難看清楚：
#   ・一般文字：深藍　・說明列：深紅　・頁面標題：黑色　・有效數值「→」：深綠
#   ・鎖定的數值：亮橘
#   ・游標：改畫透明螢光黃綠框（原本視窗圖檔的游標是白色，在淺色底上不明顯）
#   ・文字不加陰影（深色字加陰影會糊）
#==============================================================================
class KadEnhMenu
  F5C_NORMAL = Color.new(20, 36, 110)        # 深藍
  F5C_HELP = Color.new(150, 20, 20)          # 深紅
  F5C_TITLE = Color.new(0, 0, 0)             # 黑
  F5C_EFF = Color.new(0, 110, 40)            # 深綠
  F5C_LOCK = Color.new(255, 110, 0)          # 亮橘
  F5C_CUR = Color.new(190, 255, 0, 110)      # 螢光黃綠（半透明）
  F5C_CUR_LINE = Color.new(110, 190, 0, 255) # 游標外框

  alias_method :kad_enh_init63, :initialize unless method_defined?(:kad_enh_init63) or private_method_defined?(:kad_enh_init63)
  def initialize(*a)
    @f5c_ready = false
    kad_enh_init63(*a)
    begin
      for w in [@help, @list, @main]
        next if w == nil
        w.contents.font.shadow = false if w.contents.font.respond_to?(:shadow=)
      end
      @f5c_ready = true
      refresh_all
    rescue StandardError => e
      KAD_ENH.log("F5 選單配色設定失敗：" + e.message.to_s) rescue nil
    end
  end

  def lock_color
    F5C_LOCK
  end

  # 透明螢光游標（畫在文字底下）
  def f5c_cursor(c, x, y, w, h)
    c.fill_rect(x, y, w, h, F5C_CUR)
    c.fill_rect(x, y, w, 2, F5C_CUR_LINE)
    c.fill_rect(x, y + h - 2, w, 2, F5C_CUR_LINE)
    c.fill_rect(x, y, 2, h, F5C_CUR_LINE)
    c.fill_rect(x + w - 2, y, 2, h, F5C_CUR_LINE)
  end

  alias_method :kad_enh_refresh_help63, :refresh_help unless method_defined?(:kad_enh_refresh_help63)
  def refresh_help
    return kad_enh_refresh_help63 unless @f5c_ready
    @help.contents.font.color = F5C_HELP
    kad_enh_refresh_help63
  end

  alias_method :kad_enh_refresh_list63, :refresh_list unless method_defined?(:kad_enh_refresh_list63)
  def refresh_list
    return kad_enh_refresh_list63 unless @f5c_ready
    c = @list.contents
    c.clear
    c.font.color = F5C_NORMAL
    f5c_cursor(c, 0, (@ci - @ctop) * 24, 138, 24) if @mode == :list
    for r in 0...ROWS
      i = @ctop + r
      break if i >= @entries.size
      e = @entries[i]
      mark = (e[0].is_a?(Integer) and $partyc.is_a?(Array) and $partyc.include?(e[0])) ? "★" : "　"
      mark = "◆" unless e[0].is_a?(Integer)
      c.draw_text(0, r * 24, 138, 24, mark + entry_name(e))
    end
    @list.cursor_rect.empty
    @list.active = (@mode == :list)
  end

  alias_method :kad_enh_refresh_main63, :refresh_main unless method_defined?(:kad_enh_refresh_main63)
  def refresh_main
    return kad_enh_refresh_main63 unless @f5c_ready
    c = @main.contents
    c.clear
    @main.cursor_rect.empty
    c.font.color = F5C_NORMAL
    if @mode == :list
      c.draw_text(0, 0, 438, 24, entry_name(@entries[@ci]))
      c.draw_text(0, 24, 438, 24, "按 Enter 進入")
      return
    end
    c.font.color = F5C_TITLE
    c.draw_text(0, 0, 438, 24, page_title)
    c.font.color = F5C_NORMAL
    list = rows
    if list.empty?
      c.draw_text(0, 24, 438, 24, "（沒有項目）")
      return
    end
    @ri = list.size - 1 if @ri >= list.size
    vis = ROWS - 1
    f5c_cursor(c, 0, (@ri - @rtop + 1) * 24, 438, 24) if @ri >= @rtop and @ri < @rtop + vis
    for r in 0...vis
      i = @rtop + r
      break if i >= list.size
      row = list[i]
      y = (r + 1) * 24
      locked = (row[:locked] != nil and row[:locked].call)
      c.font.color = (locked ? F5C_LOCK : F5C_NORMAL)
      if row[:get] == nil
        c.draw_text(0, y, 438, 24, row[:label])
        next
      end
      c.draw_text(0, y, 200, 24, row[:label])
      v = row[:get].call
      txt = (row[:choices] != nil and v == 0 and @page == :cards) ? "原版" : v.to_s + (row[:suffix] || "")
      c.draw_text(200, y, 130, 24, txt, 2)
      if row[:eff] != nil
        e = row[:eff].call
        if e != v
          c.font.color = F5C_EFF unless locked
          c.draw_text(334, y, 70, 24, "→" + e.to_s)
          c.font.color = (locked ? F5C_LOCK : F5C_NORMAL)
        end
      end
      c.draw_text(404, y, 34, 24, "鎖") if locked
    end
    c.font.color = F5C_NORMAL
    @main.active = true
  end
end

#==============================================================================
# ■ 第六十四次（使用者 11/15 指定）
#   1. 克林「表現地球最強給老婆看！」(68) 基礎傷害 800 → 1600（KI 維持 90）。
#      克林「八岐大蛇炮」(66) 基礎傷害 300 → 420（KI 維持 30）。
#   2. 新組合技「全彈發射」(908)：
#      ・任意 6 人同時出招（6 張卡片分給 6 個不同角色），每人出「自己當下型態招式中 KI 消耗第二高」的招式即發動。
#        KI 消耗第二高：當下招式清單的 KI（招式資料的 KI）由高到低取不重複的數值，第二個數值的招式都算；
#        只有一種 KI 數值時用那一種。
#      ・不限卡片（流派、星數）、一開始就能用；6 人都符合時優先於其他組合技。
#      ・基礎值＝6 人所出招式基礎傷害總和 × 1.5；敵方全體。
#      ・演出：發動者在前排先飛入 → 0.5 秒後中排 2 人 → 0.5 秒後後排 3 人 → 6 人一起集氣（界王拳龜派氣功的能量圈放大中間空洞，環繞 6 人）
#        → 各自用發射氣功波的姿勢，一起發射幾乎滿畫面的超大氣功彈（巴達克對弗力札那場的極大死亡球，紅色，方向改為飛向敵方）
#        → 敵人畫面：超大氣功彈飛來，遊戲中最大的「爆炸特大」。全體攻擊第 2 個敵人起只播敵人畫面。
#==============================================================================
module KAD_ENH
  # ── 1. 克林
  KURI64_SKILL = 68
  KURI64_DMG = 1600
  KURI64_MORE = {66 => 420}      # 八岐大蛇炮

  # ── 2. 全彈發射
  ZENDAN = 908
  ZENDAN_RATE = 1.5
  ZENDAN_N = 6
  # 列的成員與招式是佔位用（招式填組合技本身的編號，查表不會落空，也不會被一般判定比對到）
  NEW57_COMBOS[ZENDAN] = ["跨界．無限自由．全彈發射！！", Array.new(ZENDAN_N, 0), Array.new(ZENDAN_N, ZENDAN), [], nil]
  # 第六十七次改名（使用者 11/17 指定；14 字，組合技一覽清單剛好放得下）
  COMBO_TW[ZENDAN] = "跨界．無限自由．全彈發射！！"
  MENU_SKILL_TW[ZENDAN] = "跨界．無限自由．全彈發射！！"
  LEVEL_IDS.push(ZENDAN) unless LEVEL_IDS.include?(ZENDAN)
  @combo_tw_inst = nil

  class << self
    alias_method :kad_enh_install57_64, :install57 unless method_defined?(:kad_enh_install57_64)
    def install57(*a)
      r = kad_enh_install57_64(*a)
      begin
        sk = $data_skills[KURI64_SKILL]
        sk.base_damage = KURI64_DMG if sk != nil
        KURI64_MORE.each { |sid, d| $data_skills[sid].base_damage = d if $data_skills[sid] != nil }
        z = $data_skills[ZENDAN]
        z.base_damage = 0 if z != nil   # 實際基礎值在出招時依 6 人的招式計算
      rescue StandardError => e
        log("第六十四次資料設定失敗 " + e.message.to_s) rescue nil
      end
      r
    end

    # 全彈發射的基礎值：6 人招式總和 × 1.5
    alias_method :kad_enh_combo_base64, :combo_base54 unless method_defined?(:kad_enh_combo_base64)
    def combo_base54(scene)
      r = kad_enh_combo_base64(scene)
      begin
        if r != nil and r[0] != nil and r[0].id == ZENDAN
          r = [r[0], (r[1].to_i * ZENDAN_RATE).round]
        end
      rescue StandardError
      end
      r
    end
  end

  # 比較用的 KI 消耗：招式資料的 KI（撒旦承襲的招式減半，同遊戲規則）。
  #   不用遊戲的 get_mp_cost：它會用到該角色在隊伍中的位置（不在隊伍就出錯），
  #   還會擲「湧出的力量」的亂數並改動旗標，判定時不能有這些副作用（第六十五次修正）。
  def self.zendan_cost(c, sid)
    sk = $data_skills[sid]
    return 0 if sk == nil
    v = sk.mp_cost.to_i
    v = (v + 1) / 2 if c.to_i == SATAN and (satan_gain?(sid) rescue false)
    v
  end

  # 角色 c 符合「KI 消耗第二高」的招式編號（scene：用來算實際 KI 消耗）
  def self.zendan_tecs(scene, c)
    a = $game_actors[c]
    return [] if a == nil
    costs = {}
    a.skills.each do |s|
      next if s == nil or s.id == 0
      next if s.element_set.include?(33)          # 組合技本身不算
      v = zendan_cost(c, s.id)
      costs[s.id] = v
    end
    return [] if costs.empty?
    vals = costs.values.uniq.sort.reverse
    tgt = (vals.size >= 2 ? vals[1] : vals[0])
    costs.keys.select { |k| costs[k] == tgt }
  rescue StandardError
    []
  end

  ZENDAN_SATAN = 31

  # 角色 a「所有招式（不論是否學會）」中 KI 消耗第二高的招式（使用者 11/17 指定，撒旦承襲時用）
  #   所有招式＝開局解鎖時給該角色的完整招式清單（GRANT_SKILLS）；沒有清單的角色用目前學會的招式
  def self.zendan_tecs_full(a)
    l = (GRANT_SKILLS[a] rescue nil)
    if l == nil or l.empty?
      ac = $game_actors[a]
      l = (ac == nil ? [] : ac.skills.map { |sk| sk.id })
    end
    costs = {}
    l.each do |sid|
      sk = $data_skills[sid]
      next if sk == nil or sid == 0
      next if sk.element_set.include?(33)
      costs[sid] = zendan_cost(a, sid)
    end
    return [] if costs.empty?
    vals = costs.values.uniq.sort.reverse
    tgt = (vals.size >= 2 ? vals[1] : vals[0])
    costs.keys.select { |k| costs[k] == tgt }
  rescue StandardError
    []
  end

  # 招式 sid 是否為「撒旦以外的某個角色」所有招式中 KI 消耗第二高的招式（那個角色不必在隊伍中）
  def self.zendan_borrow?(scene, sid)
    return false if $data_skills[sid] == nil
    owners = []
    (GRANT_SKILLS.keys rescue []).each { |a| owners.push(a) if a != ZENDAN_SATAN and GRANT_SKILLS[a].include?(sid) }
    owners.each do |a|
      return true if zendan_tecs_full(a).include?(sid)
    end
    false
  rescue StandardError
    false
  end

  def self.zendan_row
    return nil unless $scombo_no.is_a?(Array) and $scombo_count.is_a?(Integer)
    for i in 0..$scombo_count
      return i if $scombo_no[i].to_i == ZENDAN
    end
    nil
  end

  # 6 人都符合時回傳 [成員, 招式]（發動者第一個，其餘照隊伍順序）；battle＝戰鬥中（檢查行動過沒）
  def self.zendan_check(scene, me_idx, battle)
    return nil unless $cardset_cha_no.is_a?(Array) and $partyc.is_a?(Array) and $cha_set_action.is_a?(Array)
    idx = $cardset_cha_no.reject { |v| v == nil or v.to_i == 99 }.map { |v| v.to_i }.uniq
    return nil unless idx.size == ZENDAN_N
    return nil unless idx.include?(me_idx.to_i)
    dead = (battle ? $chadeadchk : $chadead)
    run = scene.instance_variable_get(:@cha_attack_run)
    mem = []
    tec = []
    order = [me_idx.to_i] + idx.sort.reject { |i| i == me_idx.to_i }
    order.each do |i|
      c = $partyc[i].to_i
      return nil if c == 0
      return nil if dead.is_a?(Array) and dead[i] == true
      return nil if $cha_stop_num.is_a?(Array) and $cha_stop_num[i].to_i != 0
      return nil if $cha_single_attack.is_a?(Array) and $cha_single_attack[i] == true
      return nil if battle and run.is_a?(Array) and run[i] == true
      sa = $cha_set_action[i].to_i - 10
      if sa == ZENDAN
        # 已經判定發動（發動者的行動已改成全彈發射）：用當時記下的招式
        m0 = scene.instance_variable_get(:@btl_ani_scombo_cha)
        t0 = scene.instance_variable_get(:@btl_ani_scombo_flag_tec)
        k = (m0.is_a?(Array) ? m0.index(c) : nil)
        sa = (k != nil and t0.is_a?(Array)) ? t0[k].to_i : 0
      end
      return nil if sa <= 0
      if c == ZENDAN_SATAN
        # 撒旦：自己 KI 第二高的招式，或承襲自任何角色、在該角色是 KI 第二高的招式都算（使用者 11/17 指定）
        return nil unless zendan_tecs(scene, c).include?(sa) or zendan_borrow?(scene, sa)
      else
        return nil unless zendan_tecs(scene, c).include?(sa)
      end
      mem.push(c)
      tec.push(sa)
    end
    # 撒旦的招式和組合中其他人相同時不能加入（例：悟空已出 50倍界王拳，撒旦就不能用 50倍界王拳）
    k = mem.index(ZENDAN_SATAN)
    if k != nil
      for j in 0...tec.size
        next if j == k
        return nil if tec[j] == tec[k]
      end
    end
    [mem, tec]
  rescue StandardError
    nil
  end

  # 把全彈發射那一列換成這次的成員與招式，並設定判定用的變數；回傳列號
  def self.zendan_apply(scene, mem, tec)
    i = zendan_row
    return nil if i == nil
    $scombo_cha_count[i] = mem.size
    $scombo_cha[i] = mem.dup
    $scombo_flag_tec[i] = tec.dup
    $scombo_skill_level_num[i] = Array.new(mem.size, 0)
    $scombo_card_attack_num[i] = Array.new(mem.size, 0)
    $scombo_card_gard_num[i] = Array.new(mem.size, 0)
    {:@btl_ani_scombo_cha_count => mem.size, :@btl_ani_scombo_get_flag => $scombo_get_flag[i],
     :@btl_ani_scombo_new_flag => $scombo_new_flag[i], :@btl_ani_scombo_no => ZENDAN,
     :@btl_ani_scombo_cha => mem.dup, :@btl_ani_scombo_flag_tec => tec.dup,
     :@btl_ani_scombo_skill_level_num => Array.new(mem.size, 0),
     :@btl_ani_scombo_card_attack_num => Array.new(mem.size, 0),
     :@btl_ani_scombo_card_gard_num => Array.new(mem.size, 0),
     :@btl_ani_scombo_chk_flag_oozaru_put => 0, :@btl_ani_scombo_tec_no => i}.each { |k, v| scene.instance_variable_set(k, v) }
    i
  end
end

class Scene_Db_Battle_Anime
  if (method_defined?(:chk_scombo_flag_num) or private_method_defined?(:chk_scombo_flag_num)) and !(method_defined?(:kad_enh_chk_scombo_flag_num64) or private_method_defined?(:kad_enh_chk_scombo_flag_num64))
  alias_method :kad_enh_chk_scombo_flag_num64, :chk_scombo_flag_num
  def chk_scombo_flag_num(*args)
    z = nil
    begin
      KAD_ENH.zendan_reset_row
      z = KAD_ENH.zendan_check(self, @chanum, true) if @attackcourse == 0
    rescue StandardError
      z = nil
    end
    return kad_enh_chk_scombo_flag_num64(*args) if z == nil
    begin
      return kad_enh_chk_scombo_flag_num64(*args) if KAD_ENH.zendan_apply(self, z[0], z[1]) == nil
      @scombo_flag = true
      $cha_set_action[@chanum] = KAD_ENH::ZENDAN + 10
      $tmp_btl_ani_scombo_cha = @btl_ani_scombo_cha
      chk_new_get_scombo
    rescue StandardError => e
      KAD_ENH.log("全彈發射判定出錯：" + e.message.to_s) rescue nil
    end
    nil
  end

  end

  if (method_defined?(:chk_scombo_flag) or private_method_defined?(:chk_scombo_flag)) and !(method_defined?(:kad_enh_chk_scombo_flag64) or private_method_defined?(:kad_enh_chk_scombo_flag64))
  alias_method :kad_enh_chk_scombo_flag64, :chk_scombo_flag
  def chk_scombo_flag(*args)
    if @attackcourse == 0 and @btl_ani_scombo_no.to_i == KAD_ENH::ZENDAN and args[0].to_i == KAD_ENH::ZENDAN
      z = KAD_ENH.zendan_check(self, @chanum, true)
      return (z != nil and z[0] == @btl_ani_scombo_cha and z[1] == @btl_ani_scombo_flag_tec)
    end
    kad_enh_chk_scombo_flag64(*args)
  end
  end
end

class Scene_Db_Battle
  if (method_defined?(:chk_scombo_flag_num) or private_method_defined?(:chk_scombo_flag_num)) and !(method_defined?(:kad_enh_chk_scombo_flag_num64) or private_method_defined?(:kad_enh_chk_scombo_flag_num64))
  alias_method :kad_enh_chk_scombo_flag_num64, :chk_scombo_flag_num
  def chk_scombo_flag_num(*args)
    z = nil
    begin
      KAD_ENH.zendan_reset_row
      z = KAD_ENH.zendan_check(self, @@battle_cha_cursor_state, false)
    rescue StandardError
      z = nil
    end
    return kad_enh_chk_scombo_flag_num64(*args) if z == nil
    begin
      return kad_enh_chk_scombo_flag_num64(*args) if KAD_ENH.zendan_apply(self, z[0], z[1]) == nil
      @scombo_flag = true
    rescue StandardError
    end
    nil
  end

  end

  if (method_defined?(:chk_scombo_flag) or private_method_defined?(:chk_scombo_flag)) and !(method_defined?(:kad_enh_chk_scombo_flag64) or private_method_defined?(:kad_enh_chk_scombo_flag64))
  alias_method :kad_enh_chk_scombo_flag64, :chk_scombo_flag
  def chk_scombo_flag(*args)
    if @btl_ani_scombo_no.to_i == KAD_ENH::ZENDAN and args[0].to_i == KAD_ENH::ZENDAN
      z = KAD_ENH.zendan_check(self, @@battle_cha_cursor_state, false)
      return (z != nil and z[0] == @btl_ani_scombo_cha and z[1] == @btl_ani_scombo_flag_tec)
    end
    kad_enh_chk_scombo_flag64(*args)
  end
  end
end

#──────────────────────────────────────────────────────────────────────────────
# 全彈發射的演出
#──────────────────────────────────────────────────────────────────────────────
module KAD_ENH
  ZENDAN_LABEL = ZENDAN + 10
  # 發動畫面各排的位置（96 格人物的左上角；敵人在右邊）：前排 1、中排 2、後排 3
  ZENDAN_POS = [[[420, 101]], [[300, 40], [300, 162]], [[180, 8], [180, 101], [180, 194]]]
  ZENDAN_ROW_START = [0, 60, 120]    # 各排開始飛入的格（每排相隔 1 秒；第六十七次，使用者 11/17 指定）
  ZENDAN_FLY_LEN = 24                # 從畫面左邊飛到定位的格數
  ZENDAN_F_CHARGE = 156              # 集氣（後排到位後）
  ZENDAN_F_FIRE = 276                # 發射（集氣 2 秒）
  ZENDAN_BALL_SPEED = 12
  ZENDAN_F_ENEMY = ZENDAN_F_FIRE + 90  # 敵人畫面（氣功彈飛出畫面後）
  ZENDAN_E_SPEED = 16                # 敵人畫面：氣功彈前進速度
  ZENDAN_E_HIT = 26                  # 敵人畫面：氣功彈前緣到達敵人的格
  ZENDAN_E_END = ZENDAN_E_HIT + 70   # 敵人畫面結束（爆炸特大播完）
  # 超大能量圈：原圖 640×356、中間空洞約 (240～399, 128～265)，中心約 (320, 196)；
  #   放大 2.2 倍，讓空洞中心對齊 6 人的中心 (348, 149)，空洞約 352×304，環繞全部成員
  ZENDAN_AURA_K = 2.2
  ZENDAN_AURA = [(348 - 320 * ZENDAN_AURA_K).round, (149 - 196 * ZENDAN_AURA_K).round,
                 (640 * ZENDAN_AURA_K).round, (356 * ZENDAN_AURA_K).round]
  ZENDAN_BALL = "Z2_戦闘_必殺技_デスボール(極大玉)_反転"   # 紅色極大死亡球（左右反轉，前緣朝右）

  # 第六十七次（使用者 11/17 指定）：集氣時每人另外被「自己所出招式」的集氣能量圈／火圈包圍
  #   類型：[圖, 格數, 每格寬, 高, 相對人物 96 格左上角的位置 x, y]（取自各招式原本演出中的集氣圈）
  ZENDAN_AURA_TYPES = {
    "W" => ["Z3_戦闘_必殺技_気を溜める", 2, 136, 142, -38, -32],         # 白
    "B" => ["Z3_戦闘_必殺技_気を溜める(青)", 2, 136, 142, -38, -32],     # 藍
    "G" => ["Z3_戦闘_必殺技_気を溜める(緑)", 2, 136, 142, -38, -32],     # 綠
    "G3" => ["Z3_戦闘_必殺技_気を溜める3(緑)", 3, 184, 240, -52, -88],   # 大綠
    "R3" => ["Z3_戦闘_必殺技_気を溜める3(赤)", 3, 184, 240, -52, -88]    # 紅色火圈（界王拳系）
  }
  # 招式 → 類型（模擬各招式原本的演出擷取）；招式本身沒有集氣圈、能量圈的，
  #   一律用琪琪「超級氣功爆彈」的藍色圈（使用者 11/17 指定）
  ZENDAN_AURA_LIST = {
    "W" => [47, 54, 63, 64, 65, 66, 67, 68, 73, 74, 75, 76, 83, 84, 85, 94, 95, 229, 230],
    "G" => [35, 39, 40, 41, 53, 144, 146, 228],
    "G3" => [143],
    "R3" => [28, 30],
  }
  ZENDAN_AURA_OF = {}
  ZENDAN_AURA_LIST.each { |t, l| l.each { |sid| ZENDAN_AURA_OF[sid] = t } }

  def self.zendan_aura(sid)
    ZENDAN_AURA_TYPES[ZENDAN_AURA_OF[sid.to_i] || "B"]
  end
  def self.zendan_stage(extra)
    [236, {:final => :kad64_zendan_final, :host => 1326, :mem => 0, :combo => true}.update(extra)]
  end
  SEQ57[ZENDAN_LABEL] = {:full => [zendan_stage({})], :short => [zendan_stage({:eonly => true})]}
  NEW57_Z3_LABELS[ZENDAN_LABEL] = true
end

class Scene_Db_Battle_Anime
  # 一位成員（照一般貼圖流程：巨大型態放大、組合技有巨大成員時一般成員縮小）
  def kad64_draw_member(c, x, y, row)
    pic = Cache.picture(set_battle_character_name(c, 1))
    if pic.width >= 192
      @back_window.contents.blt(x - 48, y - 48, pic, Rect.new(0, 192 * row, 192, 192))
    else
      @back_window.contents.blt(x, y, pic, Rect.new(0, 96 * row, 96, 96))
    end
  end

  # 成員在畫面上的縮放（同一般貼圖流程：巨大型態 2 倍；有巨大成員時一般成員照規則縮小）
  def kad67_member_scale(c, mem)
    e = KAD_ENH
    ape_only = (e.ape_only_combo?(self) rescue false)
    if (e.big_form?(c) rescue false)
      return (ape_only ? 1.0 : 2.0)
    end
    return 1.0 if ape_only
    return e::COMBO_NORMAL_RATE45 if (e.party_big_on_screen? rescue false)
    1.0
  end

  def kad67_draw_auras(mem, f)
    e = KAD_ENH
    tec = (@btl_ani_scombo_flag_tec.is_a?(Array) ? @btl_ani_scombo_flag_tec : [])
    n = 0
    e::ZENDAN_POS.each do |row_pos|
      row_pos.each do |tx, ty|
        c = mem[n].to_i
        sid = tec[n].to_i
        n += 1
        next if c == 0
        a = e.zendan_aura(sid)
        next if a == nil
        pic = Cache.picture(a[0])
        k = (f / 4) % a[1]
        sc = kad67_member_scale(c, mem)
        # 圈的中心對齊人物中心（人物 96 格的中心 tx+48, ty+48），依人物縮放
        ocx = a[4] + a[2] / 2.0 - 48
        ocy = a[5] + a[3] / 2.0 - 48
        w = (a[2] * sc).round
        h = (a[3] * sc).round
        cx = tx + 48 + ocx * sc
        cy = ty + 48 + ocy * sc
        @back_window.contents.stretch_blt(Rect.new((cx - w / 2.0).round, (cy - h / 2.0).round, w, h), pic, Rect.new(a[2] * k, 0, a[2], a[3]))
      end
    end
  rescue StandardError => er
    KAD_ENH.log("全彈發射個人集氣圈出錯：" + er.message.to_s) rescue nil
  end

  def kad64_zendan_final
    e = KAD_ENH
    o = e.seq57_opt(self) || {}
    f = @battle_anime_frame
    fe = (o[:eonly] ? 0 : e::ZENDAN_F_ENEMY)
    if f == 0
      @output_anime_type = 1
      @ray_color = 0
      @effect_anime_pattern = 0
      @effect_anime_frame = 0
      if o[:eonly]
        set_chr_display_out
        @tec_output_back = false
        @chr_cutin = false
        @chr_cutin_flag = false
      else
        @tec_output_back = true
        @tec_output_back_no = 0
        @chr_cutin = true
        @chr_cutin_flag = true
        @chr_cutin_mirror_flag = false
        @chax = -200
        @chay = -200
      end
    end
    if f < fe
      # ───── 發動畫面 ─────
      mem = (@btl_ani_scombo_cha.is_a?(Array) ? @btl_ani_scombo_cha : [])
      e::ZENDAN_ROW_START.each_with_index do |s, r|
        Audio.se_play("Audio/SE/" + "Z1 高速移動") if f == s
      end
      if f == e::ZENDAN_F_CHARGE
        Audio.se_play("Audio/SE/" + "Z1 気を溜める")
      end
      if f == e::ZENDAN_F_FIRE
        Audio.se_stop
        Audio.se_play("Audio/SE/" + "Z1 エネルギー波")
        Audio.se_play("Audio/SE/" + "Z1 ゴー")
      end
      if f >= e::ZENDAN_F_CHARGE and f < e::ZENDAN_F_FIRE + 20
        # 超大能量圈（界王拳龜派氣功集氣時的能量圈「気を溜める9」，放大中間空洞，環繞 6 人；使用者 11/16 指定）
        ap = Cache.picture("Z3_戦闘_必殺技_気を溜める9")
        k = (f / 4) % 3
        ax, ay, aw, ah = e::ZENDAN_AURA
        @back_window.contents.stretch_blt(Rect.new(ax, ay, aw, ah), ap, Rect.new(0, 378 * k, 640, 356))
      end
      if f >= e::ZENDAN_F_FIRE
        # 幾乎滿畫面的超大氣功彈：從前排前方往敵人方向飛出（畫在 6 人後面，6 人保持可見）
        bp = Cache.picture(e::ZENDAN_BALL)
        bx = 520 - bp.width + (f - e::ZENDAN_F_FIRE) * e::ZENDAN_BALL_SPEED
        @back_window.contents.blt(bx, 146 - bp.height / 2, bp, Rect.new(0, 0, bp.width, bp.height))
      end
      # 每人自己的集氣能量圈／火圈（畫在 6 人後面）
      if f >= e::ZENDAN_F_CHARGE and f < e::ZENDAN_F_FIRE + 20
        kad67_draw_auras(mem, f)
      end
      # 6 人：前排 → 中排 → 後排
      n = 0
      e::ZENDAN_POS.each_with_index do |row_pos, r|
        row_pos.each do |tx, ty|
          c = mem[n].to_i
          n += 1
          next if c == 0
          s = e::ZENDAN_ROW_START[r]
          next if f < s
          t = [(f - s) / e::ZENDAN_FLY_LEN.to_f, 1.0].min
          x = (-120 + (tx + 120) * t).round
          y = ty
          pose = 0
          pose = 2 if f >= e::ZENDAN_F_CHARGE
          pose = 3 if f >= e::ZENDAN_F_FIRE
          kad64_draw_member(c, x, y, pose)
        end
      end
      return @battle_anime_result
    end
    # ───── 敵人畫面：超大氣功彈飛來 → 爆炸特大 ─────
    g = f - fe
    if g == 0
      if !o[:eonly]
        set_chr_display_out
        @tec_output_back = false
        @chr_cutin = false
        @chr_cutin_flag = false
      end
      @output_anime_type = 0
      @chay = -120
      @enex = CENTER_ENEX
      @eney = STANDARD_ENEY
      Audio.se_play("Audio/SE/" + "Z1 ゴー")
    end
    if g == e::ZENDAN_E_HIT
      Audio.se_stop
      Audio.se_play("Audio/SE/" + "DB3 大爆発")
      @effect_anime_pattern = 105
      @effect_anime_frame = 0
      @effect_anime_type = 0
      battle_anime_change 1, 17
    end
    if g >= e::ZENDAN_E_END
      @effect_anime_pattern = 0
      @effect_anime_frame = 0
      anime_pattern_fromat
      return @battle_anime_result + 1
    end
    output_battle_anime @output_anime_type, @output_anime_type_y, @btl_ani_cha_chg_no
    if g < e::ZENDAN_E_HIT + 30
      bp = Cache.picture(e::ZENDAN_BALL)
      bx = 360 - bp.width + g * e::ZENDAN_E_SPEED - e::ZENDAN_E_HIT * e::ZENDAN_E_SPEED
      @back_window.contents.blt(bx, 168 - bp.height / 2, bp, Rect.new(0, 0, bp.width, bp.height))
    end
    if g >= e::ZENDAN_E_HIT and g < e::ZENDAN_E_HIT + 6
      @back_window.contents.fill_rect(0, 0, 640, FLASH_Y_SIZE_CUTIN_OFF, Color.new(255, 255, 255, 255)) rescue nil
    end
    effect_pattern(105, 0, 0) if g >= e::ZENDAN_E_HIT
    @battle_anime_result
  end
end

#──────────────────────────────────────────────────────────────────────────────
# 全彈發射：組合技一覽選單也列出（使用者 11/15 指定）
#   游標所在角色的清單最後加一列「全彈發射」：成員＝該角色＋隊伍中其他人（最多 6 人），
#   招式＝每人目前符合條件（KI 消耗第二高）的招式；說明欄加上發動條件。
#   戰鬥判定一律以實際 6 人出招重新計算，不受這一列影響。
#──────────────────────────────────────────────────────────────────────────────
module KAD_ENH
  ZENDAN_HELP = ["任意6人同時出招", "各出KI消耗第二高的招式", "撒旦可用承襲自他人的", "第二高招式（不可與他人同招）", "不限卡片"]

  def self.zendan_alts
    (@zendan_alts.is_a?(Hash) ? @zendan_alts : {})
  end
  ZENDAN_NAME_W = 206    # 選單招式名稱可用的寬度（超過時等比例壓窄）
  ZENDAN_SATAN_TEXT = "選擇KI消耗第二高的必殺技"   # 使用者 11/17 指定

  def self.zendan_reset_row
    i = zendan_row
    return if i == nil
    $scombo_cha_count[i] = ZENDAN_N
    $scombo_cha[i] = Array.new(ZENDAN_N, 0)
    $scombo_flag_tec[i] = Array.new(ZENDAN_N, ZENDAN)
  rescue StandardError
  end

  def self.zendan_menu_row(scene, c)
    i = zendan_row
    return nil if i == nil or c.to_i == 0
    mem = [c.to_i] + $partyc.map { |v| v.to_i }.reject { |v| v == 0 or v == c.to_i }
    mem = mem[0, ZENDAN_N]
    lists = mem.map { |m| zendan_tecs(scene, m).sort }
    tec = lists.map { |l| l[0].to_i }
    # KI 消耗第二高有 2 招以上的成員：選單裡把並列的招式都列出來（使用者 11/15 指定）
    @zendan_alts = {}
    lists.each_with_index do |l, j|
      next if mem[j] == ZENDAN_SATAN
      @zendan_alts[l[0]] = l if l.size > 1
    end
    # 撒旦：自己的第二高＋承襲自他人的第二高招式；招式欄用佔位編號另外顯示（不和其他成員的同一招混在一起）
    j = mem.index(ZENDAN_SATAN)
    if j != nil
      a = $game_actors[ZENDAN_SATAN]
      bl = (a == nil ? [] : a.skills.map { |sk| sk.id }.select { |sid| zendan_borrow?(scene, sid) })
      all = (lists[j] + bl).uniq.sort
      # 第六十七次之後修正：佔位原本用組合技自己的編號，會讓選到這一列時組合技名稱也被換成撒旦的說明文字；
      #   改用 0（選單裡只有撒旦這一欄會用到）
      tec[j] = 0
      @zendan_alts[0] = (all.size <= 2 ? all : :satan)
    end
    $scombo_cha_count[i] = mem.size
    $scombo_cha[i] = mem
    $scombo_flag_tec[i] = tec
    $scombo_skill_level_num[i] = Array.new(mem.size, 0)
    $scombo_card_attack_num[i] = Array.new(mem.size, 0)
    $scombo_card_gard_num[i] = Array.new(mem.size, 0)
    i
  rescue StandardError
    nil
  end

  class << self
    alias_method :kad_enh_help61_lines64, :help61_lines unless method_defined?(:kad_enh_help61_lines64)
    def help61_lines(sid, tec)
      r = kad_enh_help61_lines64(sid, tec)
      r = ZENDAN_HELP + r if sid.to_i == ZENDAN
      r
    end
  end
end

class Scene_Db_Scombo_Menu
  if (method_defined?(:get_technique) or private_method_defined?(:get_technique)) and !(method_defined?(:kad_enh_get_technique64) or private_method_defined?(:kad_enh_get_technique64))
    alias_method :kad_enh_get_technique64, :get_technique
    def get_technique(*args)
      i = nil
      begin
        i = KAD_ENH.zendan_menu_row(self, $partyc[@cursorstate])
      rescue StandardError
        i = nil
      end
      r = kad_enh_get_technique64(*args)
      begin
        if i != nil and @scombo_cha_no.is_a?(Array) and !@scombo_cha_no.include?(i)
          @scombo_cha_no[@scombo_cha_num] = i
          @scombo_cha_num += 1
        end
      rescue StandardError
      end
      r
    end
  end
end

# 選招畫面的組合技說明、戰鬥中的判定：先把全彈發射那一列還原（成員與招式另外依實際出招判定）
class Scene_Db_Battle
  if (method_defined?(:get_tec_scombo) or private_method_defined?(:get_tec_scombo)) and !(method_defined?(:kad_enh_get_tec_scombo64) or private_method_defined?(:kad_enh_get_tec_scombo64))
    alias_method :kad_enh_get_tec_scombo64, :get_tec_scombo
    def get_tec_scombo(*args)
      KAD_ENH.zendan_reset_row
      kad_enh_get_tec_scombo64(*args)
    end
  end
end

class Scene_Db_Scombo_Menu
  if (method_defined?(:output_technique_detail) or private_method_defined?(:output_technique_detail)) and !(method_defined?(:kad_enh_output_technique_detail64) or private_method_defined?(:kad_enh_output_technique_detail64))
    alias_method :kad_enh_output_technique_detail64, :output_technique_detail
    def output_technique_detail(skill_no, *args)
      l = nil
      begin
        zi = KAD_ENH.zendan_row
        sel = (@scombo_cha_no.is_a?(Array) ? @scombo_cha_no[@cursor_scombo_select.to_i + @tecput_page.to_i * @tecput_max.to_i] : nil)
        l = KAD_ENH.zendan_alts[skill_no] if zi != nil and sel == zi
      rescue StandardError
        l = nil
      end
      return kad_enh_output_technique_detail64(skill_no, *args) if l == nil
      begin
        mozi = (l == :satan ? KAD_ENH::ZENDAN_SATAN_TEXT : l.map { |t| $data_skills[t].description.to_s }.join("／"))
        output_mozi mozi
        w = 16 * mozi.split(//u).size
        mw = KAD_ENH::ZENDAN_NAME_W
        if w > mw
          b = Bitmap.new(mw, 24)
          b.stretch_blt(Rect.new(0, 0, mw, 24), $tec_mozi, Rect.new(0, 0, w, 24))
          $tec_mozi = b
          w = mw
        end
        Rect.new(0, 0, w, 24)
      rescue StandardError
        kad_enh_output_technique_detail64(skill_no, *args)
      end
    end
  end
end


#==============================================================================
# ■ 第六十九次（使用者 11/24 指定）
#   1. 30倍界王拳、50倍界王拳：集氣段從第一格起人物就固定畫在光圈中心（悟空、撒旦各種型態，
#      含大猿、巨大撒旦），不再逐格移進光圈。
#   2. 青年也學會「魔空包圍彈」(40)；出招時左右手輪流揮出（同悟飯，用青年必殺技圖第 1、3 列）。
#      青年也能參加雙重／三重／四重魔空包圍彈。
#   3. 新組合技（全體攻擊）：
#      「五絕滅世彈」(909)：比克、悟飯、未來悟飯、特蘭克斯、青年（各型態；撒旦可頂替任一人）任 5 人
#        同時出魔空包圍彈。先飛入前排 2 人（發動者在前），1 秒後後排 3 人；包圍敵人的能量彈 6 倍、
#        8 顆各一種顏色；爆炸用最大規模（爆炸特大＋DB3 大爆発）。基礎值＝5 人招式總和 × 1.25。
#      「六合縮退炮．殛滅」(910)：比克、悟飯、未來悟飯、特蘭克斯、青年、撒旦 6 人同時出魔空包圍彈。
#        前排 1 人 → 1 秒後中排 2 人 → 1 秒後後排 3 人（位置同全彈發射）；能量彈 7 倍、8 顆各一種顏色
#        （與五絕不同的配色）；爆炸最大規模。基礎值＝6 人招式總和 × 1.5。
#   4～6. 雙重：1 人先飛入，1 秒後第 2 人，上下並排；能量彈 1.75 倍。
#         三重：發動者先飛入，1 秒後另 2 人一起飛入第二排；3 倍。
#         四重：發動者先飛入，1 秒後另 3 人一起飛入第二排；5 倍。
#   人數越多越優先：六合 → 五絕 → 四重 → 三重 → 雙重。
#==============================================================================
module KAD_ENH
  # ── 1. 30／50倍界王拳：集氣段的光圈中心（Z1「気を溜める4」「気を溜める9」全畫面圖，貼在 (0, 0)）
  KK69_AURA = {:armsup => [311, 176], :front => [319, 198]}

  # ── 2. 青年學會魔空包圍彈
  WAKA69 = 15
  NEW57_GRANT[WAKA69] = ((NEW57_GRANT[WAKA69] || []) + [40]).uniq
  GRANT_SKILLS[WAKA69] = (GRANT_SKILLS[WAKA69] || []) + [40] unless (GRANT_SKILLS[WAKA69] || []).include?(40)
  MAKU57_PUNCHERS.push(WAKA69) unless MAKU57_PUNCHERS.include?(WAKA69)
  MAKU57_ROW_PUNCH_ACTOR[WAKA69] = [1, 3]      # 青年必殺技圖：第 1、3 列是往前推掌（巨大化圖同樣排法）

  # ── 3. 組合技資料
  GOZETSU = 909
  ROKUGO = 910
  GOZETSU_RATE = 1.25
  ROKUGO_RATE = 1.5
  MAKU69_PERSONS = [[4], [5, 18], [25, 26], [17, 20], [WAKA69]]
  NEW57_COMBOS[GOZETSU] = ["五絕滅世彈", [], Array.new(5, 40), [], nil]
  NEW57_COMBOS[ROKUGO] = ["六合縮退炮．殛滅", [], Array.new(6, 40), [], nil]
  [[902, 2, MAKU69_PERSONS], [903, 3, MAKU69_PERSONS], [904, 4, MAKU69_PERSONS],
   [GOZETSU, 5, MAKU69_PERSONS], [ROKUGO, 6, MAKU69_PERSONS + [[SATAN]]]].each do |no, k, persons|
    rows = []
    maku57_choose(persons, k).each do |ps|
      maku57_expand(ps).each { |m| rows.push(m) }
    end
    NEW57_COMBOS[no][1] = rows[0]
    NEW57_COMBOS[no][2] = Array.new(k, 40)
    NEW57_COMBO_VARIANTS[no] = rows[1..-1]
  end
  [GOZETSU, ROKUGO].each do |no|
    COMBO_TW[no] = NEW57_COMBOS[no][0]
    MENU_SKILL_TW[no] = NEW57_COMBOS[no][0]
    LEVEL_IDS.push(no) unless LEVEL_IDS.include?(no)
  end
  @combo_tw_inst = nil

  class << self
    alias_method :kad_enh_combo_base69, :combo_base54 unless method_defined?(:kad_enh_combo_base69)
    def combo_base54(scene)
      r = kad_enh_combo_base69(scene)
      begin
        if r != nil and r[0] != nil
          rate = {GOZETSU => GOZETSU_RATE, ROKUGO => ROKUGO_RATE}[r[0].id]
          r = [r[0], (r[1].to_i * rate).round] if rate != nil
        end
      rescue StandardError
      end
      r
    end
  end

  # ── 演出：倍率、隊形、飛入
  MULTI57_MAKU.clear
  MULTI57_MAKU.update({912 => 1.75, 913 => 3.0, 914 => 5.0, GOZETSU + 10 => 6.0, ROKUGO + 10 => 7.0})
  MULTI57_MAKU.each do |lab, sc|
    SEQ57[lab] = {
      :full => [[MAKU57_LABEL, {:mem => 0, :sid => 40, :dual => sc}]],
      :short => [[MAKU57_LABEL, {:mem => 0, :sid => 40, :dual => sc}]]
    }
    [0, 1, 2].each { |s| ALL56_PT[[lab, s]] = [2, 401, 0, 0] }
  end
  MAKU69_BIG = [GOZETSU + 10, ROKUGO + 10]       # 最大規模爆炸
  # 隊形：各批（同時飛入）的位置（96 格人物左上角）；第 1 位是發動者
  MAKU69_FORM = {
    2 => [[[300, 40]], [[300, 162]]],
    3 => [[[360, 101]], [[240, 40], [240, 162]]],
    4 => [[[360, 101]], [[240, 8], [240, 101], [240, 194]]],
    5 => [[[360, 40], [360, 162]], [[240, 8], [240, 101], [240, 194]]],
    6 => [[[420, 101]], [[300, 40], [300, 162]], [[180, 8], [180, 101], [180, 194]]]
  }
  MAKU69_BASE = [266, 120]       # 原版魔空包圍彈出招時人物的位置（TEC_CENTER_CHAX, STANDARD_CHAY）
  MAKU69_GAP = 60                # 每批相隔 1 秒
  MAKU69_FLY = 24                # 從畫面左邊飛到定位的格數
  MAKU69_HOLD = 20               # 最後一批到位後停留
  # 比克出魔空包圍彈時的必殺技圖列（原版圖樣 2140）
  MAKU69_PIC_ROWS = [[90, 8], [121, 9], [151, 10], [181, 11], [211, 8], [241, 9], [271, 10], [301, 11]]
  # 包圍敵人的 8 顆能量彈顏色（依原版的 8 顆順序：左上、下、右上、左、右、左下、上、右下）。
  #   畫面上順時針（上→右上→右→右下→下→左下→左→左上）相鄰的兩顆顏色差異大。
  MAKU69_COLORS = {
    GOZETSU + 10 => {6 => [255, 105, 180], 2 => [160, 255, 0], 4 => [130, 40, 220], 7 => [255, 200, 40],
                     1 => [80, 170, 255], 5 => [210, 0, 50], 3 => [0, 200, 140], 0 => [215, 215, 240]},
    ROKUGO + 10 => {6 => [255, 40, 40], 2 => [255, 235, 0], 4 => [40, 80, 255], 7 => [255, 140, 0],
                    1 => [0, 230, 230], 5 => [180, 60, 255], 3 => [40, 220, 40], 0 => [255, 255, 255]}
  }
  @k69_ball = {}
  class << self
    attr_accessor :k69_ball_i, :k69_colors
  end

  def self.maku69_label(scene)
    return nil unless seq57_active?(scene)
    scene.instance_variable_get(:@kad_chain_src)
  rescue StandardError
    nil
  end

  # 發動者在前、其他人依組合技成員順序
  def self.maku69_members(scene)
    mem = dual57_members(scene)
    return mem if mem.size < 2
    i = scene.instance_variable_get(:@chanum).to_i
    me = ($partyc.is_a?(Array) ? $partyc[i].to_i : 0)
    k = mem.index(me)
    return mem if k == nil or k == 0
    r = [me]
    for j in 0...mem.size
      r.push(mem[j]) if j != k
    end
    r
  rescue StandardError
    dual57_members(scene)
  end

  # 每位成員：[位置 x, y, 第幾批]
  def self.maku69_slots(n)
    f = MAKU69_FORM[n]
    return nil if f == nil
    r = []
    f.each_with_index { |grp, g| grp.each { |x, y| r.push([x, y, g]) } }
    r
  end

  def self.maku69_fly_end(n)
    f = MAKU69_FORM[n]
    (f == nil ? 1 : f.size - 1) * MAKU69_GAP + MAKU69_FLY + MAKU69_HOLD
  end

  # 成員在魔空包圍彈（圖樣 2140）這一格的圖列
  def self.maku69_row(c, f, fire)
    if fire and MAKU57_PUNCHERS.include?(c)
      return maku57_row(f, c) if c == WAKA69 or !(big_form?(c) == true)
      return maku57_row(f, 5)
    end
    if fire and c == 4
      r = 0
      MAKU69_PIC_ROWS.each { |s, row| r = row if f >= s }
      return r
    end
    if fire and big_form?(c) == true
      return maku57_row(f, 5)
    end
    0
  end

  # 上色的能量彈（亮度保留，換成指定顏色；最亮處留白光）
  def self.maku69_ball(sc, col)
    key = [sc, col]
    b = @k69_ball[key]
    return b if b != nil and !b.disposed?
    src = Cache.picture(DUAL57_BALL)
    t = Bitmap.new(32, 32)
    for y in 0...32
      for x in 0...32
        c = src.get_pixel(x, y)
        next if c.alpha == 0
        l = (c.red * 0.299 + c.green * 0.587 + c.blue * 0.114) / 255.0
        w = (l > 0.8 ? (l - 0.8) * 4.0 : 0.0)
        k = [l * 1.25, 1.0].min
        rr = col[0] * k + (255 - col[0] * k) * w
        gg = col[1] * k + (255 - col[1] * k) * w
        bb = col[2] * k + (255 - col[2] * k) * w
        t.set_pixel(x, y, Color.new(rr, gg, bb, c.alpha))
      end
    end
    d = (32 * sc).round
    b = Bitmap.new(d, d)
    b.stretch_blt(Rect.new(0, 0, d, d), t, Rect.new(0, 0, 32, 32))
    t.dispose
    @k69_ball[key] = b
    b
  rescue StandardError
    nil
  end
end

class Scene_Db_Battle_Anime
  # 成員一人（照全彈發射的畫法：巨大型態放大、有巨大成員時一般成員照規則縮小）
  def kad69_draw_members(f, fire, dx, dy)
    e = KAD_ENH
    mem = e.maku69_members(self)
    sl = e.maku69_slots(mem.size)
    return if sl == nil
    mem.each_with_index do |c, i|
      next if c.to_i <= 0 or sl[i] == nil
      x, y, g = sl[i]
      if @kad69_fly
        s = g * e::MAKU69_GAP
        next if f < s
        t = [(f - s) / e::MAKU69_FLY.to_f, 1.0].min
        x = (-120 + (x + 120) * t).round
        kad64_draw_member(c, x, y, 0)
      else
        kad64_draw_member(c, x + dx, y + dy, e.maku69_row(c, f, fire))
      end
    end
  rescue StandardError => er
    KAD_ENH.log("多重魔空包圍彈成員畫面出錯：" + er.message.to_s) rescue nil
  end

  if (method_defined?(:output_battle_anime) or private_method_defined?(:output_battle_anime)) and !(method_defined?(:kad_enh_output_battle_anime69) or private_method_defined?(:kad_enh_output_battle_anime69))
  alias_method :kad_enh_output_battle_anime69, :output_battle_anime
    def output_battle_anime(n = 0, y = 0, cha_chg_no = 0)
      on = false
      begin
        on = (KAD_ENH.dual57_scale(self) != nil and @chay.to_i > -100 and @chax.to_i > -200 and
              KAD_ENH.dual57_members(self).size >= 2)
      rescue StandardError
        on = false
      end
      return kad_enh_output_battle_anime69(n, y, cha_chg_no) unless on
      # 原本的人物畫到畫面外（移動量照常累加），全員改由這裡依隊形畫出
      sy = @chay
      @chay = -1000
      begin
        kad_enh_output_battle_anime69(n, y, cha_chg_no)
      ensure
        @chay = sy + (@chay + 1000)
      end
      fire = (@kad69_pat == KAD_ENH::MAKU57_PAT)
      f = @battle_anime_frame.to_i
      kad69_draw_members(f, (fire and f >= 90 and f < 360), @chax - KAD_ENH::MAKU69_BASE[0], @chay - KAD_ENH::MAKU69_BASE[1])
    end
  end

  if (method_defined?(:anime_pattern) or private_method_defined?(:anime_pattern)) and !(method_defined?(:kad_enh_anime_pattern69) or private_method_defined?(:kad_enh_anime_pattern69))
  alias_method :kad_enh_anime_pattern69, :anime_pattern
    def anime_pattern(n, *args)
      sc = nil
      lab = nil
      begin
        sc = KAD_ENH.dual57_scale(self)
        lab = KAD_ENH.maku69_label(self)
      rescue StandardError
        sc = nil
      end
      @kad69_pat = n
      return kad_enh_anime_pattern69(n, *args) if sc == nil
      if n == 31 and KAD_ENH.dual57_members(self).size >= 2
        return kad69_fly_in
      end
      if n == KAD_ENH::MAKU57_PAT
        KAD_ENH.k69_ball_i = 0
        KAD_ENH.k69_colors = KAD_ENH::MAKU69_COLORS[lab]
        begin
          return kad_enh_anime_pattern69(n, *args)
        ensure
          KAD_ENH.k69_ball_i = nil
          KAD_ENH.k69_colors = nil
        end
      end
      if n == 42 and KAD_ENH::MAKU69_BIG.include?(lab)
        # 五絕、六合：最大規模爆炸（爆炸特大＋DB3 大爆発；開頭白光閃一下）
        @kad69_boom = true
        sw = $game_switches[463]
        $game_switches[463] = true
        begin
          r = kad_enh_anime_pattern69(n, *args)
        ensure
          $game_switches[463] = sw
          @kad69_boom = nil
        end
        f = @battle_anime_frame.to_i
        if f >= 1 and f <= 6
          @back_window.contents.fill_rect(0, 0, 640, FLASH_Y_SIZE_CUTIN_OFF, Color.new(255, 255, 255, 255)) rescue nil
        end
        return r
      end
      kad_enh_anime_pattern69(n, *args)
    end
  end

  if (method_defined?(:get_explosion) or private_method_defined?(:get_explosion)) and !(method_defined?(:kad_enh_get_explosion69) or private_method_defined?(:kad_enh_get_explosion69))
  alias_method :kad_enh_get_explosion69, :get_explosion
    def get_explosion(*args)
      return ["Audio/SE/" + "DB3 大爆発", 105] if @kad69_boom == true
      kad_enh_get_explosion69(*args)
    end
  end

  # 多重魔空包圍彈的飛入：一批一批從畫面左邊飛到定位（每批相隔 1 秒）
  def kad69_fly_in
    e = KAD_ENH
    f = @battle_anime_frame.to_i
    mem = e.dual57_members(self)
    if f == 0
      @output_anime_type = 1
      @ax = 0
      @ay = 0
      @gx = 0
      @gy = 0
      @bx = 0
      @by = 0
      @chax = e::MAKU69_BASE[0]
      @chay = e::MAKU69_BASE[1]
    end
    # 敵人移到畫面外（同原版第 31 號演出的起始值），發招時不會在畫面邊緣露出敵人身影
    if @attackcourse == 0
      @enex = 0
      @eney = -200
    end
    @kad69_fly = true
    fm = e::MAKU69_FORM[mem.size] || []
    fm.each_index { |g| Audio.se_play("Audio/SE/" + "Z1 高速移動") if f == g * e::MAKU69_GAP }
    if f >= e.maku69_fly_end(mem.size)
      @kad69_fly = nil
      @chax = e::MAKU69_BASE[0]
      @chay = e::MAKU69_BASE[1]
      @ax = 0
      @ay = 0
      @gx = 0
      @gy = 0
      @anime_frame_format = true
      output_battle_anime @output_anime_type, @output_anime_type_y
      return @battle_anime_result + 1
    end
    output_battle_anime @output_anime_type, @output_anime_type_y, @btl_ani_cha_chg_no
    @battle_anime_result
  end

  # 集氣（原版第 1～89 格圍繞人物的集氣火焰）：每人各自被包圍
  if (method_defined?(:back_anime_pattern) or private_method_defined?(:back_anime_pattern)) and !(method_defined?(:kad_enh_back_anime_pattern69) or private_method_defined?(:kad_enh_back_anime_pattern69))
  alias_method :kad_enh_back_anime_pattern69, :back_anime_pattern
    def back_anime_pattern(n, back_x = 0, back_y = 0, *args)
      mem = nil
      begin
        if @kad69_pat == KAD_ENH::MAKU57_PAT and KAD_ENH.dual57_scale(self) != nil and @battle_anime_frame.to_i < 90
          mem = KAD_ENH.maku69_members(self)
          mem = nil if mem.size < 2
        end
      rescue StandardError
        mem = nil
      end
      return kad_enh_back_anime_pattern69(n, back_x, back_y, *args) if mem == nil
      sl = KAD_ENH.maku69_slots(mem.size)
      return kad_enh_back_anime_pattern69(n, back_x, back_y, *args) if sl == nil
      bf = @back_anime_frame
      b2 = bf
      r = nil
      for i in 0...mem.size
        @back_anime_frame = bf
        dx = sl[i][0] - KAD_ENH::MAKU69_BASE[0]
        dy = sl[i][1] - KAD_ENH::MAKU69_BASE[1]
        r = kad_enh_back_anime_pattern69(n, back_x + dx, back_y + dy, *args)
        b2 = @back_anime_frame
      end
      @back_anime_frame = b2
      r
    end
  end

  # 發射的氣功彈：每人各發一顆（從各自的位置）
  if (method_defined?(:effect_pattern) or private_method_defined?(:effect_pattern)) and !(method_defined?(:kad_enh_effect_pattern69) or private_method_defined?(:kad_enh_effect_pattern69))
  alias_method :kad_enh_effect_pattern69, :effect_pattern
    def effect_pattern(n, ray_x = 0, ray_y = 0, *args)
      if n == 201 and @kad57_dual_fire == true
        mem = KAD_ENH.maku69_members(self)
        sl = KAD_ENH.maku69_slots(mem.size)
        if sl != nil
          ef = @effect_anime_frame
          rf = @ray_anime_frame
          e2 = ef
          r2 = rf
          @kad57_dual_fire = nil
          begin
            for i in 0...mem.size
              @effect_anime_frame = ef
              @ray_anime_frame = rf
              dx = sl[i][0] - KAD_ENH::MAKU69_BASE[0]
              dy = sl[i][1] - KAD_ENH::MAKU69_BASE[1]
              kad_enh_effect_pattern69(n, ray_x + dx, ray_y + dy, *args)
              e2 = @effect_anime_frame
              r2 = @ray_anime_frame
            end
          ensure
            @kad57_dual_fire = true
          end
          @effect_anime_frame = e2
          @ray_anime_frame = r2
          return
        end
      end
      kad_enh_effect_pattern69(n, ray_x, ray_y, *args)
    end
  end
end

class Bitmap
  # 包圍敵人的能量彈：依倍率放大；五絕、六合每顆各一種顏色
  if (method_defined?(:blt) or private_method_defined?(:blt)) and !(method_defined?(:kad_enh_blt69) or private_method_defined?(:kad_enh_blt69))
  alias_method :kad_enh_blt69, :blt
    def blt(x, y, src_bitmap, src_rect, opacity = 255)
      sc = KAD_ENH.dual57_big
      cols = KAD_ENH.k69_colors
      if sc != nil and cols != nil and src_rect.is_a?(Rect) and src_rect.x == 0 and src_rect.y == 0 and src_rect.width == 32 and src_rect.height <= 32
        begin
          if src_bitmap.equal?(Cache.picture(KAD_ENH::DUAL57_BALL))
            i = KAD_ENH.k69_ball_i.to_i
            KAD_ENH.k69_ball_i = i + 1
            b = KAD_ENH.maku69_ball(sc, cols[i % 8] || [255, 255, 255])
            if b != nil
              d = b.width
              h = (src_rect.height * sc).round
              h = d if h > d
              return kad_enh_blt_dual57(x + 16 - d / 2, y + 16 - d / 2, b, Rect.new(0, 0, d, h), opacity)
            end
          end
        rescue StandardError
        end
      end
      kad_enh_blt69(x, y, src_bitmap, src_rect, opacity)
    end
  end
end

#──────────────────────────────────────────────────────────────────────────────
# 1. 30／50倍界王拳：集氣段人物從第一格就畫在光圈中心
#──────────────────────────────────────────────────────────────────────────────
module KAD_ENH
  class << self
    alias_method :kad_enh_aura60_char69, :aura60_char unless method_defined?(:kad_enh_aura60_char69)
    def aura60_char(src, rect, x, y, drect)
      sc = $scene
      o = (sc == nil ? nil : seq57_opt(sc))
      pose = (o.is_a?(Hash) ? o[:pose] : nil)
      return kad_enh_aura60_char69(src, rect, x, y, drect) if pose == nil or KK69_AURA[pose] == nil
      # 飛入（圖樣 31）照原本的動作，不對齊
      pat = sc.instance_variable_get(:@kad69_pat)
      # （移至發動畫面時，背景換成發動畫面的那一格起就對齊，切換畫面時一起到位，看不出移動）
      return kad_enh_aura60_char69(src, rect, x, y, drect) if pat == 31 or (pat == 32 and (sc.instance_variable_get(:@tec_output_back) != true or sc.instance_variable_get(:@battle_anime_frame).to_i <= 30))
      return nil unless sc.instance_variable_get(:@attackcourse) == 0
      w = rect.width
      return nil unless w == rect.height and (w == 96 or w == 192)
      g = aura60_geom(src, rect, x, y, drect)
      return nil if g[2] <= 0 or g[3] <= 0
      bb = aura60_bbox(src, rect)
      return nil if bb == nil
      kx = g[2] / w.to_f
      ky = g[3] / rect.height.to_f
      cx = g[0] + (bb[0] + bb[2]) * kx / 2.0
      cy = g[1] + (bb[1] + bb[3]) * ky / 2.0
      return nil if cx < -200 or cx >= 840 or cy < -200 or cy >= 680
      a = KK69_AURA[pose]
      tx = (a[0] - cx).round
      ty = (a[1] - cy).round
      tx = 0 if tx.abs <= AURA60_DEAD
      ty = 0 if ty.abs <= AURA60_DEAD
      # 畫在人物身上的特效跟著移動（沿用第六十次的記錄方式）
      s = nil
      @aura60_st.each { |q| s = q if q[5] == :k69 }
      if s == nil
        s = [g[0], g[1], 0, 0, @aura60_tick, :k69, nil, cx, cy]
        @aura60_st.push(s)
      end
      s[0] = g[0]
      s[1] = g[1]
      s[2] = tx
      s[3] = ty
      s[4] = @aura60_tick
      s[6] = [g[0], g[1], g[0] + g[2], g[1] + g[3]]
      return nil if tx == 0 and ty == 0
      [tx, ty]
    rescue StandardError
      nil
    end
  end
end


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
