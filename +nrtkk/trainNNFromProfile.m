function result = trainNNFromProfile(database, profile, varargin)
% trainNNFromProfile — обучение MLP по столбцам nnInputs/nnOutputs из профиля.
%
% result.net — struct (xMu, xSig, tMu, tSig, W1, b1, W2, b2, inputCols, outputCols)
% result.diagnostics — LOO-RMSE, прогнозы для plotNNDiagnostics

    p = inputParser;
    addParameter(p, 'nHidden', 8, @isnumeric);
    addParameter(p, 'nEpochs', 3000, @isnumeric);
    addParameter(p, 'lr', 0.01, @isnumeric);
    addParameter(p, 'seed', 0, @isnumeric);
    addParameter(p, 'runLOO', true, @islogical);
    parse(p, varargin{:});
    nHidden = p.Results.nHidden;
    nEpochs = p.Results.nEpochs;
    lr = p.Results.lr;
    seed = p.Results.seed;
    runLOO = p.Results.runLOO;

    inpCols = string({profile.data.extrapolation.nnInputs{:}});
    outCols = string({profile.data.extrapolation.nnOutputs{:}});

    X = tableToMatrix(database, inpCols, profile);
    T = tableToMatrix(database, outCols, profile);
    m = size(X, 1);
    if m < profile.data.extrapolation.nnMinRows
        error('trainNNFromProfile:TooFewRows', ...
            'Для обучения НН нужно не менее %d строк, в БД %d.', ...
            profile.data.extrapolation.nnMinRows, m);
    end

  % --- Leave-one-out: оценка качества ---
    looPred = nan(m, size(T, 2));
    if runLOO && m <= 120
        for i = 1:m
            idx = true(m, 1);
            idx(i) = false;
            neti = trainMLP(X(idx, :), T(idx, :), nHidden, nEpochs, lr, seed);
            looPred(i, :) = predictMLP(neti, X(i, :));
        end
    elseif runLOO
        % На очень больших БД LOO слишком долгий — 10-fold как приближение
        warning('trainNNFromProfile:ApproxCV', ...
            'БД > 120 строк — диагностика по 10-fold вместо LOO.');
        looPred = kfoldPredict(X, T, nHidden, nEpochs, lr, seed, 10);
    end

    net = trainMLP(X, T, nHidden, nEpochs, lr, seed);
    if ~runLOO
        % Для smoke/быстрых тестов — in-sample прогноз финальной сети.
        looPred = predictMLP(net, X);
    end

    errs = looPred - T;
    rmseNN = sqrt(mean(errs .^ 2, 1, 'omitnan'));
    rmseBase = zeros(1, size(T, 2));
    for j = 1:size(T, 2)
        baseErrs = zeros(m, 1);
        for i = 1:m
            idx = true(m, 1);
            idx(i) = false;
            baseErrs(i) = mean(T(idx, j)) - T(i, j);
        end
        rmseBase(j) = sqrt(mean(baseErrs .^ 2));
    end
    net.inputCols = cellstr(inpCols);
    net.outputCols = cellstr(outCols);

    names = rowNames(database);

    diagnostics = struct();
    diagnostics.rmseNN = rmseNN;
    diagnostics.rmseBase = rmseBase;
    diagnostics.actual = T;
    diagnostics.looPredicted = looPred;
    diagnostics.outputColumns = cellstr(outCols);
    diagnostics.names = names;
    diagnostics.nRows = m;

    result = struct('net', net, 'diagnostics', diagnostics);
end

function M = tableToMatrix(database, cols, profile)
    m = height(database);
    M = nan(m, numel(cols));
    strategy = profile.data.extrapolation.imputeStrategy;
    for j = 1:numel(cols)
        col = cols(j);
        v = nrtkk.NRTKKDesignSystem.toNumeric(database.(col));
        if strcmp(strategy, 'median')
            med = median(v, 'omitnan');
            v(isnan(v)) = med;
        end
        M(:, j) = v;
    end
end

function names = rowNames(database)
    if ismember('name', database.Properties.VariableNames)
        raw = database.name;
        if iscell(raw)
            names = string(raw);
        else
            names = string(raw);
        end
    else
        names = "row_" + string((1:height(database))');
    end
end

function Ypred = kfoldPredict(X, T, nHidden, nEpochs, lr, seed, k)
    m = size(X, 1);
    Ypred = nan(size(T));
    perm = randperm(m);
    for f = 1:k
        testIdx = perm(((f - 1) * floor(m / k) + 1):min(f * floor(m / k), m));
        trainMask = true(m, 1);
        trainMask(testIdx) = false;
        netf = trainMLP(X(trainMask, :), T(trainMask, :), nHidden, nEpochs, lr, seed + f);
        for ii = 1:numel(testIdx)
            Ypred(testIdx(ii), :) = predictMLP(netf, X(testIdx(ii), :));
        end
    end
end

function net = trainMLP(Xtr, Ttr, h, epochs, lr, seed)
    % Стандартизация входов/выходов и обучение MLP (ReLU + MSE).
    net.xMu = mean(Xtr, 1);
    net.xSig = std(Xtr, 0, 1);
    net.xSig(net.xSig == 0) = 1;
    net.tMu = mean(Ttr, 1);
    net.tSig = std(Ttr, 0, 1);
    net.tSig(net.tSig == 0) = 1;
    Xn = (Xtr - net.xMu) ./ net.xSig;
    Tn = (Ttr - net.tMu) ./ net.tSig;

    rng(seed);
    n = size(Xn, 2);
    m = size(Xn, 1);
    W1 = randn(h, n) * sqrt(2 / n);
    b1 = zeros(h, 1);
    W2 = randn(size(Tn, 2), h) * sqrt(2 / h);
    b2 = zeros(size(Tn, 2), 1);

    for e = 1:epochs
        Z1 = Xn * W1' + b1';
        A1 = max(Z1, 0);
        Yn = A1 * W2' + b2;
        dY = 2 * (Yn - Tn) / m;
        dW2 = dY' * A1;
        db2 = sum(dY, 1)';
        dZ1 = (dY * W2) .* (Z1 > 0);
        dW1 = dZ1' * Xn;
        db1 = sum(dZ1, 1)';
        W2 = W2 - lr * dW2;
        b2 = b2 - lr * db2;
        W1 = W1 - lr * dW1;
        b1 = b1 - lr * db1;
    end
    net.W1 = W1;
    net.b1 = b1;
    net.W2 = W2;
    net.b2 = b2;
end

function Y = predictMLP(net, X)
    X = double(X);
    if size(X, 1) == 1 && size(X, 2) > 1 && isvector(X)
        X = X(:)';
    end
    Xn = (X - net.xMu) ./ net.xSig;
    A1 = max(Xn * net.W1' + net.b1', 0);
    Yn = A1 * net.W2' + net.b2;
    Y = Yn .* net.tSig + net.tMu;
end