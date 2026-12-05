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
    addParameter(p, 'runLOO', false, @islogical);
    parse(p, varargin{:});
    nHidden = p.Results.nHidden;
    nEpochs = p.Results.nEpochs;
    lr = p.Results.lr;
    seed = p.Results.seed;
    runLOO = p.Results.runLOO;

    pr = profileData(profile);
    inpCols = profileColumns(pr.extrapolation.nnInputs);
    outCols = profileColumns(pr.extrapolation.nnOutputs);

    X = tableToMatrix(database, inpCols, pr);
    T = tableToMatrix(database, outCols, pr);
    m = size(X, 1);
    if m < pr.extrapolation.nnMinRows
        error('trainNNFromProfile:TooFewRows', ...
            'Для обучения НН нужно не менее %d строк, в БД %d.', ...
            pr.extrapolation.nnMinRows, m);
    end

  % --- Leave-one-out: оценка качества ---
    looPred = nan(m, size(T, 2));
    predictionKind = 'in_sample';
    if runLOO && m <= 120
        predictionKind = 'loo';
        for i = 1:m
            idx = true(m, 1);
            idx(i) = false;
            neti = trainMLP(X(idx, :), T(idx, :), nHidden, nEpochs, lr, seed);
            looPred(i, :) = predictMLP(neti, X(i, :));
        end
    elseif runLOO
        predictionKind = 'kfold';
        % На очень больших БД LOO слишком долгий — 10-fold как приближение
        warning('trainNNFromProfile:ApproxCV', ...
            'БД > 120 строк — диагностика по 10-fold вместо LOO.');
        looPred = kfoldPredict(X, T, nHidden, nEpochs, lr, seed, 10);
    end

    net = trainMLP(X, T, nHidden, nEpochs, lr, seed);
    if ~runLOO
        % Для smoke/быстрых тестов — in-sample прогноз финальной сети.
        looPred = predictMLP(net, X);
        predictionKind = 'in_sample';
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
    diagnostics.predictionKind = predictionKind;

    result = struct('net', net, 'diagnostics', diagnostics);
end

function d = profileData(profile)
    if isa(profile, 'nrtkk.MachineProfile')
        d = profile.data;
    elseif isstruct(profile) && isfield(profile, 'data')
        d = profile.data;
    elseif isstruct(profile)
        d = profile;
    else
        error('trainNNFromProfile:BadProfile', 'Некорректный объект профиля.');
    end
end

function cols = profileColumns(raw)
    if isstring(raw)
        cols = reshape(string(raw), 1, []);
        return;
    end
    if ischar(raw)
        cols = string(raw);
        return;
    end
    if iscell(raw)
        cols = string(raw);
        return;
    end
    if isstruct(raw)
        if isfield(raw, 'column')
            cols = string({raw.column});
        else
            error('trainNNFromProfile:BadNNCols', 'Неизвестный формат столбцов НН в профиле.');
        end
        return;
    end
    cols = string(raw);
end

function M = tableToMatrix(database, cols, profile)
    m = height(database);
    M = nan(m, numel(cols));
    strategy = profile.extrapolation.imputeStrategy;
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
    % Веса: W1 [nIn×nHidden], W2 [nHidden×nOut] — без путаницы с транспонированием.
    Xtr = double(Xtr);
    Ttr = double(Ttr);
    if isvector(Ttr)
        Ttr = Ttr(:);
    end
    h = double(h(1));
    m = size(Xtr, 1);
  nIn = size(Xtr, 2);
    nOut = size(Ttr, 2);
    if m < 2
        error('trainMLP:TooFewRows', 'Для обучения нужно не менее 2 строк.');
    end
    if nIn < 1 || nOut < 1
        error('trainMLP:BadShape', 'Пустые входы или выходы (nIn=%d, nOut=%d).', nIn, nOut);
    end

    net.xMu = mean(Xtr, 1);
    net.xSig = std(Xtr, 0, 1);
    net.xSig(net.xSig == 0) = 1;
    net.tMu = mean(Ttr, 1);
    net.tSig = std(Ttr, 0, 1);
    net.tSig(net.tSig == 0) = 1;
    Xn = (Xtr - net.xMu) ./ net.xSig;
    Tn = (Ttr - net.tMu) ./ net.tSig;

    rng(seed);
    W1 = randn(nIn, h) * sqrt(2 / nIn);
    b1 = zeros(1, h);
    W2 = randn(h, nOut) * sqrt(2 / h);
    b2 = zeros(1, nOut);

    for e = 1:epochs
        Z1 = Xn * W1 + repmat(b1, m, 1);
        A1 = max(Z1, 0);
        Yn = A1 * W2 + repmat(b2, m, 1);
        dY = 2 * (Yn - Tn) / m;
        dW2 = A1' * dY;
        db2 = sum(dY, 1);
        dZ1 = (dY * W2') .* (Z1 > 0);
        dW1 = Xn' * dZ1;
        db1 = sum(dZ1, 1);
        W2 = W2 - lr * dW2;
        b2 = b2 - lr * db2;
        W1 = W1 - lr * dW1;
        b1 = b1 - lr * db1;
    end
    net.W1 = W1;
    net.b1 = b1;
    net.W2 = W2;
    net.b2 = b2;
    net.layout = 'standard_v2';
end

function Y = predictMLP(net, X)
    X = double(X);
    if size(X, 1) == 1 && size(X, 2) > 1 && isvector(X)
        X = X(:)';
    end
    Xn = (X - net.xMu) ./ net.xSig;
    if isfield(net, 'layout') && strcmp(net.layout, 'standard_v2')
        A1 = max(Xn * net.W1 + repmat(net.b1, size(Xn, 1), 1), 0);
        Yn = A1 * net.W2 + repmat(net.b2, size(Xn, 1), 1);
    else
        % Совместимость со старым форматом (W1: h×nIn, W2: nOut×h)
        A1 = max(Xn * net.W1' + net.b1', 0);
        Yn = A1 * net.W2' + net.b2';
    end
    Y = Yn .* net.tSig + net.tMu;
end