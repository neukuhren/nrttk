function fig = plotNewVsAnalog(designResult, profile, varargin)
% plotNewVsAnalog — рис. 32–34: столбчатый график compareMetrics (аналог vs новое ТС).
%
% varargin: 'Parent', figure; 'Show', logical (default true).

    p = inputParser;
    addParameter(p, 'Parent', [], @(x) isempty(x) || isgraphics(x));
    addParameter(p, 'Show', true, @islogical);
    parse(p, varargin{:});

    metrics = profile.data.compareMetrics;
    n = numel(metrics);
    labels = strings(n, 1);
    aVals = zeros(n, 1);
    nVals = zeros(n, 1);
    for i = 1:n
        col = metrics(i).column;
        labels(i) = string(metrics(i).labelRu);
        aVals(i) = nrtkk.LinearExtrapolator.getField(designResult.analog, col);
        nVals(i) = nrtkk.LinearExtrapolator.getField(designResult.newMachine, col);
        if isnan(aVals(i))
            aVals(i) = 0;
        end
        if isnan(nVals(i))
            nVals(i) = 0;
        end
    end

    if isempty(p.Results.Parent)
        titleStr = profile.data.plotLabels.compareTitleRu;
        fig = figure('Name', titleStr, 'Color', 'w', 'NumberTitle', 'off');
    else
        fig = p.Results.Parent;
        clf(fig);
    end

    ax = axes(fig);
    x = 1:n;
    w = 0.36;
    bar(ax, x - w / 2, aVals, w, 'FaceColor', [0.55 0.55 0.6], 'DisplayName', 'Аналог');
    hold(ax, 'on');
    bar(ax, x + w / 2, nVals, w, 'FaceColor', [0.2 0.55 0.35], 'DisplayName', 'Новое ТС');
    hold(ax, 'off');
    set(ax, 'XTick', x, 'XTickLabel', cellstr(labels), 'XTickLabelRotation', 25);
    ylabel(ax, 'Значение');
    title(ax, string(profile.data.plotLabels.compareTitleRu));
    legend(ax, 'Location', 'best');
    grid(ax, 'on');

    aName = string(designResult.analog.name);
    nName = string(designResult.newMachine.name);
    if strlength(aName) == 0 || ismissing(aName)
        aName = "аналог";
    end
    if strlength(nName) == 0 || ismissing(nName)
        nName = "НРТТК";
    end
    subtitle(ax, sprintf('%s → %s', char(aName), char(nName)));

    if p.Results.Show
        drawnow;
    end
end