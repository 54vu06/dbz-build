require 'zlib'
d=Marshal.load(File.binread("/home/claude/dbz-build/lag_handoff/mozi_cache/Scripts_s70i_moziC.rvdata"))
i=d.index{|s| s[0]==5075377}
src=Zlib::Inflate.inflate(d[i][2]).force_encoding("BINARY")
src << "\n".b << File.binread(ARGV[1]).b
d[i][2]=Zlib::Deflate.deflate(src)
File.binwrite(ARGV[0],Marshal.dump(d))
puts src.bytesize
