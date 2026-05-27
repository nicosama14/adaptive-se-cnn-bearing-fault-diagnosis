# Adaptive SE-CNN Bearing Fault Diagnosis

Adaptive multi-view scalogram fusion framework with SE-CNNs for robust bearing fault diagnosis under noisy and real industrial conditions.

This repository contains the MATLAB implementation of the paper:

**Multi-view Scalogram Fusion with Adaptive SE-CNNs for Bearing Fault Diagnosis**

The project proposes an adaptive multi-view vibration-based fault diagnosis framework that combines signal processing, time-frequency representations, and convolutional neural networks with a Group-level squeeze-and-excitation gating mechanism. The method is designed to improve robustness under noisy conditions and to support validation on real industrial machine data.

## Overview

Rolling-element bearings are critical components in rotating machinery. Their failure can lead to performance degradation, unplanned downtime, and safety risks. Traditional vibration-based fault diagnosis methods such as FFT and envelope analysis are useful, but they may become unreliable when fault signatures are weak, noisy, or non-stationary.

This project addresses this problem by generating multiple physically meaningful scalogram views from each vibration signal and adaptively fusing them using a Group-level SE-CNN architecture.

The main idea is to avoid relying on a single representation. Instead, the model learns how much importance to assign to each view depending on the input sample.

## Main Features

- MATLAB-based end-to-end implementation
- Vibration signal preprocessing and segmentation
- Envelope analysis using the Hilbert transform
- Kurtogram-guided band-pass filtering
- Continuous wavelet transform scalogram generation
- Multi-view scalogram fusion
- Adaptive Group-level squeeze-and-excitation gating
- CNN-based bearing fault classification
- CNN-SVM and SE-CNN-SVM variants
- Robustness evaluation under additive white Gaussian noise
- Validation using real industrial machine vibration data

## Methodology

For each vibration segment, four complementary signal views are generated:

| View | Description |
|---|---|
| `R` | Raw vibration signal |
| `F` | Kurtogram-based filtered signal |
| `E` | Envelope of the raw signal |
| `FE` | Envelope of the filtered signal |

Each view is converted into a CWT scalogram. The scalograms are resized to `224 × 224` and represented as RGB images. Depending on the experiment, different combinations of views are stacked along the channel dimension:

```text
R + F
R + F + E
R + F + E + FE

The stacked multi-view tensor is passed through an Adaptive Group-SE gate. This module assigns one adaptive weight to each signal view, allowing the network to emphasize informative representations and suppress noise-dominated views.

## Proposed Architecture

The proposed model consists of:

1. Multi-view scalogram input
2. Adaptive Group-SE gate
3. CNN feature extraction blocks
4. Global average pooling
5. Softmax classifier or SVM classifier

The CNN backbone uses convolutional blocks with batch normalization, ReLU activation, and max pooling. An optional SE recalibration module can also be applied at an intermediate feature level.

## Dataset

The main experimental validation is performed using the MFPT bearing fault dataset, including:

- Healthy baseline condition
- Outer race fault condition
- Inner race fault condition

The original vibration signals are resampled to a common sampling frequency and segmented into fixed-length windows. The project also evaluates the trained models on real industrial vibration measurements from three machines:

- Machine 1: Boiler
- Machine 2: Ammonia compressor
- Machine 3: Air compressor

Raw datasets are not included in this repository due to size, licensing, and practical storage considerations.

## Noise Robustness Evaluation

To evaluate robustness, additive white Gaussian noise is injected into the original vibration signals at different SNR levels.

Two main evaluation protocols are considered:

- Clean training / noisy testing
- Models are trained on clean scalograms and evaluated on noisy test data.
- Mixed training / clean validation and testing
- Noisy samples are added only to the training split, while validation and test sets remain clean.

The evaluated SNR range includes severe and mild noise conditions.

## Real Industrial Validation

The trained models are also evaluated on unlabeled real industrial machine data.

Because detailed ground-truth labels are not available for all industrial measurements, the validation includes:

- Faulty share estimation
- Prediction repeatability across recordings
- Coverage analysis
- Physics-based health index using RMS, kurtosis, and crest factor
- Field Validation Score combining physics consistency, repeatability, and coverage
- Qualitative expert-labeled subset validation

This provides a practical assessment of model behavior under realistic industrial conditions.

## Requirements

This project was developed entirely in MATLAB.

Recommended environment:

- MATLAB R2025b or later
- Deep Learning Toolbox
- Signal Processing Toolbox
- Wavelet Toolbox
- Statistics and Machine Learning Toolbox
- Parallel Computing Toolbox

GPU acceleration is recommended for CNN training.

The experiments reported in the paper were performed using MATLAB with GPU acceleration on a system equipped with an NVIDIA GeForce RTX 4060 Laptop GPU.

## Main Results

The experiments show that:

- Single-view models are more sensitive to severe noise.
- Multi-view fusion improves robustness compared with individual scalogram views.
- Naive fusion does not always improve performance when noisy views are included.
- Adaptive Group-SE gating improves robustness by reweighting signal views.
- SE-CNN and SE-CNN-SVM variants provide strong performance under noisy conditions.
- The proposed adaptive fusion approach shows consistent behavior on real industrial vibration data.

## Notes

Large raw datasets, generated scalogram datasets, trained checkpoints, and intermediate outputs are not included in this repository.

The repository is intended to provide the MATLAB implementation, selected result files, and documentation for reproducibility and research portfolio purposes.

## Citation

If you use this code or methodology, please cite the related paper:

N. Salguero, J. Loayza, N. Iqbal, and B. Brahmi,
"Multi-view Scalogram Fusion with Adaptive SE-CNNs for Bearing Fault Diagnosis."

## Author

Nicolás Salguero
M.S. Student in Electrical Engineering
King Fahd University of Petroleum and Minerals