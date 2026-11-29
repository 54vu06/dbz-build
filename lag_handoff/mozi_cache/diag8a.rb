
#==============================================================================
# 診斷用（只用來量測，不是正式更新）：超過 25ms 的單格，記錄各方法耗時；可重複載入（F12）
#==============================================================================
module KP
  DIR = (Dir.pwd rescue ".") unless const_defined?(:DIR)
  LOG = DIR + "/kp8_log.txt" unless const_defined?(:LOG)
  ERR = DIR + "/kp8_err.txt" unless const_defined?(:ERR)
  TH = 25 unless const_defined?(:TH)
  @tg = Win32API.new('winmm', 'timeGetTime', '', 'L')
  begin
    Win32API.new('winmm', 'timeBeginPeriod', 'L', 'L').call(1)
  rescue StandardError
  end
  @acc = {} if @acc == nil
  @cnt = {} if @cnt == nil
  @frames = 0 if @frames == nil
  @slow = 0 if @slow == nil
  @tot = 0 if @tot == nil
  @mx = 0 if @mx == nil
  @n = 0 if @n == nil
  @c33 = 0 if @c33 == nil
  @c60 = 0 if @c60 == nil
  @nogc = false
  begin
    if FileTest.exist?(DIR + "/kp_nogc.txt")
      GC.disable
      @nogc = true
    end
  rescue StandardError
  end
  def self.now
    v = @tg.call
    v == 0 ? (Time.now.to_f * 1000).to_i : v
  end
  def self.wl(s)
    File.open(LOG, "a") { |f| f.write(s) }
  rescue Exception => e
    we("wl", e)
  end
  def self.we(w, e)
    File.open(ERR, "a") { |f| f.write("#{w}: #{e.class} #{e.message}\n") }
  rescue Exception
  end
  def self.add(name, ms)
    @acc[name] = (@acc[name] || 0) + ms
    @cnt[name] = (@cnt[name] || 0) + 1
  end
  def self.gfx_before
    t = now
    if @last_end != nil
      dt = t - @last_end
      @frames += 1
      @tot += dt
      @n += 1
      @mx = dt if dt > @mx
      @c33 += 1 if dt > 33
      @c60 += 1 if dt > 60
      if dt > TH
        @slow += 1
        dump(dt) if @slow <= 1500
      end
      if @n >= 300
        wl("#AVG 300frames avg=%.1fms max=%dms n33=%d n60=%d nogc=%s ws=%s fr=%d\n" % [@tot.to_f / @n, @mx, @c33, @c60, @nogc.inspect, $WinState.inspect, @frames])
        @tot = 0; @mx = 0; @c33 = 0; @c60 = 0; @n = 0
      end
    end
    @acc = {}
    @cnt = {}
  rescue Exception => e
    we("gfx_before", e)
  end
  def self.gfx_after
    @last_end = now
  end
  def self.dump(dt)
    list = @acc.to_a.sort_by { |k, v| -v }[0, 30]
    s = "[%d] 兩次畫面更新間的運算時間 %d ms ws=%s | " % [@frames, dt, $WinState.inspect]
    list.each { |k, v| s += "#{k}=#{v}ms(#{@cnt[k]}) " }
    s += "partyc=#{$partyc.inspect} scombo=#{$scombo_count}\n"
    wl(s)
  rescue Exception => e
    we("dump", e)
  end
  wl("#START diag8 pwd=#{DIR}\n")
end

class << Graphics
  unless method_defined?(:kp_orig_gupdate)
    alias_method :kp_orig_gupdate, :update
    def update(*a)
      KP.gfx_before
      r = kp_orig_gupdate(*a)
      KP.gfx_after
      r
    end
  end
end

class Bitmap
  [:blt, :draw_text].each do |m|
    nm = "kp_b_#{m}"
    next if method_defined?(nm) or private_method_defined?(nm)
    begin
      alias_method nm, m
      class_eval("def #{m}(*a)\n t = KP.now\n begin\n #{nm}(*a)\n ensure\n KP.add('Bitmap.#{m}', KP.now - t)\n end\nend")
    rescue StandardError, NameError
    end
  end
end

class Scene_Db_Battle
  %w[update pre_update output_status output_technique output_tec_help output_technique_detail output_mozi output_back output_card output_menu get_tec_scombo get_scombo_flag chk_scombo_flag_num kad56_all_members window_contents_clear set_cha_put_icon output_cursor output_btl_icon].each_with_index do |m, idx|
    next unless (method_defined?(m.to_sym) or private_method_defined?(m.to_sym))
    nm = "kp_orig_w#{idx}"
    next if method_defined?(nm) or private_method_defined?(nm)
    begin
      alias_method nm, m
      class_eval("def #{m}(*a, &b)\n t = KP.now\n begin\n #{nm}(*a, &b)\n ensure\n KP.add('#{m}', KP.now - t)\n end\nend")
    rescue StandardError, NameError
    end
  end
end

