require 'zlib'
d=Marshal.load(File.binread("/home/claude/dbz-build/lag_handoff/Scripts_s70i.rvdata"))
s10=Zlib::Inflate.inflate(d[10][2]).force_encoding("BINARY")
a="  def output_mozi mozi\n    if !$windows_env\n      output_mozi_joiplay mozi\n      return\n    end\n    mozi = convert_special_characters mozi\n    mozi_num = mozi.split(//u).size\n    #p mozi,mozi_num\n    $tec_mozi=Bitmap.new(24*(mozi_num)+24, 24)\n".force_encoding("BINARY")
i=s10.index(a) or abort "head not found"
head_new = "  def output_mozi mozi\n    if !$windows_env\n      output_mozi_joiplay mozi\n      return\n    end\n    mozi = convert_special_characters mozi\n    mozi_num = mozi.split(//u).size\n    #p mozi,mozi_num\n    kpm_key = KPMoziCache.key(mozi)\n    kpm_hit = KPMoziCache.fetch(kpm_key)\n    if kpm_hit != nil\n      $tec_mozi = kpm_hit\n      return (0..mozi_num-1)\n    end\n    $tec_mozi=Bitmap.new(24*(mozi_num)+24, 24)\n".force_encoding("BINARY")
s=s10.dup
s[i,a.bytesize]=head_new
# tail: end of output_mozi right before 'def output_ed_mozi'
en=s.index("  def output_ed_mozi mozi", i) or abort "no tail"
tailpat="    end \n  end\n"
j=s.rindex(tailpat, en) or abort "no tail pat"
raise "tail too far" if en-j > 40
s[j,tailpat.bytesize]="    end \n    KPMoziCache.store(kpm_key, $tec_mozi)\n    (0..mozi_num-1)\n  end\n".force_encoding("BINARY")
mod = <<'RUBY'
module KPMoziCache
  @h = {}
  @n = 0
  def self.key(mozi)
    [mozi.to_s, (Font.default_name rescue nil).to_s, (Font.default_size rescue 0), (Font.default_bold rescue false) ? 1 : 0, (Font.default_italic rescue false) ? 1 : 0].join("\t")
  end
  def self.fetch(k)
    m = @h[k]
    return nil if m == nil
    return nil if m.disposed?
    m.clone
  end
  def self.store(k, bmp)
    if @n >= 400
      @h.each_value { |b| (b.dispose rescue nil) }
      @h = {}
      @n = 0
    end
    @h[k] = bmp.clone
    @n += 1
  end
end

RUBY
s = mod.force_encoding("BINARY") + s
d[10][2]=Zlib::Deflate.deflate(s)
File.binwrite("/tmp/w/Scripts_s70i_moziC.rvdata",Marshal.dump(d))
b=Marshal.load(File.binread("/tmp/w/Scripts_s70i_diag5_base.rvdata")) rescue nil
puts s.bytesize-s10.bytesize
puts s[s.index("  def output_mozi mozi\n"),900]
puts s[s.index("KPMoziCache.store")-80, 260]
