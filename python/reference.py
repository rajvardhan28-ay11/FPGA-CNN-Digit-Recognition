"""Integer reference model. Only NumPy is needed to check the ROMs."""
from pathlib import Path
import numpy as np
ROOT = Path(__file__).resolve().parents[1]

def image28(x):
    # Bilinear interpolation with corners aligned. Input 8x8, range 0..16.
    a = np.linspace(0,7,28)
    r = np.arange(8)
    rows = np.array([np.interp(a,r,row) for row in x])
    return np.rint(np.array([np.interp(a,r,col) for col in rows.T]).T*255/16).astype('uint8')

def rom(name, bits, count):
    words = (ROOT/'weights'/name).read_text().split()
    mask = (1<<bits)-1
    sign = 1<<(bits-1)
    assert all(len(s)==bits*count//4 for s in words)
    return np.array([[(((int(s,16)>>(j*bits)) & mask)^sign)-sign
                      for j in range(count)] for s in words],dtype=np.int64)

def infer(image):
    assert image.shape==(28,28) and image.min()>=0 and image.max()<256
    windows = np.lib.stride_tricks.sliding_window_view(image.astype(np.int64),(3,3))
    conv = windows.reshape(26,26,9) @ rom('kernel.hex',8,4) + rom('conv_bias.hex',32,4)
    activations = np.clip(conv >> 8,0,255)
    pool = activations.reshape(13,2,13,2,4).max(axis=(1,3))
    scores = pool.reshape(676) @ rom('dense.hex',8,10) + rom('dense_bias.hex',32,10)[0]
    return windows,conv,activations,pool,scores
