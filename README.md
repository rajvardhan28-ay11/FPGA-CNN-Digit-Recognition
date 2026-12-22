# FPGA-Based Quantized CNN Accelerator for Handwritten Digit Recognition

A streaming Verilog-2005 design for classifying a grayscale digit. It reads one pixel per accepted clock, computes four feature maps, then runs ten signed dot products in parallel. The repository includes a trained model, FPGA ROM initialization files, Python reference code and a self-checking RTL testbench.

**Verification status** — The numerical reference, independent streaming arithmetic model and Python scheduling checks have run. HDL simulation, synthesis, timing closure and hardware testing are pending. The workflow in `.github/workflows/verify.yml` runs reference checks, Icarus Verilog and generic Yosys synthesis on GitHub when Actions is enabled.

## Results

| Evaluation | Result |
| --- | ---: |
| Training / holdout images | 1,437 / 360 |
| Floating-point Python CNN | 350/360 (97.22%) |
| Exported integer model | 349/360 (96.94%) |
| Agreement between float and integer predictions | 359/360 |
| Independent integer model checks | All layers on 14 frames |
| Expected clocks from accepted start to done, continuous input | 1,465 |

![Holdout classification counts](docs/accuracy.svg)

The dataset is scikit-learn's 8×8 handwritten digits, bilinearly resized to 28×28. This evaluation uses a stratified image-level split with seed 42. It does not measure MNIST performance, writer-independent accuracy or FPGA throughput. Per-image predictions and the confusion matrix are in [reports](reports/).

## Run in ModelSim or Questa

Extract the complete folder to a writable directory. In the Transcript window, change to the project root, where the four folders rtl, tb, weights and vectors are visible. Adjust the first line to your location.

```tcl
cd {D:/fpga-cnn}
do scripts/run.do
```

This compiles all RTL and the testbench, opens waves and runs through the frames. The testbench finishes automatically. To inspect signals before it exits, replace `run -all` with `run 16 us` in the script. The expected final message for a successful full run is:

```text
PASS: 14 RTL frames match all reference layers
```

A missing PASS, a FAIL, or an error reading HEX files requires investigation. [Read the waveform guide](docs/verification.md).

## Other simulation and synthesis options

From the repository root, with GNU Make, Icarus Verilog and Yosys installed:

```sh
make sim
make wave
make synth
```

The simulation log, optional VCD and generic synthesis report go under `build/`. The simulation target requires the PASS marker. No Python dependency is needed for RTL simulation with the included vectors.

For FPGA implementation choose your exact device and add the eight RTL files, with `cnn_top` as the top module. Keep ROM paths relative to the project root and verify that your tool includes the initial data. Supply a board wrapper, real clock constraints and pin assignments for the target. Connect an image source and capture the result only on done. Check device-specific resource usage and timing before claiming performance. An FPGA part, pinout and board clock have not been assumed.

## Microarchitecture

```mermaid
flowchart TD
    A["784 unsigned pixels"] --> B["58 delayed pixels and a 3 × 3 window"]
    B --> C["Four convolution filters"]
    K["Kernel and bias ROM"] --> C
    C --> D["ReLU and 8-bit requantization"]
    D --> E["2 × 2 max pool, stride 2"]
    E --> F["169 words of four features"]
    F --> G["Ten parallel MACs over 676 cycles"]
    W["Dense weights and biases"] --> G
    G --> H["Signed argmax and done"]
```

| Block | Function |
| --- | --- |
| linebuffer.v | Builds 676 valid windows. Stops on input gaps and excludes row boundaries. |
| conv3x3.v | Four independent 3×3 kernels, no padding, registered signed sums. |
| relu.v | Clips negative values to zero, shifts right eight and saturates at 255. |
| maxpool2x2.v | Compares horizontal pairs, then pairs from successive rows. |
| fully_connected.v | Stores 13×13×4 features and reads a packed ten-weight ROM. |
| mac.v | One signed accumulator per class, loaded with bias on frame start. |
| argmax.v | Compares ten signed scores. Lowest index wins a tie. |
| cnn_top.v | Controls input, pipeline drain, dense reads, final MAC and prediction. |

### External interface

All transfers occur on the rising edge of clk. Assert synchronous rst for at least one edge. Pulse start for one cycle while busy is low. Start and the first accepted pixel use separate edges. The controller ignores a start while busy.

Drive 784 unsigned bytes in row-major order, light strokes on a dark background. A pixel transfers only when pixel_valid and pixel_ready are both high. Hold valid and data until accepted. After the final input the controller lowers ready. Sample digit and scores when done pulses high. It is safe to start the next frame on the next rising edge. Reset aborts a frame.

| Port | Width | Direction |
| --- | ---: | --- |
| clk, rst, start, pixel_valid | 1 each | Input |
| pixel | 8 | Input |
| pixel_ready, busy, done | 1 each | Output |
| digit | 4 | Output |
| scores | 320 | Output, class 0 in the least significant 32 bits |

### Integer arithmetic

The training input is pixel divided by 255. Kernel weights use scale 64 and dense weights use 256. Each is rounded and clipped to the signed range −127 through 127. Both sets of biases are rounded at scale 255 × 64. Each convolution and each class score uses a signed 32-bit accumulator. Feature order is row, column, channel, with channel changing fastest. No softmax is needed to select the highest score.

```text
sum[c]    = bias[c] + Σ pixel[t] × kernel[t,c]
relu[c]   = clamp(sum[c] >> 8, 0, 255)
score[j]  = dense_bias[j] + Σ feature[i] × dense_weight[i,j]
```

Each HEX line is a packed word. Channel or class 0 occupies the least significant bits. The kernel has nine 32-bit words. The dense ROM has 676 words of 80 bits each. Bias files contain one word of 128 or 320 bits. Read the files from the project root.

## Python reproduction

Use Python 3.12. The bundled weights allow evaluation without retraining.

```sh
python -m pip install -r requirements.txt
python python/check.py
python python/schedule.py
python python/evaluate.py
```

To train a replacement model and regenerate **all** weights, evaluation files and test inputs, use `make train` followed by `make check` and `make sim`. This overwrites the bundled weights and vectors. Training uses Adam, 32 epochs, batches of up to 64 and a fixed seed. Numerical differences can occur across platforms.

## Data attribution

E. Alpaydin and C. Kaynak (1998), [Optical Recognition of Handwritten Digits](https://doi.org/10.24432/C50P49), UCI Machine Learning Repository, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Data accessed via scikit-learn's load_digits. The included sample inputs are resized, rescaled selections. The reference activations, predictions and evaluation plot are derived from the model.
