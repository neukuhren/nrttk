function fig = plotNewVsAnalog(designResult, profile, varargin)
% plotNewVsAnalog — рис. 32–34: compareMetrics (аналог vs новое ТС), своя шкала Y на метрику.
%
% varargin: 'Parent', figure; 'Show', logical (default true).

    p = inputParser;
    addParameter(p, 'Parent', [], @(x) isempty(x) || isgraphics(x));
    addParameter(p, 'Show', true, @islogical);
    parse(p, varargin{:});

    metrics = profile.data.compareMetrics;
    n = numel(metrics);

    if isempty(p.Results.Parent)
        titleStr = profile.data.plotLabels.compareTitleRu;
        fig = figure('Name', titleStr, 'Color', 'w', 'NumberTitle', 'off');
    else
        fig = p.Results.Parent;
        clf(fig);
    end

    if n <= 4
        nRows = 2;
        nCols = 2;
    elseif mod(n, 4) == 0
        nRows = n / 4;
        nCols = 4;
    else
        nRows = 4;
        nCols = 2;
    end

    tl = tiledlayout(fig, nRows, nCols, 'Padding', 'compact', 'TileSpacing', 'compact');
    title(tl, string(profile.data.plotLabels.compareTitleRu));

    aName = string(designResult.analog.name);
    nName = string(designResult.newMachine.name);
    if strlength(aName) == 0 || ismissing(aName)
        aName = "аналог";
    end
    if strlength(nName) == 0 || ismissing(nName)
        nName = "НРТТК";
    end
    subtitle(tl, sprintf('%s → %s', char(aName), char(nName)));

    for i = 1:n
        col = metrics(i).column;
        lbl = string(metrics(i).labelRu);
        aVal = nrtkk.LinearExtrapolator.getField(designResult.analog, col);
        nVal = nrtkk.LinearExtrapolator.getField(designResult.newMachine, col);
        if isnan(aVal)
            aVal = 0;
        end
        if isnan(nVal)
            nVal = 0;
        end

        ax = nexttile(tl, i);
        w = 0.36;
        bar(ax, 1 - w / 2, aVal, w, 'FaceColor', [0.55 0.55 0.6], 'DisplayName', 'Аналог');
        hold(ax, 'on');
        bar(ax, 1 + w / 2, nVal, w, 'FaceColor', [0.2 0.55 0.35], 'DisplayName', 'Новое ТС');
        hold(ax, 'off');
        set(ax, 'XTick', 1, 'XTickLabel', {''});
        ylabel(ax, char(lbl), 'FontSize', 8);
        title(ax, char(lbl), 'FontSize', 9);
        if i == 1
            legend(ax, 'Location', 'best', 'FontSize', 7);
        end
        grid(ax, 'on');
    end

    if p.Results.Show
        drawnow;
    end
end