# Verification and waveform guide

The top module interface has changed. Use the supplied testbench, not the old three-port instantiation. No previous ModelSim project, absolute Windows path or saved waveform is required.

## What to look for

1. After reset, the testbench intentionally aborts a frame after 111 inputs. A new start clears counters and reloads ten biases.
2. When both input flags are high, the line buffer shifts once. The first complete window arrives with pixel 59, row 2 and column 2 using zero-based coordinates. Look at win_valid. Bits 7 through 0 of window hold the top-left sample.
3. On the next edge conv_valid marks four sums. Inspect sums in signed 32-bit slices and activation in unsigned bytes. The first two columns of every input row produce no valid window.
4. The first pool result uses four separate activations per channel. Each frame produces 676 convolution events and 169 packed pooling events.
5. The DENSE state reads addresses 0 through 675. One edge later the weight and feature are accumulated. FLUSH accepts the last product. RESULT captures the maximum score index.
6. Done is high for one cycle. Score j occupies bits 32j through 32j+31. The testbench checks every score, including the losing classes.

## Timing model

| State | Code | Expected cycles after start |
| --- | ---: | ---: |
| RECEIVE | 1 | 784 plus stalled cycles |
| DRAIN | 2 | 3 |
| DENSE | 3 | 676 |
| FLUSH | 4 | 1 |
| RESULT | 5 | 1 |

A continuous frame should take 1,465 clocks from the start edge. Odd-numbered test frames add 47 stalls for a total of 1,512 clocks. These are design calculations checked by the Python schedule model. The testbench clock period of 10 ns is a simulation stimulus only.

## Interpreting checks

The first ten frames are the first holdout sample of each label 0 through 9. Their model predictions are 0, 6, 2, 3, 4, 5, 6, 7, 8, 9. Frame 1 is misclassified. A correct RTL implementation should reproduce that prediction. The remaining frames are black, white, an 8-bit wrapping ramp and alternating black/white columns.

The checker compares 9,464 windows, 9,464 convolution vectors, 9,464 activation vectors, 2,366 pooled vectors, 140 signed class scores and 14 predicted indices. It also probes ties and signed comparison, ignores a start while busy and checks reset recovery. It reports the first disagreement and includes a timeout.

The Python checks validate numerical data and expected scheduling independently of RTL execution. Preserve simulation logs from a real HDL run before reporting verification. For a first hardware demonstration, drive the 784 bytes of a single frame from an initialized ROM through the handshake and capture digit on done. Choose the board and clock before assigning pins.
