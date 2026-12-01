
#==============================================================================
# ■ 第七十一次：新增組合技「雙重殘像拳(琪琪＆龜仙人)」(911)（使用者 12/01 指定）
#   ・琪琪「殘像拳」(109)＋龜仙人「殘像拳」(225)，敵方全體攻擊，一開始解鎖，撒旦可頂替任一人。
#   ・演出沿用「雙重殘像拳(克林＆龜仙人)」(749)：琪琪取代克林的位置、畫琪琪的圖，龜仙人不變。
#   ・744「避けられるハズだべ！」回到原版：拿掉第七十次新增的「琪琪(殘像拳)＋龜仙人(殘像拳)」列，只留原版「超級氣功爆彈＋殘像拳」。
#   ・效能：只新增 1 個組合技列（加上撒旦頂替列約 2～4 列），不新增任何逐格掃描的處理；
#     演出的包裝只在標籤＝921 時才作用，其餘招式只多一次陣列比對。
#==============================================================================
module KAD_ENH
  ZAN71_NO = 911
  ZAN71_LABEL = 921            # 組合技編號 + 10
  ZAN71_BASE_LABEL = 759       # 雙重殘像拳(克林＆龜仙人)的出招標籤
  ZAN71_ROLES = [6, 24]        # 749 演出中的兩個角色：克林(6)、龜仙人(24)

  # 744 回到原版（只有「超級氣功爆彈＋殘像拳」一列）：拿掉第七十次加的「琪琪殘像拳＋殘像拳」列，改由新組合技取代
  ZAN70_ROWS.reject! { |r| r[0] == 744 or r[0] == 749 }   # 749 的「克林＋琪琪」列也移除：琪琪殘像拳只出現新組合技 911

  NEW57_COMBOS[ZAN71_NO] = ["雙重殘像拳(琪琪＆龜仙人)", [ZAN70_CHICHI, ZAN70_KAME], [ZAN70_SKILL, ZAN70_SRC], [], nil]
  COMBO_TW[ZAN71_NO] = NEW57_COMBOS[ZAN71_NO][0]
  MENU_SKILL_TW[ZAN71_NO] = NEW57_COMBOS[ZAN71_NO][0]
  LEVEL_IDS.push(ZAN71_NO) unless LEVEL_IDS.include?(ZAN71_NO)
  @combo_tw_inst = nil

  class << self
    # 演出開始：標籤暫時換成 759、成員暫時當成「克林＋龜仙人」，人物圖改畫實際成員（琪琪或撒旦）
    def zan71_enter(scene)
      ci = scene.instance_variable_get(:@chanum).to_i
      st = {:ci => ci, :label => $cha_set_action[ci], :mem => $tmp_btl_ani_scombo_cha,
            :party => ($partyc.is_a?(Array) ? $partyc.dup : nil), :pic => KAD_ENH.swap_pic}
      $cha_set_action[ci] = ZAN71_BASE_LABEL
      mem = st[:mem]
      if scene.instance_variable_get(:@scombo_flag) == true and mem.is_a?(Array) and mem.size == 2 and st[:party] != nil
        act = [mem[0].to_i, mem[1].to_i]
        $tmp_btl_ani_scombo_cha = ZAN71_ROLES.dup
        sp = {}
        for k in 0..1
          role = ZAN71_ROLES[k]
          p = $partyc.index(act[k])
          next if p == nil
          q = $partyc.index(role)
          $partyc[q] = $partyc[p] if q != nil and q != p
          $partyc[p] = role
          sp[role] = act[k] if act[k] != role
        end
        prev = st[:pic]
        KAD_ENH.swap_pic = (prev.is_a?(Hash) ? prev.merge(sp) : sp)
      end
      st
    rescue StandardError
      st
    end

    def zan71_leave(st)
      return if st == nil
      $cha_set_action[st[:ci]] = st[:label]
      $tmp_btl_ani_scombo_cha = st[:mem]
      if st[:party].is_a?(Array) and $partyc.is_a?(Array)
        for i in 0...st[:party].size
          $partyc[i] = st[:party][i] if $partyc[i] != st[:party][i]
        end
      end
      KAD_ENH.swap_pic = st[:pic]
    rescue StandardError
    end

    alias_method :kad_enh_chain_label71, :chain_label unless method_defined?(:kad_enh_chain_label71)
    def chain_label(scene, label)
      label = ZAN71_BASE_LABEL if label == ZAN71_LABEL and scene.instance_variable_get(:@kad_chain) == nil
      kad_enh_chain_label71(scene, label)
    end
  end
end

class Scene_Db_Battle_Anime
  alias_method :kad_enh_anime_pattern_zan71, :anime_pattern unless method_defined?(:kad_enh_anime_pattern_zan71) or private_method_defined?(:kad_enh_anime_pattern_zan71)
  def anime_pattern(n, *args)
    ca = $cha_set_action
    if ca.is_a?(Array) and ca[@chanum.to_i] == KAD_ENH::ZAN71_LABEL
      st = KAD_ENH.zan71_enter(self)
      begin
        return kad_enh_anime_pattern_zan71(n, *args)
      ensure
        KAD_ENH.zan71_leave(st)
      end
    end
    kad_enh_anime_pattern_zan71(n, *args)
  end
end
