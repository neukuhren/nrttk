function fig = plotCandidateMetrics(candidates, targets, profile, varargin)
% plotCandidateMetrics — рис. 4.2: метрики кандидатов vs целевые требования.
%
% candidates — table (топ кандидатов); targets — struct целей; profile — MachineProfile.
% varargin: 'Parent', figure; 'Show', logical (default true).

    p = inputParser;
    addParameter(p, 'Parent', [], @(x) isempty(x) || isgraphics(x));
    addParameter(p, 'Show', true, @islogical);
    parse(p, varargin{:});

    if isempty(candidates) || height(candidates) == 0
        error('NRTKK:PlotCandidates', 'Нет кандидатов для графика.');
    end

    tf = profile.data.targetFields;
    nCat = numel(tf);
    labels = strings(nCat, 1);
    for i = 1:nCat
        labels(i) = string(tf(i).labelRu);
    end

    nCand = height(candidates);
    X = zeros(nCand, nCat);
    for r = 1:nCand
        X(r, :) = rowPlotValues(candidates(r, :), tf, targets, false);
    end
    x0 = zeros(1, nCat);
    for i = 1:nCat
        x0(i) = rowPlotValues(struct(), tf, targets, true, i);
    end

    allRows = [X; x0];
    mins = min(allRows, [], 1);
    maxs = max(allRows, [], 1);
    denom = maxs - mins;
    denom(denom == 0) = 1;
    Xn = (X - mins) ./ denom;
    x0n = (x0 - mins) ./ denom;

    if isempty(p.Results.Parent)
        titleStr = profile.data.plotLabels.candidatesTitleRu;
        fig = figure('Name', titleStr, 'Color', 'w', 'NumberTitle', 'off');
    else
        fig = p.Results.Parent;
        clf(fig);
    end

    ax = axes(fig);
    cmap = lines(max(nCand, 1));
    names = candidateNames(candidates);
    for i = 1:nCand
        plot(ax, 1:nCat, Xn(i, :), '-o', 'LineWidth', 1.2, ...
            'Color', cmap(i, :), 'MarkerFaceColor', cmap(i, :), ...
            'DisplayName', char(names(i)));
    end
    plot(ax, 1:nCat, x0n, '--', 'Color', [0.85 0.1 0.1], 'LineWidth', 2, ...
        'DisplayName', 'Цель');
    hold(ax, 'off');
    set(ax, 'XTick', 1:nCat, 'XTickLabel', cellstr(labels), 'XTickLabelRotation', 15);
    xlabel(ax, 'Критерии (из профиля)');
    ylabel(ax, 'Нормированное значение (0 — худшее, 1 — лучшее)');
    title(ax, string(profile.data.plotLabels.candidatesTitleRu));
    legend(ax, 'Location', 'best');
    grid(ax, 'on');
    ylim(ax, [0 1.05]);

    if p.Results.Show
        drawnow;
    end
end

function vals = rowPlotValues(row, tf, targets, isTarget, onlyIdx)
    if nargin < 5
        onlyIdx = 0;
    end
    idxRange = 1:numel(tf);
    if onlyIdx > 0
        idxRange = onlyIdx;
    end
    vals = zeros(1, numel(idxRange));
    for j = 1:numel(idxRange)
        i = idxRange(j);
        col = tf(i).column;
        if isTarget
            raw = targetPlotScalar(col, targets);
        else
            raw = candidatePlotScalar(col, row);
        end
        if isnan(raw)
            raw = 0;
        end
        vals(j) = raw;
    end
end

function v = targetPlotScalar(col, targets)
    switch col
        case 'budget_mln_rub'
            v = 1 / (targets.budget_mln_rub + 1);
        case 'cycle_time_s'
            v = -targets.cycle_time_s;
        otherwise
            if isfield(targets, col)
                v = targets.(col);
            else
                v = nan;
            end
    end
end

function v = candidatePlotScalar(col, row)
    switch col
        case 'budget_mln_rub'
            if ismember('cost_mln_rub', row.Properties.VariableNames)
                c = nrtkk.NRTKKDesignSystem.toNumeric(row.cost_mln_rub);
                if isnumeric(c) && numel(c) > 0
                    c = c(1);
                end
                v = 1 / (c + 1);
            else
                v = nan;
            end
        case 'cycle_time_s'
            if ismember(col, row.Properties.VariableNames)
                c = nrtkk.NRTKKDesignSystem.toNumeric(row.(col));
                v = -c(1);
            else
                v = nan;
            end
        otherwise
            if ismember(col, row.Properties.VariableNames)
                c = nrtkk.NRTKKDesignSystem.toNumeric(row.(col));
                v = c(1);
            else
                v = nan;
            end
    end
end

function names = candidateNames(candidates)
    if ismember('name', candidates.Properties.VariableNames)
        names = string(candidates.name);
    else
        names = "Кандидат " + (1:height(candidates))';
    end
end