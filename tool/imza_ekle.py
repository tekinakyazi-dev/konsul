import struct,sys
h,b_,o_=sys.argv[1:]
d=open(h,"rb").read(); e=d.rfind(b"PK\x05\x06"); cd=struct.unpack("<I",d[e+16:e+20])[0]
st=cd-struct.unpack("<Q",d[cd-24:cd-16])[0]-8; b=open(b_,"rb").read()
o=bytearray(d[e:]); o[16:20]=struct.pack("<I",st+len(b))
open(o_,"wb").write(d[:st]+b+d[cd:e]+bytes(o))
