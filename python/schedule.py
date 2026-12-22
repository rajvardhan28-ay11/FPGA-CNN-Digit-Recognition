"""Independent clock schedule check for the RTL controller. No HDL simulation."""
import numpy as np
from reference import ROOT

def check(frame, gaps):
    # Model the three valid pipeline registers and one-cycle dense ROM read.
    data = np.load(ROOT/'vectors'/'digits.npz')['images'][frame]
    pixels = iter(data.ravel())
    hold = set(gaps)
    state = 'RECEIVE'
    win = conv = pool = read = None
    accepted = issued = 0
    positions, reads = [], []
    for tick in range(1,4000):
        next_win = next_conv = next_pool = next_read = None
        if state=='RECEIVE' and tick not in hold:
            row,col=divmod(accepted,28)
            next(pixels)
            accepted += 1
            if row>=2 and col>=2:
                next_win=(row-2,col-2)
            if accepted==784:
                state='DRAIN'
        elif state=='DRAIN' and pool is not None and len(positions)==168:
            state='DENSE'
        elif state=='DENSE':
            next_read=issued
            issued+=1
            if issued==676:
                state='FLUSH'
        elif state=='FLUSH':
            state='RESULT'
        elif state=='RESULT':
            assert len(positions)==169
            assert reads==list(range(676))
            assert positions==[(r,c) for r in range(13) for c in range(13)]
            assert tick==1465+sum(t<=784+len(hold) for t in hold)
            return tick
        next_conv=win
        if conv is not None and conv[0]%2 and conv[1]%2:
            next_pool=(conv[0]//2,conv[1]//2)
        if pool is not None:
            positions.append(pool)
        if read is not None:
            reads.append(read)
        win,conv,pool,read=next_win,next_conv,next_pool,next_read
    raise AssertionError('timeout')

if __name__=='__main__':
    for f in range(10):
        gaps = range(1,1+47*18,18) if f%2 else []
        print('Schedule model, frame',f,'cycles',check(f,gaps))
