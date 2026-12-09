# Adaptive SE-CNN Bearing Fault Diagnosis

This research companion studies whether combining vibration views improves bearing diagnosis under noise. The method converts four signal views into continuous wavelet transform (CWT) scalograms and uses a group-level squeeze-and-excitation (SE) gate to weight the views for each sample. [Read the paper](https://doi.org/10.1109/TII.2026.3684180)

## Start with the MFPT explorer

The explorer lets you open a public vibration recording, choose a 0.40 s window, and compare the four images that the method uses as inputs.

### 1. Prepare the recordings

Download version 1 of the [MFPT dataset mirror](https://www.kaggle.com/datasets/emperorpein/mfpt-fault-datasets) cited by the paper. Keep the ZIP and recordings outside the checkout. From the repository root, run this with Python 3.11 or newer. Choose a new output folder under an existing parent.

```text
python code/mfpt/prepare_mfpt.py "/path/to/mfpt-fault-datasets.zip" "/path/to/raw_data"
```

The command verifies 20 files against the [recording inventory](code/mfpt/mfpt_v1_recordings.csv) and extracts the baseline, inner-race fault, and outer-race fault recordings.

### 2. Explore a window

From the repository root in MATLAB, run:

```matlab
addpath(fullfile(pwd, "code", "mfpt"))
mfpt_scalogram_explorer
```

Select **Open MFPT recording** and choose an extracted MAT file, such as `baseline_1.mat`. Set **First sample** to `40001` and click **Show window** to try another part of that recording. The app displays the sample interval, processing rate and selected filter band. Copy the displayed MATLAB command to replay the exact window.

| View | What it shows |
| --- | --- |
| **R** | How the frequency content of the raw vibration changes over the window. |
| **F** | Vibration in the frequency band where the kurtogram finds strong impulses. |
| **E** | How the amplitude of the raw vibration changes over time. |
| **FE** | How the amplitude changes after isolating the selected frequency band. |

Each view is normalized independently to make its structure visible. The explorer requires Signal Processing, Wavelet, and Image Processing toolboxes.

<details>
<summary>Replay a window without the interface</summary>

```matlab
addpath(fullfile(pwd, "code", "mfpt"))
[images, window] = generate_mfpt_scalograms("/path/to/raw_data/baseline_1.mat", 1);
montage({images.R, images.F, images.E, images.FE}, "Size", [2 2])
```

The second argument is the first sample at the original recording rate. The function returns four 224 × 224 RGB images and the window metadata.

</details>

The explorer reproduces the four-view preprocessing for a chosen window. Recomputing the reported MFPT metrics requires the original experiment splits, training and evaluation pipeline.

## Code layout

| Directory | Use |
| --- | --- |
| [`code/mfpt/`](code/mfpt/) | Download verification, [MATLAB explorer](code/mfpt/mfpt_scalogram_explorer.m), and [scripted replay](code/mfpt/generate_mfpt_scalograms.m). |
| [`code/+secnn/`](code/+secnn/) | Shared MATLAB utilities for the four CWT views and RGB encoding. |
| [`code/real_world/`](code/real_world/) | Industrial processing and inference using restricted external inputs. |

## Industrial MATLAB scripts

| Script | Role |
| --- | --- |
| [`data_segmentation.m`](code/real_world/data_segmentation.m) | Reads recordings named `machine<id>_<recording>.mat`, with `s.fs` in Hz and an `N × 3` matrix in `s.data`. Writes segment MAT files and a CSV manifest. |
| [`scalograms_generation.m`](code/real_world/scalograms_generation.m) | Reads the segment MAT files and generates the four 224 × 224 RGB scalograms for selected windows. |
| [`GroupSELayer.m`](code/real_world/GroupSELayer.m) | Implements one softmax weight per view and sample. |
| [`test_all_models.m`](code/real_world/test_all_models.m) | Loads trained CNN and SVM models, evaluates scalograms, and saves per-machine and similarity plots. The labeled-subset accuracy overlays use fixed reference values. |

The order is segmentation, scalogram generation, then inference. The scripts use absolute paths that must be set for the local recordings, segment folders, and checkpoints. Add `code/real_world` to the MATLAB path for `GroupSELayer`. The evaluator lists the expected checkpoints in its model registry. The industrial recordings are confidential, and checkpoints and expert labels are external inputs.

The paper reports MATLAB R2025b. The scripts use Signal Processing Toolbox for filtering and envelope analysis, Wavelet Toolbox for CWT, Image Processing Toolbox for the RGB scalograms, Deep Learning Toolbox for network inference and the custom layer, and Statistics and Machine Learning Toolbox for SVM inference and clustering. Parallel Computing Toolbox supports the optional GPU path.

## Saved figures

The [results directory](results/) contains accuracy-versus-SNR plots for MFPT and industrial comparisons. These are archived exports. The machine 2 and 3 accuracy overlays have unresolved label provenance. The MFPT preparation command was verified with all 20 recordings. The MFPT explorer and scripted example were tested in MATLAB R2026a. End-to-end training and inference remain unverified.

## Citation

N. Salguero, J. Loayza, N. Iqbal, and B. Brahmi, “Multiview Scalogram Fusion With Adaptive SE-CNNs for Bearing Fault Diagnosis,” *IEEE Transactions on Industrial Informatics*, vol. 22, no. 8, pp. 7278–7289, Aug. 2026. [DOI 10.1109/TII.2026.3684180](https://doi.org/10.1109/TII.2026.3684180) · [Citation metadata](CITATION.cff)

## License and data access

The repository does not currently specify a software license. Obtain permission from the rights holders for reuse or redistribution. The MFPT recordings are obtained separately from the dataset provider and are subject to its terms.
