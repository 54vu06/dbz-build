#!/bin/bash
# 用法：build.sh 輸出Scripts.rvdata  (以 r/s68.rvdata 為底，171 段＝原 171 + k69.rb)
set -e
OUT=$1
LANG=C.UTF-8 ruby -rzlib -e '
d=Marshal.load(File.binread("/tmp/claude-0/r/s68.rvdata"))
i=d.index{|s| s[0]==5075377}
src=Zlib::Inflate.inflate(d[i][2])
add=File.binread("/tmp/claude-0/h/k69.rb")+"\n".b+File.binread("/tmp/claude-0/h/k70.rb")
# 第七十次：第二十八次「人數多優先」的選招預告，只走含有該必殺技的列（其餘列原版也是直接略過）
a="        for x in 0..$scombo_count\n          t = $scombo_flag_tec[x]\n          next unless t.is_a?(Array) and t.include?(sa)\n".b
b="        for x in KAD_ENH.scombo_rows70($scombo_flag_tec, $scombo_count, sa)\n          t = $scombo_flag_tec[x]\n          next unless t.is_a?(Array) and t.include?(sa)\n".b
raise "patch anchor" unless src.scan(a).size==1
src=src.sub(a){b}
src=src+"\n".b+add.b
d[i][2]=Zlib::Deflate.deflate(src)
File.binwrite(ARGV[0],Marshal.dump(d))
File.binwrite("/tmp/claude-0/h/171_70.rb",src)
' "$OUT"
