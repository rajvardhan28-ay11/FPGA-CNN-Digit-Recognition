"""Compare a scalar streaming model with the NumPy reference and check files."""
import sys
import numpy as np
from reference import infer, ROOT

def unpack(name,width):
    rows=[]
    for line in (ROOT/'weights'/(name+'.hex')).read_text().splitlines():
        raw=bytes.fromhex(line)[::-1]
        rows.append([int.from_bytes(raw[j:j+width],'little',signed=True)
                     for j in range(0,len(raw),width)])
    return rows

def streaming(image):
    k=unpack('kernel',1)
    b=unpack('conv_bias',4)[0]
    w=unpack('dense',1)
    scores=unpack('dense_bias',4)[0]
    history=[None]*58
    prev=[None]*13
    windows,conv,relu,pools=[],[],[],[]
    for n,pixel in enumerate(image.ravel().tolist()):
        row,col=divmod(n,28)
        taps=[history[i] for i in [57,56,55,29,28,27,1,0]]+[pixel]
        history=[pixel]+history[:-1]
        if row<2 or col<2:
            continue
        windows.append(taps)
        sums=[b[c]+sum(px*wt[c] for px,wt in zip(taps,k)) for c in range(4)]
        conv.append(sums)
        a=[min(max(i//256,0),255) for i in sums]
        relu.append(a)
        if col%2==0:
            left=a
        else:
            j=(col-2)//2
            pair=list(map(max,left,a))
            if row%2==0:
                prev[j]=pair
            else:
                pools.append(list(map(max,pair,prev[j])))
    assert len(pools)==169 and len(w)==676
    for addr,weights in enumerate(w):
        feature=pools[addr//4][addr%4]
        for c,weight in enumerate(weights):
            scores[c]+=feature*weight
    return windows,conv,relu,pools,scores

def main():
    data=np.load(ROOT/'vectors'/'digits.npz')
    ramp=(np.arange(784)%256).reshape(28,28)
    images=[*data['images'],ramp*0,ramp*0+255,ramp,(ramp%2)*255]
    names=('pixels','windows','conv','relu','pool','scores','digits')
    files={n:[] for n in names}
    assert len(images)==14
    for i,im in enumerate(images):
        gold=infer(im)
        for a,b in zip(gold,streaming(im)):
            np.testing.assert_array_equal(a.ravel(),np.ravel(b))
        digit=gold[-1].argmax()
        actual=int(data['labels'][i]) if i<10 else 'pattern'
        print(f'Frame {i:2d} label={actual} reference={digit} streaming=PASS')
        for name,arr,channels,bits in zip(names,(im,*gold,np.array([digit])),
                                          (1,9,4,4,4,10,1),(8,8,32,8,8,32,4)):
            for row in arr.reshape(-1,channels):
                files[name].append(''.join(f'{int(v)%(1<<bits):0{bits//4}x}' for v in row[::-1]))
    for name,lines in files.items():
        path=ROOT/'vectors'/(name+'.hex')
        text='\n'.join(lines)+'\n'
        if '--write' in sys.argv:
            path.write_text(text)
        else:
            assert path.read_text()==text, f'Mismatch in {name}'
    print('PASS: integer models agree at every layer on 14 frames')
if __name__=='__main__':
    main()
