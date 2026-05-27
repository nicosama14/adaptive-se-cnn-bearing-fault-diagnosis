classdef GroupSELayer < nnet.layer.Layer
    % Group-wise Squeeze-Excitation with softmax over groups (R/F/E/FE)
    % - GroupSizes: e.g., [3 3 3 3] for RGB blocks per type
    % - Reduction : small MLP reduction ratio (e.g., 4)
    %
    % Notes:
    %  - Works with trainNetwork (predict + backward implemented).
    %  - dLdX includes the direct path grad (elementwise scaling). The gate
    %    learnables (W1,b1,W2,b2) receive full gradients via the pooled path.

    properties
        GroupSizes (1,:) double {mustBeInteger,mustBePositive}
        Reduction (1,1)  double {mustBeInteger,mustBePositive} = 4
    end

    properties (Learnable)
        W1  % [d x G]
        b1  % [d x 1]
        W2  % [G x d]
        b2  % [G x 1]
    end

    methods
        function layer = GroupSELayer(groupSizes, reduction, name)
            if nargin < 2, reduction = 4; end
            if nargin < 3, name = "group_se"; end
            layer.Name       = char(name);
            layer.GroupSizes = groupSizes;
            layer.Reduction  = reduction;

            G = numel(groupSizes);
            d = max(1, floor(G / reduction));
            layer.W1 = randn(d, G, 'single') * 0.01;
            layer.b1 = zeros(d, 1, 'single');
            layer.W2 = randn(G, d, 'single') * 0.01;
            layer.b2 = zeros(G, 1, 'single');
        end

        function Z = predict(layer, X)
            % X: [H W C N] (numeric or dlarray)
            [H, W, C, N] = size(X);
            assert(sum(layer.GroupSizes) == C, 'GroupSE: C=%d != sum(GroupSizes)=%d', C, sum(layer.GroupSizes));

            % --- Global average per channel -> [C N]
            chMean = squeeze(mean(mean(X,1),2));   % [C N]

            % --- Average to group descriptor -> [G N]
            G = numel(layer.GroupSizes);
            gdesc = zeros(G, N, 'like', chMean);
            c0 = 0;
            for g = 1:G
                idx = (c0+1):(c0+layer.GroupSizes(g));
                gdesc(g,:) = mean(chMean(idx,:), 1);
                c0 = c0 + layer.GroupSizes(g);
            end

            % --- Tiny MLP over groups -> softmax weights Wg: [G N]
            U  = layer.W1 * gdesc + layer.b1;   % [d N]
            U  = max(U, 0);                     % ReLU
            A  = layer.W2 * U + layer.b2;       % [G N]
            A  = A - max(A,[],1);               % stability
            Wg = exp(A) ./ sum(exp(A),1);       % [G N], sum_g Wg = 1

            % --- Expand to per-channel weights Wc: [C N]
            Wc = zeros(C, N, 'like', X);
            c0 = 0;
            for g = 1:G
                idx = (c0+1):(c0+layer.GroupSizes(g));
                Wc(idx,:) = repmat(Wg(g,:), layer.GroupSizes(g), 1);
                c0 = c0 + layer.GroupSizes(g);
            end

            % --- Apply to X (broadcast over H,W)
            Z = X .* reshape(Wc, [1 1 C N]);
        end

        function [dLdX, dLdW1, dLdb1, dLdW2, dLdb2] = backward(layer, X, Z, dLdZ, ~)
            % X:    [H W C N]
            % Z:    [H W C N] (unused; recompute weights)
            % dLdZ: [H W C N]
            [H, W, C, N] = size(X);
            G = numel(layer.GroupSizes);
            assert(sum(layer.GroupSizes) == C, 'GroupSE: C mismatch in backward');

            % --- Recompute forward intermediates (weights)
            chMean = squeeze(mean(mean(X,1),2));        % [C N]
            gdesc  = zeros(G, N, 'like', chMean);
            c0 = 0;
            for g = 1:G
                idx = (c0+1):(c0+layer.GroupSizes(g));
                gdesc(g,:) = mean(chMean(idx,:), 1);
                c0 = c0 + layer.GroupSizes(g);
            end

            Upre = layer.W1 * gdesc + layer.b1;         % [d N]
            Umask = single(Upre > 0);                   % ReLU mask
            U = Upre .* Umask;                          % [d N]

            A  = layer.W2 * U + layer.b2;               % [G N]
            A  = A - max(A,[],1);
            Wg = exp(A) ./ sum(exp(A),1);               % [G N]

            % Expand to per-channel Wc: [C N]
            Wc = zeros(C, N, 'like', X);
            c0 = 0;
            for g = 1:G
                idx = (c0+1):(c0+layer.GroupSizes(g));
                Wc(idx,:) = repmat(Wg(g,:), layer.GroupSizes(g), 1);
                c0 = c0 + layer.GroupSizes(g);
            end
            Wc4 = reshape(Wc, [1 1 C N]);

            % --- Gradients wrt inputs (direct path only): dLdX = dLdZ .* Wc
            dLdX = dLdZ .* Wc4;

            % --- Gradients wrt Wc from elementwise product: sum over H,W of dLdZ .* X
            dLdWc = squeeze(sum(sum(dLdZ .* X, 1), 2));   % [C N]

            % --- Accumulate to group weights dLdWg
            dLdWg = zeros(G, N, 'like', X);
            c0 = 0;
            for g = 1:G
                idx = (c0+1):(c0+layer.GroupSizes(g));
                dLdWg(g,:) = sum(dLdWc(idx,:), 1);        % scalar per group per sample
                c0 = c0 + layer.GroupSizes(g);
            end

            % --- Backprop through softmax: dLdA = J_softmax^T * dLdWg
            % For each column n: dLdA(:,n) = Wg(:,n) .* (dLdWg(:,n) - sum(Wg(:,n).*dLdWg(:,n)))
            s = sum(Wg .* dLdWg, 1);                      % [1 N]
            dLdA = Wg .* (dLdWg - repmat(s, G, 1));       % [G N]

            % --- Backprop through linear layers
            dLdW2 = dLdA * U';                             % [G d]
            dLdb2 = sum(dLdA, 2);                          % [G 1]

            dLdU  = (layer.W2') * dLdA;                    % [d N]
            dLdUpre = dLdU .* Umask;                       % ReLU back

            dLdW1 = dLdUpre * gdesc';                      % [d G]
            dLdb1 = sum(dLdUpre, 2);                       % [d 1]

            % (Optional) Gradients to X via the pooled/gate path are omitted for simplicity.
            % This still trains the gate parameters and scales upstream gradients by Wc.
        end
    end
end
