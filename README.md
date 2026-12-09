# Adaptive SE-CNN Bearing Fault Diagnosis

This research companion studies whether combining vibration views improves bearing diagnosis under noise. The method converts four signal views into continuous wavelet transform (CWT) scalograms and uses a group-level squeeze-and-excitation (SE) gate to weight the views for each sample.

The views are raw vibration (`R`), kurtogram-guided band-pass filtered vibration (`F`), the raw envelope (`E`), and the filtered envelope (`FE`). [Read the paper](https://doi.org/10.1109/TII.2026.3684180)

## Prepare the MFPT dataset

Download version 1 of the [MFPT mirror cited by the paper](https://www.kaggle.com/datasets/emperorpein/mfpt-fault-datasets). Keep the ZIP and the extracted files outside the repository. The [version 1 download endpoint](https://www.kaggle.com/api/v1/datasets/download/emperorpein/mfpt-fault-datasets?datasetVersionNumber=1) serves the same archive.

Run the following from the repository root with Python 3.11 or newer. Use your own paths and choose a new output directory with an existing parent.

```text
python code/mfpt/prepare_mfpt.py "/path/to/mfpt-fault-datasets.zip" "/path/to/raw_data"
```

The command checks file sizes and SHA-256 hashes against the [recording inventory](code/mfpt/mfpt_v1_recordings.csv) and stages 20 MAT files: three baseline, seven inner-race fault, and ten outer-race fault recordings. This step prepares the raw data. Recomputing the MFPT results still requires the benchmark segmentation, splits, training and evaluation pipeline.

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

The [results directory](results/) contains accuracy-versus-SNR plots for MFPT and industrial comparisons. These are archived exports. The machine 2 and 3 accuracy overlays have unresolved label provenance. The MFPT preparation command was verified with all 20 recordings. End-to-end training and inference from this checkout remain unverified.

## Citation

N. Salguero, J. Loayza, N. Iqbal, and B. Brahmi, “Multiview Scalogram Fusion With Adaptive SE-CNNs for Bearing Fault Diagnosis,” *IEEE Transactions on Industrial Informatics*, vol. 22, no. 8, pp. 7278–7289, Aug. 2026. [DOI 10.1109/TII.2026.3684180](https://doi.org/10.1109/TII.2026.3684180) · [Citation metadata](CITATION.cff)

## License and data access

The repository does not currently specify a software license. Obtain permission from the rights holders for reuse or redistribution. The MFPT recordings are obtained separately from the dataset provider and are subject to its terms.
