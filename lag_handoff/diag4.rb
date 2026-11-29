
#==============================================================================
# 診斷用（只用來量測，不是正式更新）：記錄「單格處理時間超過 40 毫秒」時，哪些方法花最多時間
#==============================================================================
module KP
  @tg = Win32API.new('winmm', 'timeGetTime', '', 'L')
  begin
    Win32API.new('winmm', 'timeBeginPeriod', 'L', 'L').call(1)
  rescue
  end
  @acc = {}
  @cnt = {}
  @last_end = nil
  TH = 25
  @frames = 0
  @slow = 0
  def self.now
    v = @tg.call
    v == 0 ? (Time.now.to_f * 1000).to_i : v
  end
  def self.add(name, ms)
    @acc[name] = (@acc[name] || 0) + ms
    @cnt[name] = (@cnt[name] || 0) + 1
  end
  def self.gfx_before
    t = now
    if @last_end != nil
      dt = t - @last_end
      probe_frame(dt)
      @frames += 1
      if dt > TH
        @slow += 1
        dump(dt)
      end
    end
    @acc = {}
    @cnt = {}
  end
  def self.gfx_after
    @last_end = now
  end
  def self.dump(dt)
    return if @slow > 400
    list = @acc.to_a.sort_by { |k, v| -v }[0, 30]
    s = "[%d] 兩次畫面更新間的運算時間 %d ms ws=%s cs=%s | " % [@frames, dt, $WinState.inspect, (Scene_Db_Battle.class_variable_get(:@@battle_cha_cursor_state) rescue "?").inspect]
    list.each { |k, v| s += "#{k}=#{v}ms(#{@cnt[k]}) " }
    s += "partyc=#{$partyc.inspect} scombo=#{$scombo_count}"
    File.open("kad_perf_log.txt", "a") { |f| f.write(s + "\n") }
  rescue StandardError
  end
end

class Scene_Db_Battle
  DENY = %w[chk_skill_learn update_basic initialize method_missing respond_to? class send __send__ object_id]
  idx = 0
  ms = (instance_methods(false) + private_instance_methods(false)).map { |x| x.to_s }.uniq
  ms.each do |m|
    next if DENY.include?(m) or m =~ /^kp_orig/
    idx += 1
    nm = "kp_orig_#{idx}"
    begin
      alias_method nm, m
      class_eval("def #{m}(*a, &b)\n t = KP.now\n begin\n #{nm}(*a, &b)\n ensure\n KP.add('#{m}', KP.now - t)\n end\nend")
    rescue StandardError, NameError
    end
  end
end

module KP
  @tot = 0
  @mx = 0
  @n = 0
  @nogc = false
  begin
    if FileTest.exist?("kp_nogc.txt")
      GC.disable
      @nogc = true
    end
  rescue StandardError
  end
  def self.probe_frame(dt)
    @tot += dt
    @n += 1
    @mx = dt if dt > @mx
    if @n >= 300
      cnt = 0
      gct = 0
      begin
        t = now
        GC.start unless @nogc
        gct = now - t
      rescue StandardError
      end
      begin
        ObjectSpace.each_object { cnt += 1 }
      rescue StandardError
      end
      File.open("kad_perf_log.txt", "a") { |f| f.write("#AVG 300frames avg=%.1fms max=%dms GCstart=%dms objects=%d nogc=%s ws=%s\n" % [@tot.to_f / @n, @mx, gct, cnt, @nogc.inspect, $WinState.inspect]) }
      @tot = 0
      @mx = 0
      @n = 0
    end
  rescue StandardError
  end
end

class << Graphics
  alias_method :kp_orig_gupdate, :update
  def update(*a)
    KP.gfx_before
    r = kp_orig_gupdate(*a)
    KP.gfx_after
    r
  end
end

class Bitmap
  [:blt, :draw_text].each do |m|
    nm = "kp_b_#{m}"
    begin
      alias_method nm, m
      class_eval("def #{m}(*a)\n t = KP.now\n begin\n #{nm}(*a)\n ensure\n KP.add('Bitmap.#{m}', KP.now - t)\n end\nend")
    rescue StandardError, NameError
    end
  end
end
