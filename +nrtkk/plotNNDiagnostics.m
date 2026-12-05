function fig = plotNNDiagnostics(diagnostics, profile, varargin)
% plotNNDiagnostics — рис. 4.3: RMSE, scatter, горизонтальные бары (без GUI).
%
% diagnostics — поле result.diagnostics из trainNNFromProfile.
% varargin: 'Parent', figure handle; 'Show', logical (по умолчанию true).

    p = inputParser;
    addParameter(p, 'Parent', [], @(x) isempty(x) || isgraphics(x));
    addParameter(p, 'Show', true, @islogical);
    parse(p, varargin{:});

    kind = predictionKindChar(diagnostics);

    if isempty(p.Results.Parent)
        fig = figure('Name', profile.data.plotLabels.nnDiagnosticsTitleRu, ...
            'Color', 'w', 'NumberTitle', 'off');
    else
        fig = p.Results.Parent;
        clf(fig);
    end

    tl = tiledlayout(fig, 1, 3, 'Padding', 'compact', 'TileSpacing', 'compact');
    title(tl, string(profile.data.plotLabels.nnDiagnosticsTitleRu));
    subtitle(tl, predictionSubtitle(kind, diagnostics));

    outLbl = outputLabelsRu(profile, diagnostics.outputColumns);

    ax1 = nexttile(tl, 1);
    plotRmseBars(ax1, diagnostics, outLbl, kind);

    ax2 = nexttile(tl, 2);
    plotScatterActualPred(ax2, diagnostics, outLbl, kind);

    ax3 = nexttile(tl, 3);
    plotPerModelBars(ax3, diagnostics, kind);

    if p.Results.Show
        drawnow;
    end
end

function kind = predictionKindChar(diagnostics)
    if isfield(diagnostics, 'predictionKind') && ~isempty(diagnostics.predictionKind)
        kind = char(diagnostics.predictionKind);
    else
        kind = 'loo';
    end
end

function s = predictionSubtitle(kind, diagnostics)
    n = diagnostics.nRows;
    switch kind
        case 'in_sample'
            s = sprintf('In-sample: прогноз обученной сети на %d строках БД (без кросс-валидации).', n);
        case 'kfold'
            s = sprintf('10-fold кросс-валидация (БД %d строк, LOO не используется).', n);
        otherwise
            s = sprintf('Leave-one-out кросс-валидация по %d строкам БД.', n);
    end
end

function labels = outputLabelsRu(profile, cols)
    if isstring(cols)
        cols = cellstr(cols);
    end
    metrics = profile.data.compareMetrics;
    labels = cell(size(cols));
    for i = 1:numel(cols)
        key = cols{i};
        idx = find(strcmp({metrics.column}, key), 1);
        if ~isempty(idx)
            labels{i} = char(metrics(idx).labelRu);
        else
            labels{i} = key;
        end
    end
end

function plotRmseBars(ax, diagnostics, outLbl, kind)
    cols = diagnostics.outputColumns;
    nOut = numel(cols);
    x = 1:nOut;
    w = 0.35;
    bar(ax, x - w / 2, diagnostics.rmseNN, w, 'FaceColor', [0.2 0.45 0.75]);
    hold(ax, 'on');
    bar(ax, x + w / 2, diagnostics.rmseBase, w, 'FaceColor', [0.85 0.4 0.2]);
    hold(ax, 'off');
    set(ax, 'XTick', x, 'XTickLabel', outLbl, 'XTickLabelRotation', 20);
    ylabel(ax, 'RMSE');
    if strcmp(kind, 'in_sample')
        nnLeg = 'MLP (обучение)';
    elseif strcmp(kind, 'kfold')
        nnLeg = 'MLP (10-fold)';
    else
        nnLeg = 'MLP (LOO)';
    end
    legend(ax, {nnLeg, 'Наивная (среднее)'}, 'Location', 'best');
    title(ax, 'RMSE по выходам');
    grid(ax, 'on');
end

function plotScatterActualPred(ax, diagnostics, outLbl, kind)
    actual = diagnostics.actual;
    pred = diagnostics.looPredicted;
    hold(ax, 'on');
    cmap = lines(size(actual, 2));
    for j = 1:size(actual, 2)
        scatter(ax, actual(:, j), pred(:, j), 36, cmap(j, :), 'filled', ...
            'DisplayName', outLbl{j});
    end
    lims = [min([actual(:); pred(:)]), max([actual(:); pred(:)])];
    if lims(1) == lims(2)
        lims = lims + [-1, 1];
    end
    plot(ax, lims, lims, 'k--', 'HandleVisibility', 'off');
    hold(ax, 'off');
    xlabel(ax, 'Факт');
    if strcmp(kind, 'in_sample')
        ylabel(ax, 'Прогноз (обучение)');
        title(ax, 'In-sample (обучение)');
    else
        ylabel(ax, 'Прогноз (CV)');
        title(ax, 'Scatter: факт vs прогноз');
    end
    legend(ax, 'Location', 'best');
    grid(ax, 'on');
    axis(ax, 'equal');
    xlim(ax, lims);
    ylim(ax, lims);
end

function plotPerModelBars(ax, diagnostics, kind)
    err = diagnostics.looPredicted - diagnostics.actual;
    meanAbs = mean(abs(err), 2, 'omitnan');
    names = diagnostics.names;
    n = numel(meanAbs);
    if n > 25
        [meanAbs, ord] = sort(meanAbs, 'descend');
        meanAbs = meanAbs(1:25);
        names = names(ord(1:25));
        subtitle(ax, 'Топ-25 по |ошибке|');
    end
    barh(ax, meanAbs, 'FaceColor', [0.35 0.65 0.45]);
    set(ax, 'YTick', 1:numel(meanAbs), 'YTickLabel', names, 'YDir', 'reverse');
    if strcmp(kind, 'in_sample')
        xlabel(ax, 'Средняя |ошибка| (in-sample)');
    elseif strcmp(kind, 'kfold')
        xlabel(ax, 'Средняя |ошибка| (10-fold)');
    else
        xlabel(ax, 'Средняя |ошибка| LOO');
    end
    title(ax, 'Ошибка по моделям');
    grid(ax, 'on');
end