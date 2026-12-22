"""Confirm platform change and unmodified executable code bytes."""
import sys, struct, hashlib, subprocess
from pathlib import Path
def code(path,expected):
    b = Path(path).read_bytes()
    magic,cpu,_,_,n = struct.unpack_from('<5I',b)
    assert magic==0xfeedfacf and cpu==0x100000c
    p=32
    platform=section=None
    for _ in range(n):
        cmd,size=struct.unpack_from('<II',b,p)
        if cmd==0x32:
            platform=struct.unpack_from('<I',b,p+8)[0]
        if cmd==0x19:
            for i in range(struct.unpack_from('<I',b,p+64)[0]):
                name,seg,_,length,offset=struct.unpack_from('<16s16sQQI',b,p+72+80*i)
                if name.rstrip(b'\0')==b'__text' and seg.rstrip(b'\0')==b'__TEXT':
                    section=b[offset:offset+length]
        p+=size
    assert platform==expected and section
    return section
if __name__=='__main__':
    a,b=code(sys.argv[1],1),code(sys.argv[2],2)
    assert a==b
    print('Mac ARM64 to iPadOS ARM64 · all',len(a),'bytes of __TEXT,__text identical')
    print('SHA-256',hashlib.sha256(a).hexdigest())
