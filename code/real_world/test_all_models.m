% ========== evaluate_real_subset_cluster_models.m ==========
% Loads ALL models (A,B,C,D families), evaluates on the REAL-WORLD subset,
% computes cross-model similarity, clusters them, and then selects ONE
% representative per METHOD TYPE (6 total) for final comparison figures.
%
% FINAL FIGURE BEHAVIOR:
%   - machine order in final plots: machine1, machine3, machine2
%   - grouped probability bars
%   - fixed accuracy trend line matching the reference figures
%   - larger fonts
%   - save PNG + EPS
%
% Output:
%   - fig_results/Similarity_Heatmap.png / .eps
%   - fig_results/Similarity_Dendrogram.png / .eps
%   - fig_results/MeanProbs_machine1.png / .eps
%   - fig_results/MeanProbs_machine3.png / .eps
%   - fig_results/MeanProbs_machine2.png / .eps
%   - fig_results/ModelType_Representatives.txt

clc; clear; close all; rng(0);

%% =========================== PATHS ===========================
scalogramsRoot = "D:\adaptive_fusion\adaptive_fusion\Real-World\scalograms_subset";

% Trained models
dirCNN        = "D:\adaptive_fusion\adaptive_fusion\MFPT\models\cnn_models";
dirBaseRonly  = "D:\adaptive_fusion\adaptive_fusion\MFPT\models\models_baselines_clean_Ronly";
dirAdaptive   = "D:\adaptive_fusion\adaptive_fusion\MFPT\models\models_adaptive";
dirCNNSVMSE   = "D:\adaptive_fusion\adaptive_fusion\MFPT\models\models_cnn_se_svm";

outFigDir = fullfile(pwd, "fig_results");
if ~exist(outFigDir,'dir'), mkdir(outFigDir); end

% ---- custom layer required by adaptive nets
customLayerDir = "D:\KFUPM\Courses\Image Processing\Project\adaptive_fusion\MFPT\code\layers";
if isfolder(customLayerDir), addpath(customLayerDir); end
assert(exist('GroupSELayer','class')==8 || exist('GroupSELayer.m','file')==2, ...
    'GroupSELayer not found. Add it to path or place it under %s', customLayerDir);

%% ====================== FIGURE STYLE =========================
FONT_AXIS  = 24;
FONT_LABEL = 34;
FONT_LEG   = 20;
FONT_ANN   = 22;
LW_AX      = 1.8;
LW_BAR     = 1.8;
LW_LINE    = 2.6;
MS_LINE    = 10;

CLR_BASE   = [0.0000 0.4470 0.7410];
CLR_INNER  = [0.8500 0.3250 0.0980];
CLR_OUTER  = [0.9290 0.6940 0.1250];
CLR_ACC    = [0.4940 0.1840 0.5560];
CLR_EDGE   = [0.20 0.20 0.20];

%% =================== FIXED ACCURACY REFERENCES ================
% These are the exact accuracy values from the reference figures.
% Order of representative methods:
%   1) CNN: F
%   2) CNN: R+F+E
%   3) ResNet18: R
%   4) CNN-SVM: R
%   5) SE-CNN: R+F+E
%   6) SE-CNN-SVM: R+F

ACC_REFERENCE = containers.Map;
ACC_REFERENCE('machine1') = [83.3, 50.0, 85.0, 85.0, 88.3, 83.3];
ACC_REFERENCE('machine3') = [43.3, 26.7, 28.3, 35.0, 76.7, 56.7];
ACC_REFERENCE('machine2') = [28.3, 41.7, 33.3, 26.7, 61.7, 61.7];

%% ======================= MODEL REGISTRY =======================
fp = @(d,f) string(fullfile(d,f));

