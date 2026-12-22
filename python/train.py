"""Train a small CNN from scratch and export two's complement ROMs."""
from pathlib import Path
import numpy as np
from sklearn.datasets import load_digits
from sklearn.model_selection import train_test_split
from sklearn.metrics import confusion_matrix
from threadpoolctl import threadpool_limits
from reference import infer, image28

ROOT = Path(__file__).resolve().parents[1]
rng = np.random.default_rng(42)

def export(name, data, bits):
    # First element of each row occupies the least significant bits.
    a = np.asarray(data, dtype=np.int64)
    assert a.min() >= -(2**(bits-1)) and a.max() < 2**(bits-1)
    lines = [''.join(f'{int(v) % (1<<bits):0{bits//4}x}' for v in row[::-1]) for row in a]
    (ROOT/'weights'/name).write_text('\n'.join(lines)+'\n')

def train():
    data = load_digits()
    images = np.array([image28(x) for x in data.images])
    y = data.target
    train_idx, test_idx = train_test_split(np.arange(len(y)), test_size=0.2,
                                           random_state=42, stratify=y)
    patches = np.lib.stride_tricks.sliding_window_view(images.astype('f')/255, (3,3), axis=(1,2))
    # Reorder as [image, pooled position, four neighbours, nine taps].
    patches = patches.reshape(-1,13,2,13,2,9).transpose(0,1,3,2,4,5).reshape(-1,169,4,9).copy()
    params = [rng.normal(0,.32,(9,4)).astype('f'), np.zeros(4,'f'),
              rng.normal(0,.05,(676,10)).astype('f'), np.zeros(10,'f')]
    k,b,w,c = params
    m = [np.zeros_like(p) for p in params]
    v = [np.zeros_like(p) for p in params]
    t = 0
    for epoch in range(32):
        order = rng.permutation(train_idx)
        for pos in range(0,len(order),64):
            idx = order[pos:pos+64]
            t += 1
            x = patches[idx].reshape(-1,9)
            conv = (x @ k + b).reshape(-1,169,4,4)
            pool = np.maximum(conv.max(axis=2),0).reshape(len(idx),676)
            logits = pool @ w + c
            grad = np.exp(logits-logits.max(axis=1,keepdims=True))
            grad /= grad.sum(axis=1,keepdims=True)
            grad[np.arange(len(idx)),y[idx]] -= 1
            grad /= len(idx)
            dpool = ((grad @ w.T)*(pool>0)).reshape(-1,169,1,4)
            dconv = np.zeros_like(conv)
            np.put_along_axis(dconv,conv.argmax(axis=2,keepdims=True),dpool,axis=2)
            dconv = dconv.reshape(-1,4)
            grads = [x.T @ dconv, dconv.sum(0), pool.T @ grad + .0003*w, grad.sum(0)]
            lr = .003 if epoch<24 else .001
            for j,(param,g) in enumerate(zip(params,grads)):
                m[j] = .9*m[j]+.1*g
                v[j] = .999*v[j]+.001*g*g
                param -= lr*(m[j]/(1-.9**t))/(np.sqrt(v[j]/(1-.999**t))+1e-8)
    # Conv scale 64, FC scale 256. ReLU output scale 255*64/256.
    qk = np.clip(np.rint(k*64),-127,127)
    qw = np.clip(np.rint(w*256),-127,127)
    export('kernel.hex',qk,8)
    export('conv_bias.hex',np.rint(b*255*64).reshape(1,4),32)
    export('dense.hex',qw,8)
    export('dense_bias.hex',np.rint(c*255*64).reshape(1,10),32)
    conv = (patches[test_idx].reshape(-1,9)@k+b).reshape(-1,169,4,4)
    scores = np.maximum(conv.max(axis=2),0).reshape(-1,676)@w+c
    fp = scores.argmax(axis=1)
    quant = np.array([infer(im)[-1].argmax() for im in images[test_idx]])
    truth = y[test_idx]
    report = ['UCI / scikit-learn digits, stratified split, seed 42',
              f'Train {len(train_idx)}, holdout {len(test_idx)}',
              f'Float {sum(fp==truth)}/{len(truth)} ({np.mean(fp==truth):.2%})',
              f'Integer {sum(quant==truth)}/{len(truth)} ({np.mean(quant==truth):.2%})',
              f'Float and integer predictions agree on {sum(fp==quant)}/{len(truth)}',
              'Integer confusion matrix (true rows, predicted columns)',str(confusion_matrix(truth,quant))]
    print(*report,sep='\n')
    (ROOT/'reports'/'accuracy.txt').write_text('\n'.join(report)+'\n')
    # One sample per digit, selected by ground truth only.
    chosen = [test_idx[np.flatnonzero(truth==label)[0]] for label in range(10)]
    np.savez(ROOT/'vectors'/'digits.npz', images=images[chosen], labels=y[chosen], indices=chosen)

if __name__ == '__main__':
    with threadpool_limits(limits=1):
        train()
