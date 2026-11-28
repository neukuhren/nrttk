function fig = plotNNDiagnostics(diagnostics, profile, varargin)
% plotNNDiagnostics — рис. 4.3: RMSE, scatter, горизонтальные бары (без GUI).
%
% diagnostics — поле result.diagnostics из trainNNFromProfile.
% varargin: 'Parent', figure handle; 'Show', logical (по умолчанию true).

    p = inputParser;
    addParameter(p, 'Parent', [], @(x) isempty(x) || isgraphics(x));
    addParameter(p, 'Show', true, @islogical);
    parse(p, varargin{:});

    if isempty(p.Results.Parent)
        fig = figure('Name', profile.data.plotLabels.nnDiagnosticsTitleRu, ...
            'Color', 'w', 'NumberTitle', 'off');
    else
        fig = p.Results.Parent;
        clf(fig);
    end

    tl = tiledlayout(fig, 1, 3, 'Padding', 'compact', 'TileSpacing', 'compact');
    title(tl, string(profile.data.plotLabels.nnDiagnosticsTitleRu));

    ax1 = nexttile(tl, 1);
    plotRmseBars(ax1, diagnostics);

    ax2 = nexttile(tl, 2);
    plotScatterActualPred(ax2, diagnostics);

    ax3 = nexttile(tl, 3);
    plotPerModelBars(ax3, diagnostics);

    if p.Results.Show
        drawnow;
    end
end

function plotRmseBars(ax, diagnostics)
% plotRmseBars — сравнение RMSE сети и наивной модели по выходам.
    cols = diagnostics.outputColumns;
    nOut = numel(cols);
    x = 1:nOut;
    w = 0.35;
    bar(ax, x - w / 2, diagnostics.rmseNN, w, 'FaceColor', [0.2 0.45 0.75]);
    hold(ax, 'on');
    bar(ax, x + w / 2, diagnostics.rmseBase, w, 'FaceColor', [0.85 0.4 0.2]);
    hold(ax, 'off');
    set(ax, 'XTick', x, 'XTickLabel', cols, 'XTickLabelRotation', 20);
    ylabel(ax, 'RMSE');
    legend(ax, {'MLP (CV)', 'Наивная (среднее)'}, 'Location', 'best');
    title(ax, 'RMSE по выходам');
    grid(ax, 'on');
end

function plotScatterActualPred(ax, diagnostics)
% plotScatterActualPred — точки факт/прогноз (первая целевая переменная).
    actual = diagnostics.actual;
    pred = diagnostics.looPredicted;
  % Сводный scatter по всем выходам (цвет — номер выхода)
    hold(ax, 'on');
    cmap = lines(size(actual, 2));
    for j = 1:size(actual, 2)
        scatter(ax, actual(:, j), pred(:, j), 36, cmap(j, :), 'filled', ...
            'DisplayName', diagnostics.outputColumns{j});
    end
    lims = [min([actual(:); pred(:)]), max([actual(:); pred(:)])];
    if lims(1) == lims(2)
        lims = lims + [-1, 1];
    end
    plot(ax, lims, lims, 'k--', 'HandleVisibility', 'off');
    hold(ax, 'off');
    xlabel(ax, 'Факт');
    ylabel(ax, 'Прогноз (CV)');
    title(ax, 'Scatter: факт vs прогноз');
    legend(ax, 'Location', 'best');
    grid(ax, 'on');
    axis(ax, 'equal');
    xlim(ax, lims);
    ylim(ax, lims);
end

function plotPerModelBars(ax, diagnostics)
% plotPerModelBars — горизонтальные бары средней |ошибки| LOO по моделям.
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
    xlabel(ax, 'Средняя |ошибка| LOO');
    title(ax, 'Ошибка по моделям');
    grid(ax, 'on');
end