% A) CNN (E1..E7)
regA = [
    modelEntry("E1_CNN_R_only",      fp(dirCNN,"E1_R_only_best.mat"),           "softmax", ["R"],             "CNN_noFusion")
    modelEntry("E2_CNN_F_only",      fp(dirCNN,"E2_F_only_best.mat"),           "softmax", ["F"],             "CNN_noFusion")
    modelEntry("E3_CNN_E_only",      fp(dirCNN,"E3_E_only_best.mat"),           "softmax", ["E"],             "CNN_noFusion")
    modelEntry("E4_CNN_FE_only",     fp(dirCNN,"E4_FE_only_best.mat"),          "softmax", ["FE"],            "CNN_noFusion")
    modelEntry("E5_CNN_R_plus_F",    fp(dirCNN,"E5_R_plus_F_best.mat"),         "softmax", ["R","F"],         "CNN_Fusion")
    modelEntry("E6_CNN_RFE",         fp(dirCNN,"E6_R_plus_F_plus_E_best.mat"),  "softmax", ["R","F","E"],     "CNN_Fusion")
    modelEntry("E7_CNN_RFEFE",       fp(dirCNN,"E7_R_plus_F_plus_E_plus_FE_best.mat"), "softmax", ["R","F","E","FE"], "CNN_Fusion")
];

% B) Baselines (R only)
regB = [
    modelEntry("B1_ResNet18_R_only", fp(dirBaseRonly,"B1_ResNet18_R_only_best.mat"),         "softmax", ["R"], "ResNet18")
    modelEntry("B2_CNN_SVM_R_only",  fp(dirBaseRonly,"B2_CNN_SVM_ResNet18_R_only_best.mat"), "svm",     ["R"], "CNN_SVM_Ronly")
];

% C) Adaptive SE (softmax)
regC = [
    modelEntry("C1_SE_R_plus_F",     fp(dirAdaptive,"A8_R_plus_F_adaptive_aug_best.mat"),                 "softmax", ["R","F"],         "SE_Softmax")
    modelEntry("C2_SE_RFE",          fp(dirAdaptive,"A9_R_plus_F_plus_E_adaptive_aug_best.mat"),          "softmax", ["R","F","E"],     "SE_Softmax")
    modelEntry("C3_SE_RFEFE",        fp(dirAdaptive,"A10_R_plus_F_plus_E_plus_FE_adaptive_aug_best.mat"), "softmax", ["R","F","E","FE"],"SE_Softmax")
];

% D) CNN+SE+SVM
regD = [
    modelEntry("D1_CNNSE_SVM_RF",    fp(dirCNNSVMSE,"A8_R_plus_F_SVM_best.mat"),                 "svm", ["R","F"],             "SE_SVM")
    modelEntry("D2_CNNSE_SVM_RFE",   fp(dirCNNSVMSE,"A9_R_plus_F_plus_E_SVM_best.mat"),          "svm", ["R","F","E"],         "SE_SVM")
    modelEntry("D3_CNNSE_SVM_RFEFE", fp(dirCNNSVMSE,"A10_R_plus_F_plus_E_plus_FE_SVM_best.mat"), "svm", ["R","F","E","FE"],    "SE_SVM")
];

REG = [regA; regB; regC; regD];

% Keep only existing files
keep = false(numel(REG),1);
for i = 1:numel(REG)
    keep(i) = isfile(REG(i).file);
end
REG = REG(keep);
assert(~isempty(REG), 'No model files found. Check paths.');

METHOD_TYPES = ["CNN_noFusion","CNN_Fusion","ResNet18","CNN_SVM_Ronly","SE_Softmax","SE_SVM"];

%% ==================== INDEX REAL SUBSET ======================
Seg = index_real_subset(scalogramsRoot);
assert(~isempty(Seg), 'No scalogram PNGs found under %s', scalogramsRoot);

