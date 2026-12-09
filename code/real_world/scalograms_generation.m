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
addpath(fileparts(fileparts(mfilename('fullpath'))));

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

            [views, filterBandHz] = secnn.computeScalogramViews( ...
                seg, fsEff, waveletName, freqFloorHz, levelKurt, filterOrder);

            if previewMode
                fig = figure('Name', sprintf('%s | ch%d | seg %d', recBase, ch, si), ...
                             'Units','pixels','Position',[100 100 1100 800],'Color','w');
                tl = tiledlayout(fig,2,2,'TileSpacing','compact','Padding','compact');
                nexttile; imagesc(views.R);  axis off; set(gca,'YDir','normal'); colormap(colormapName); title('R');
                nexttile; imagesc(views.F);  axis off; set(gca,'YDir','normal'); colormap(colormapName); title(sprintf('F [%g %g] Hz',round(filterBandHz(1)),round(filterBandHz(2))));
                nexttile; imagesc(views.E);  axis off; set(gca,'YDir','normal'); colormap(colormapName); title('E');
                nexttile; imagesc(views.FE); axis off; set(gca,'YDir','normal'); colormap(colormapName); title('FE');
                drawnow; close(fig);
            end

            % --------- Save 4 PNGs ---------
            segTag = sprintf('seg%04d', si);
            base   = sprintf('%s_ch%d_%s', recBase, ch, segTag);

            writeScalogramPNG(views.R,  fullfile(outCh, sprintf('%s_R.png',  base)), imageSize, colormapName);
            writeScalogramPNG(views.F,  fullfile(outCh, sprintf('%s_F.png',  base)), imageSize, colormapName);
            writeScalogramPNG(views.E,  fullfile(outCh, sprintf('%s_E.png',  base)), imageSize, colormapName);
            writeScalogramPNG(views.FE, fullfile(outCh, sprintf('%s_FE.png', base)), imageSize, colormapName);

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
    imwrite(secnn.toRgbScalogram(M, imageSize, cmapName), outPath);
end
% ===================== end of file =====================
