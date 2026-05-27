% ============== realworld_scalograms_subset.m ==============
% Generate 4 scalograms (R, F, E, FE) only for a uniformly spaced subset
% of segments from real-world recordings segmented previously.
%
% Input files: <inputRoot>/*_segments.mat
%   Each contains: meta.fs, starts, ch1/ch2/ch3 (19200 x 210)
% Output PNGs: 224x224 RGB (jet), names: <rec>_ch<k>_segXXXX_<TYPE>.png
%
% Notes:
% - R: raw segment scalogram
% - F: bandpass-filtered (kurtogram-derived band) segment scalogram
% - E: envelope of raw segment (envspectrum) scalogram
% - FE: envelope of filtered segment (band-limited envspectrum) scalogram
% - Optional resampling to match training FS (e.g., MFPT 48828 Hz)

clear; clc; close all;

%% ============================ PATHS ============================
inputRoot  = "D:\KFUPM\Courses\Image Processing\Project\adaptive_fusion\Real-World\segments";
outputRoot = "D:\KFUPM\Courses\Image Processing\Project\adaptive_fusion\Real-World\scalograms_subset";
if ~exist(outputRoot, 'dir'), mkdir(outputRoot); end

%% ======================= GENERAL OPTIONS =======================
% Picks per channel (uniformly spaced over available segments)
picksPerChannel = 10;           % set e.g., 10, 17, 25, etc.

% Sampling / wavelet
matchTrainingFS = true;         % resample segments to targetFS if meta.fs differs
targetFS        = 48828;        % MFPT training FS (kept consistent with your models)
waveletName     = 'amor';
imageSize       = [224 224];
colormapName    = 'jet';
freqFloorHz     = 1;            % lower frequency bound for CWT

% Kurtogram + filter
levelKurt   = 8;
filterOrder = 200;

% Preview (false = no figures)
previewMode = false;

%% ===================== ENUMERATE SEGMENT FILES ==================
files = dir(fullfile(inputRoot, '*_segments.mat'));
[~,ix] = sort({files.name}); files = files(ix);
assert(~isempty(files), 'No *_segments.mat files in %s', inputRoot);

%% ============================ MAIN LOOP =========================
for k = 1:numel(files)
    inMat = fullfile(files(k).folder, files(k).name);
    [~, recBase] = fileparts(inMat);

    S = load(inMat);  % expects variables: meta, starts, ch1, ch2, ch3
    assert(isfield(S,'meta') && isfield(S,'ch1') && isfield(S,'ch2') && isfield(S,'ch3'), ...
        'File %s missing required variables.', files(k).name);

    fs   = double(S.meta.fs);
    chs  = {S.ch1, S.ch2, S.ch3};  % each [segLen x nSeg]
    nSeg = size(S.ch1,2);
    segLen = size(S.ch1,1);

    % Uniform picks per channel
    if picksPerChannel >= nSeg
        pickIdx = 1:nSeg;
    else
        pickIdx = unique(round(linspace(1, nSeg, picksPerChannel)));
    end

    % Output folder for this recording
    outRec = fullfile(outputRoot, recBase);
    if ~exist(outRec, 'dir'), mkdir(outRec); end

    fprintf('Recording: %s | fs=%.0f Hz | segLen=%d | nSeg=%d | picks=%d\n', ...
        recBase, fs, segLen, nSeg, numel(pickIdx));

    for ch = 1:3
        X = double(chs{ch});   % [segLen x nSeg]
        outCh = fullfile(outRec, sprintf('ch%d', ch));
        if ~exist(outCh, 'dir'), mkdir(outCh); end

        for pi = 1:numel(pickIdx)
            si = pickIdx(pi);
            seg = X(:, si);

            % Optional resample to targetFS to match training FS
            fsEff = fs;
            if matchTrainingFS && fs ~= targetFS
                seg   = resample(seg, targetFS, fs);
                fsEff = targetFS;
            end

            % --------- R: raw scalogram ---------
            fLims = [freqFloorHz fsEff/2];
            cR = abs(cwt(seg, fsEff, waveletName, 'FrequencyLimits', fLims));

            % --------- Kurtogram-derived band ---------
            try
                [~,~,~,fc,~,bw] = kurtogram(seg, fsEff, levelKurt);
                lowF  = max(freqFloorHz, fc - bw/2);
                highF = min(fsEff/2 - 1, fc + bw/2);
                if ~(isfinite(lowF) && isfinite(highF) && highF > lowF)
                    lowF = max(freqFloorHz, 500); highF = min(fsEff/2 - 1, 8000);
                end
            catch
                lowF = max(freqFloorHz, 500); highF = min(fsEff/2 - 1, 8000);
            end

            % --------- Bandpass filter (for F, FE) ---------
            bpf = designfilt('bandpassfir','FilterOrder',filterOrder, ...
                             'CutoffFrequency1', lowF, 'CutoffFrequency2', highF, ...
                             'SampleRate', fsEff);
            segF = filtfilt(bpf, seg);

            % --------- Envelopes (raw and filtered) ---------
            [~, ~, segE,  ~] = envspectrum(seg,  fsEff);
            [~, ~, segFE, ~] = envspectrum(segF, fsEff, 'FilterOrder',filterOrder, ...
                                                       'Band', [lowF, highF]);
            if numel(segE)  ~= numel(seg),  segE  = adjust_len(segE,  numel(seg));  end
            if numel(segFE) ~= numel(seg),  segFE = adjust_len(segFE, numel(seg));  end

            % --------- F, E, FE scalograms ---------
            cF  = abs(cwt(segF,  fsEff, waveletName, 'FrequencyLimits', fLims));
            cE  = abs(cwt(segE,  fsEff, waveletName, 'FrequencyLimits', fLims));
            cFE = abs(cwt(segFE, fsEff, waveletName, 'FrequencyLimits', fLims));

            if previewMode
                fig = figure('Name', sprintf('%s | ch%d | seg %d', recBase, ch, si), ...
                             'Units','pixels','Position',[100 100 1100 800],'Color','w');
                tl = tiledlayout(fig,2,2,'TileSpacing','compact','Padding','compact');
                nexttile; imagesc(cR);  axis off; set(gca,'YDir','normal'); colormap(colormapName); title('R');
                nexttile; imagesc(cF);  axis off; set(gca,'YDir','normal'); colormap(colormapName); title(sprintf('F [%g %g] Hz',round(lowF),round(highF)));
                nexttile; imagesc(cE);  axis off; set(gca,'YDir','normal'); colormap(colormapName); title('E');
                nexttile; imagesc(cFE); axis off; set(gca,'YDir','normal'); colormap(colormapName); title('FE');
                drawnow; close(fig);
            end

            % --------- Save 4 PNGs ---------
            segTag = sprintf('seg%04d', si);
            base   = sprintf('%s_ch%d_%s', recBase, ch, segTag);

            writeScalogramPNG(cR,  fullfile(outCh, sprintf('%s_R.png',  base)), imageSize, colormapName);
            writeScalogramPNG(cF,  fullfile(outCh, sprintf('%s_F.png',  base)), imageSize, colormapName);
            writeScalogramPNG(cE,  fullfile(outCh, sprintf('%s_E.png',  base)), imageSize, colormapName);
            writeScalogramPNG(cFE, fullfile(outCh, sprintf('%s_FE.png', base)), imageSize, colormapName);

            if mod(pi, 10) == 0
                fprintf('  %s ch%d: %d/%d saved\n', recBase, ch, pi, numel(pickIdx));
            end
        end
    end

    fprintf('Done: %s → %d picks/channel × 3 channels (4 images per pick)\n', ...
        recBase, numel(pickIdx));
end
fprintf('\nAll scalograms saved under: %s\n', outputRoot);

%% --------------------------- HELPERS ---------------------------
function writeScalogramPNG(M, outPath, imageSize, cmapName)
    if ~exist(fileparts(outPath), 'dir'), mkdir(fileparts(outPath)); end
    A = mat2gray(M);
    A = flipud(A); % match imagesc + YDir normal
    I = ind2rgb(gray2ind(A,256), feval(cmapName,256));
    I = imresize(I, imageSize);
    imwrite(I, outPath);
end

function v = adjust_len(v, N)
    v = v(:);
    if numel(v) >= N
        v = v(1:N);
    else
        v = [v; repmat(v(end), N-numel(v), 1)];
    end
end
% ===================== end of file =====================