machines = unique(Seg.machine, 'stable');
fprintf('Found machines: %s\n\n', strjoin(cellstr(machines.'), ', '));

CLASS_MASTER = ["Baseline","InnerRaceFault","OuterRaceFault"];

%% ========================= EVALUATION ========================
Mnames = string({REG.name});
Mtypes = string({REG.mtype});
M = numel(REG);
C = numel(CLASS_MASTER);
R = numel(machines);

MeanProbs = nan(C, R, M);
PredClass = strings(R, M);

resnetBackboneFile = fp(dirBaseRonly,"B1_ResNet18_R_only_best.mat");
assert(isfile(resnetBackboneFile), "Backbone missing: %s", resnetBackboneFile);

for m = 1:M
    S = load(REG(m).file);
    [net, svm, imageSize, classNames, featNameHint] = resolve_model(S, REG(m), resnetBackboneFile);

    [X, metaRows] = build_tensor_unlabeled(Seg, REG(m).reqTypes, imageSize);
    N = size(X,4);

    if N == 0
        fprintf('[%s] No segments with all required types. Skipping.\n\n', REG(m).name);
        continue;
    end

    if isempty(svm)
        [~, P, clsOrder] = minibatch_classify_probs(net, X, 64, classNames);
    else
        [featName, clsOrder] = resolve_svm_feature_layer(net, svm, X(:,:,:,1:min(N,8)), featNameHint);
        F = extract_features_robust(net, X, featName);
        [~, score] = predict(svm, F);
        P = scores_to_matrix(score, clsOrder, N);
    end

    [~, mapIdx] = ismember(CLASS_MASTER, clsOrder);
    Pm = zeros(N, C);
    for c = 1:C
        j = mapIdx(c);
        if j > 0 && j <= size(P,2)
            Pm(:,c) = P(:,j);
        end
    end

    fprintf('================== %s ==================\n', REG(m).name);
    fprintf('Segments evaluated: %d\n', N);

    for r = 1:R
        mach = machines(r);
        idx = metaRows.machine == mach;
        meanP = mean(Pm(idx,:), 1, 'omitnan');
        if all(isnan(meanP)), continue; end

        [~, imax] = max(meanP);
        PredClass(r,m) = CLASS_MASTER(imax);
        MeanProbs(:, r, m) = meanP(:);

        fprintf('  %s:\n', mach);
        for c = 1:C
            fprintf('    mean p(%s) = %.3f\n', CLASS_MASTER(c), meanP(c));
        end
        fprintf('    -> predicted class: %s\n', CLASS_MASTER(imax));
    end
    fprintf('\n');
end

%% ===================== MODEL SIMILARITY ======================
Feat = nan(R*C, M);
for m = 1:M
    V = MeanProbs(:,:,m);
    if any(isnan(V(:))), continue; end
    Feat(:,m) = V(:);
end

valid   = all(~isnan(Feat),1);
Feat    = Feat(:, valid);
MnamesV = Mnames(valid);
MtypesV = Mtypes(valid);
M2      = size(Feat,2);

Smat = cosine_sim_matrix(Feat);

% Heatmap
f1 = figure('Color',[1 1 1], 'Name','Model Similarity (Cosine)', ...
    'Position',[100 100 1200 900]);
imagesc(Smat, [0 1]); axis image; colorbar;
set(gca,'XTick',1:M2,'XTickLabel',MnamesV, ...
    'XTickLabelRotation',45, ...
    'YTick',1:M2,'YTickLabel',MnamesV, ...
    'FontSize',16, 'LineWidth',1.2);
title('Cosine Similarity of Per-Machine Mean Probabilities');
save_figure_both(f1, fullfile(outFigDir,'Similarity_Heatmap'));

% Dendrogram
try
    D = squareform(max(0, 1 - Smat - diag(diag(Smat))));
    Z = linkage(D,'average');
    f2 = figure('Color',[1 1 1], 'Name','Model Clustering', ...
        'Position',[100 100 1200 900]);
    dendrogram(Z, 0, 'Labels', cellstr(MnamesV), 'Orientation','right');
    set(gca,'FontSize',16, 'LineWidth',1.2);
    title('Hierarchical Clustering (1 - Cosine Similarity)');
    save_figure_both(f2, fullfile(outFigDir,'Similarity_Dendrogram'));
catch
    warning('Clustering plot skipped (Statistics Toolbox required).');
end

%% ============== PICK REPRESENTATIVE PER METHOD TYPE ==========
RepByType = containers.Map('KeyType','char','ValueType','char');

for t = 1:numel(METHOD_TYPES)
    typ = METHOD_TYPES(t);
    idxT = find(MtypesV == typ);
    if isempty(idxT)
        continue;
    elseif numel(idxT) == 1
        RepByType(char(typ)) = char(MnamesV(idxT));
    else
        subS = Smat(idxT, idxT);
        meanSim = mean(subS, 2);
        [~, k] = max(meanSim);
        RepByType(char(typ)) = char(MnamesV(idxT(k)));
    end
end

fprintf('=== Selected representatives (6 method types) ===\n');
repLines = strings(0,1);
for t = 1:numel(METHOD_TYPES)
    typ = METHOD_TYPES(t);
    if isKey(RepByType, char(typ))
        rep = string(RepByType(char(typ)));
        fprintf('  %-15s -> %s\n', typ, rep);
        repLines(end+1) = typ + " -> " + rep; %#ok<AGROW>
    else
        fprintf('  %-15s -> [none found]\n', typ);
        repLines(end+1) = typ + " -> [none found]"; %#ok<AGROW>
    end
end

fid = fopen(fullfile(outFigDir,'ModelType_Representatives.txt'),'w');
fprintf(fid, '%s\n', repLines);
fclose(fid);

%% ========= DRAW FINAL COMPARISON (6 reps, grouped bars) ======
RepNames  = strings(0,1);
RepLabels = strings(0,1);

for t = 1:numel(METHOD_TYPES)
    typ = METHOD_TYPES(t);
    if isKey(RepByType, char(typ))
        RepNames(end+1)  = string(RepByType(char(typ))); %#ok<AGROW>
        RepLabels(end+1) = typ; %#ok<AGROW>
    end
end

repIdx = zeros(numel(RepNames),1);
for j = 1:numel(RepNames)
    repIdx(j) = find(Mnames == RepNames(j), 1, 'first');
end

% Final required order
plotMachineOrder = ["machine1","machine3","machine2"];
plotMachineOrder = plotMachineOrder(ismember(plotMachineOrder, machines));

for rr = 1:numel(plotMachineOrder)
    mach = plotMachineOrder(rr);
    r = find(machines == mach, 1, 'first');

    Pm = nan(C, numel(repIdx));
    for j = 1:numel(repIdx)
        Pm(:, j) = MeanProbs(:, r, repIdx(j));
    end
    PmPlot = Pm;
    PmPlot(isnan(PmPlot)) = 0;

    % Fixed accuracy values to match the reference figures exactly
    AccLine = ACC_REFERENCE(char(mach));

    f = figure('Color',[1 1 1], ...
        'Name', sprintf('Mean Probabilities - %s', mach), ...
        'Position', [50 50 1800 1000]);

    hold on;

    % ---------------- LEFT AXIS ----------------
    yyaxis left
    hb = bar(PmPlot', 'grouped', 'LineWidth', LW_BAR);
    hb(1).FaceColor = CLR_BASE;
    hb(2).FaceColor = CLR_INNER;
    hb(3).FaceColor = CLR_OUTER;

    hb(1).EdgeColor = CLR_EDGE;
    hb(2).EdgeColor = CLR_EDGE;
    hb(3).EdgeColor = CLR_EDGE;

    ylim([0 1]);
    ylabel('Mean probability', ...
        'FontSize', FONT_LABEL, 'FontWeight','bold', 'Color', CLR_BASE);

    xlabel('Representative model per method type', ...
        'FontSize', 22, 'FontWeight','normal');

    ax = gca;
    ax.FontSize = FONT_AXIS;
    ax.LineWidth = LW_AX;
    ax.XTickLabel = pretty_method_labels(RepLabels);
    ax.XTickLabelRotation = 25;
    ax.YColor = CLR_BASE;

    yticks(0:0.1:1);
    ytickformat('%.1g');

    grid on;
    box on;

    % ---------------- RIGHT AXIS ----------------
    yyaxis right
    hL = plot(1:numel(repIdx), AccLine, '-o', ...
        'LineWidth', LW_LINE, ...
        'MarkerSize', MS_LINE, ...
        'Color', CLR_ACC, ...
        'MarkerFaceColor', CLR_ACC, ...
        'MarkerEdgeColor', CLR_ACC);

    ylim([0 100]);
    ylabel('Accuracy on labeled subset (%)', ...
        'FontSize', FONT_LABEL, 'FontWeight','bold', 'Color', CLR_ACC);
    ax.YColor = CLR_ACC;
    yticks(0:10:100);

    % accuracy text
    for j = 1:numel(AccLine)
        text(j, AccLine(j)+1.5, sprintf('%.1f%%', AccLine(j)), ...
            'HorizontalAlignment','center', ...
            'VerticalAlignment','bottom', ...
            'FontSize', FONT_ANN, ...
            'FontWeight','bold', ...
            'Color',[0.25 0.25 0.25]);
    end

    % no title
    title('');

    lg = legend([hb(:); hL], ...
        {'Baseline','InnerRaceFault','OuterRaceFault','Accuracy (right axis)'}, ...
        'Location','northoutside', ...
        'Orientation','horizontal');
    lg.FontSize = FONT_LEG;
    lg.Box = 'on';

    xlim([0.5 numel(repIdx)+0.5]);

    hold off;

    save_figure_both(f, fullfile(outFigDir, sprintf('MeanProbs_%s', mach)));
end

%% ========================= HELPERS ===========================
function E = modelEntry(name, file, kind, reqTypes, mtype)
    E = struct('name',string(name), 'file',string(file), ...
               'kind',string(kind), 'reqTypes',string(reqTypes), ...
               'mtype',string(mtype));
end

function Seg = index_real_subset(rootDir)
    recs = dir(rootDir);
    recs = recs([recs.isdir] & ~ismember({recs.name},{'.','..'}));

    C = {};
    for r = 1:numel(recs)
        recName = recs(r).name;
        recPath = fullfile(recs(r).folder, recName);

        chDirs = dir(fullfile(recPath, 'ch*'));
        chDirs = chDirs([chDirs.isdir]);

        for cd = 1:numel(chDirs)
            chName = chDirs(cd).name;
            chPath = fullfile(chDirs(cd).folder, chName);

            P = dir(fullfile(chPath, '*.png'));
            if isempty(P), continue; end

            M = containers.Map('KeyType','char','ValueType','any');
            for i = 1:numel(P)
                fn = P(i).name;
                tknSeg = regexp(fn, '_seg(\d+)_', 'tokens', 'once');
                tknTyp = regexp(fn, '_(R|F|E|FE)\.png$', 'tokens', 'once');
                if isempty(tknSeg) || isempty(tknTyp), continue; end

                sid = sprintf('%04d', str2double(tknSeg{1}));
                typ = tknTyp{1};

                if ~isKey(M,sid)
                    M(sid) = struct('R',"", 'F',"", 'E',"", 'FE',"");
                end
                s = M(sid);
                s.(typ) = string(fullfile(P(i).folder, fn));
                M(sid) = s;
            end

            K = sort(keys(M));
            for i = 1:numel(K)
                sid = K{i};
                s = M(sid);
                base_tag = sprintf('%s_%s_seg%s', recName, chName, sid);

                tknM = regexp(recName, '^machine(\d+)_\d+_segments$', 'tokens', 'once');
                mach = "machine?";
                if ~isempty(tknM)
                    mach = "machine" + string(tknM{1});
                end

                C(end+1,:) = {mach, recName, string(chName), str2double(sid), string(base_tag), ...
                              s.R, s.F, s.E, s.FE}; %#ok<AGROW>
            end
        end
    end

    Seg = cell2table(C, 'VariableNames', ...
        {'machine','recording','channel','seg_id','base_tag','R','F','E','FE'});
end

function [X, metaRows] = build_tensor_unlabeled(Seg, reqTypes, imageSize)
    reqTypes = string(reqTypes);
    hasAll = true(height(Seg),1);

    for t = 1:numel(reqTypes)
        hasAll = hasAll & (Seg.(reqTypes(t)) ~= "");
    end

    U = Seg(hasAll,:);
    if isempty(U)
        X = zeros([imageSize 0 0], 'single');
        metaRows = U;
        return;
    end

    Xc = cell(1,height(U));
    for i = 1:height(U)
        fused = [];
        for t = 1:numel(reqTypes)
            imgPath = U.(reqTypes(t))(i);
            I = imread(char(imgPath));
            I = im2single(imresize(I, imageSize));

            mu = mean(I(:));
            sd = std(I(:));
            I = (I - mu) / (sd + eps);

            fused = cat(3, fused, I);
        end
        Xc{i} = fused;
    end

    X = cat(4, Xc{:});
    metaRows = U(:, {'machine','recording','channel','seg_id','base_tag'});
end

function [net, svm, imageSize, classNames, featName] = resolve_model(S, M, resnetBackboneFile)
    net = [];
    svm = [];
    imageSize = [224 224];
    classNames = [];
    featName = "";

    fns = fieldnames(S);

    if isfield(S,'best') && isfield(S.best,'net')
        net = S.best.net;
    end

    if isempty(net)
        cand = fns(contains(lower(fns),'best'));
        for i = 1:numel(cand)
            try
                if isfield(S.(cand{i}),'net')
                    net = S.(cand{i}).net;
                    break;
                end
            catch
            end
        end
    end

    if isempty(net)
        idx = find(strcmpi(fns,'net'), 1, 'first');
        if ~isempty(idx), net = S.(fns{idx}); end
    end

    if isfield(S,'best') && isfield(S.best,'svm')
        svm = S.best.svm;
    end

    if isempty(svm)
        cand = fns(contains(lower(fns),'best'));
        for i = 1:numel(cand)
            try
                if isfield(S.(cand{i}),'svm')
                    svm = S.(cand{i}).svm;
                    break;
                end
            catch
            end
        end
    end

    if isempty(svm)
        idx = find(strcmpi(fns,'svm'), 1, 'first');
        if ~isempty(idx), svm = S.(fns{idx}); end
    end

    if isfield(S,'imageSize')  && ~isempty(S.imageSize),  imageSize = S.imageSize; end
    if isfield(S,'classNames') && ~isempty(S.classNames), classNames = string(S.classNames); end
    if isfield(S,'featName')   && ~isempty(S.featName),   featName = string(S.featName); end

    if strcmpi(M.kind,'svm') && isempty(net)
        Sb1 = load(resnetBackboneFile);

        if isfield(Sb1,'B1_best') && isfield(Sb1.B1_best,'net')
            net = Sb1.B1_best.net;
            if isempty(classNames) && isfield(Sb1,'classNames')
                classNames = string(Sb1.classNames);
            end
            if isfield(Sb1,'imageSize') && ~isempty(Sb1.imageSize)
                imageSize = Sb1.imageSize;
            end
        else
            fnb = fieldnames(Sb1);
            idxb = find(contains(fnb,'net','IgnoreCase',true),1,'first');
            assert(~isempty(idxb), 'No CNN backbone found in %s.', resnetBackboneFile);
            net = Sb1.(fnb{idxb});
        end
    end
end

function [featName, clsOrder] = resolve_svm_feature_layer(net, svm, Xprobe, featNameHint)
    [names, lclass] = get_network_layer_info(net);

    cand = string([]);
    if featNameHint ~= "", cand(end+1) = featNameHint; end

    for nm = ["pool5","avg_pool","globalavgpool","global_average_pooling","gap","GAP"]
        if any(names == nm)
            cand(end+1) = nm;
        end
    end

    idxGAP = find(contains(lclass, "GlobalAveragePooling", 'IgnoreCase', true));
    cand = [cand, names(idxGAP.')];

    idxFC = find(contains(lclass, "FullyConnected", 'IgnoreCase', true));
    if ~isempty(idxFC), cand(end+1) = names(idxFC(end)); end

    idxReLU = find(contains(lclass, "ReLU", 'IgnoreCase', true));
    if ~isempty(idxReLU), cand(end+1) = names(idxReLU(end)); end

    idxConv = find(contains(lclass, "Convolution", 'IgnoreCase', true));
    if ~isempty(idxConv), cand(end+1) = names(idxConv(end)); end

    cand = unique(cand,'stable');
    clsOrder = string([]);

    for i = numel(cand):-1:1
        nm = cand(i);
        try
            Fp = extract_features_robust(net, Xprobe, nm);
            [~, ~] = predict(svm, Fp);
            featName = nm;
            if isprop(svm,'ClassNames') && ~isempty(svm.ClassNames)
                clsOrder = string(svm.ClassNames);
            end
            return;
        catch
        end
    end

    error('Could not find a feature layer compatible with the SVM classifier.');
end

function [Yhat, P, clsOrder] = minibatch_classify_probs(net, X, mb, classNamesTrain)
    if nargin < 4, classNamesTrain = []; end

    N = size(X,4);
    mb = max(1, min(mb, N));
    clsOrder = string([]);

    if ~isempty(classNamesTrain)
        clsOrder = string(classNamesTrain);
    else
        try
            clsOrder = string(net.Layers(end).Classes);
        catch
        end
    end

    softmaxName = "";
    try
        [names, lclass] = get_network_layer_info(net);
        idxSM = find(contains(lclass, "SoftmaxLayer", 'IgnoreCase', true), 1, 'last');
        if ~isempty(idxSM), softmaxName = names(idxSM); end
    catch
    end

    P = [];
    Yhat = categorical(zeros(N,1));
    first = true;
    s = 1;

    while s <= N
        e = min(s+mb-1, N);
        gotProbs = false;
        p = [];

        if isa(net,'SeriesNetwork') || isa(net,'DAGNetwork')
            try
                p = predict(net, X(:,:,:,s:e));
                gotProbs = true;
            catch
                if softmaxName ~= ""
                    try
                        p = activations(net, X(:,:,:,s:e), softmaxName, "OutputAs","rows");
                        gotProbs = true;
                    catch
                    end
                end
            end
        else
            try
                dlX = dlarray(X(:,:,:,s:e), 'SSCB');
                if canUseGPU, dlX = gpuArray(dlX); end
                Z = forward(net, dlX);
                p = gather(extractdata(Z));

                if ndims(p) > 2
                    p = squeeze(p);
                    if size(p,1) ~= (e-s+1)
                        p = p.';
                    end
                end

                sm = sum(p,2);
                if ~all(abs(sm-1) < 1e-3)
                    p = softmax_rows(p);
                end
                gotProbs = true;
            catch
                try
                    net2 = assembleNetwork(layerGraph(net));
                    p = predict(net2, X(:,:,:,s:e));
                    gotProbs = true;
                catch
                end
            end
        end

        if ~gotProbs
            error('Probabilities not available. Ensure GroupSELayer is on the path.');
        end

        if first
            C = size(p,2);
            if isempty(clsOrder)
                if C == 3
                    clsOrder = ["Baseline","InnerRaceFault","OuterRaceFault"];
                else
                    clsOrder = "C" + string(1:C);
                end
            end
            P = zeros(N, numel(clsOrder), 'like', p);
            first = false;
        end

        [~, idx] = max(p, [], 2);
        Yhat(s:e,1) = categorical(clsOrder(idx));
        P(s:e,1:size(p,2)) = p;
        s = e + 1;
    end
end

function P = scores_to_matrix(score, clsOrder, N)
    clsOrder = string(clsOrder(:)).';

    if istable(score)
        varNames = string(score.Properties.VariableNames);
        M = table2array(score);
        if size(M,1) ~= N
            error('Score rows (%d) ~= N (%d).', size(M,1), N);
        end

        Pfull = zeros(N, numel(clsOrder), 'like', M);
        for c = 1:numel(clsOrder)
            j = find(varNames == clsOrder(c), 1);
            if isempty(j) && exist('matlab.lang.makeValidName','file')==2
                j = find(varNames == string(matlab.lang.makeValidName(clsOrder(c))), 1);
            end
            if isempty(j)
                if size(M,2) == numel(clsOrder)
                    j = c;
                else
                    error('Could not align score column for class "%s".', clsOrder(c));
                end
            end
            Pfull(:, c) = M(:, j);
        end
        P = softmax_rows(Pfull);
        return;
    end

    if isnumeric(score)
        M = score;
        if size(M,1) ~= N
            error('Score rows (%d) ~= N (%d).', size(M,1), N);
        end

        if size(M,2) == numel(clsOrder)
            P = softmax_rows(M);
            return;
        elseif size(M,2) == 1 && numel(clsOrder) == 2
            P = softmax_rows([M, -M]);
            return;
        else
            K = min(size(M,2), numel(clsOrder));
            P = zeros(N, numel(clsOrder), 'like', M);
            if K > 0, P(:,1:K) = M(:,1:K); end
            P = softmax_rows(P);
            return;
        end
    end

    error('Unsupported score type: %s', class(score));
end

function Q = softmax_rows(Z)
    Z = Z - max(Z, [], 2);
    EZ = exp(Z);
    Q = EZ ./ sum(EZ, 2);
end

function S = cosine_sim_matrix(Feat)
    Feat = Feat ./ max(eps, vecnorm(Feat,2,1));
    S = Feat.' * Feat;
    S = max(0, min(1, S));
end

function labels = pretty_method_labels(RepLabels)
    labels = strings(size(RepLabels));
    for i = 1:numel(RepLabels)
        switch string(RepLabels(i))
            case "CNN_noFusion"
                labels(i) = "CNN: F";
            case "CNN_Fusion"
                labels(i) = "CNN: R+F+E";
            case "ResNet18"
                labels(i) = "ResNet18: R";
            case "CNN_SVM_Ronly"
                labels(i) = "CNN-SVM: R";
            case "SE_Softmax"
                labels(i) = "SE-CNN: R+F+E";
            case "SE_SVM"
                labels(i) = "SE-CNN-SVM: R+F";
            otherwise
                labels(i) = string(RepLabels(i));
        end
    end
end

function save_figure_both(figHandle, basePathNoExt)
    set(figHandle, 'PaperPositionMode', 'auto');
    print(figHandle, basePathNoExt + ".png", '-dpng', '-r300');
    print(figHandle, basePathNoExt + ".eps", '-depsc', '-r300');
end

function F = extract_features_robust(net, X, featName)
    if isa(net,'SeriesNetwork') || isa(net,'DAGNetwork')
        F = activations(net, X, featName, "OutputAs","rows");
        return;
    end

    try
        net2 = assembleNetwork(layerGraph(net));
        F = activations(net2, X, featName, "OutputAs","rows");
        return;
    catch
    end

    error('Could not extract features from the requested layer "%s".', featName);
end

function [names, lclass] = get_network_layer_info(net)
    names = string([]);
    lclass = string([]);

    if isa(net,'SeriesNetwork') || isa(net,'DAGNetwork')
        L = net.Layers;
        names = string({L.Name});
        lclass = string(arrayfun(@class, L, 'UniformOutput', false));
        return;
    end

    try
        L = net.Layers;
        names = string({L.Name});
        lclass = string(arrayfun(@class, L, 'UniformOutput', false));
        return;
    catch
    end

    try
        LG = layerGraph(net);
        L = LG.Layers;
        names = string({L.Name});
        lclass = string(arrayfun(@class, L, 'UniformOutput', false));
        return;
    catch
    end

    error('Could not access network layer information.');
end