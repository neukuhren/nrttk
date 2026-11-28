function res = applySensorCorrections(res, csvPath)
% applySensorCorrections — коррекция cycle_time_s / autonomy_h по CSV датчиков.
% В CSV ожидаются заголовки столбцов; используется медиана по каждому полю.

    if ~isfile(csvPath)
        error('NRTKK:Sensors', 'Не найден файл датчиков: %s', csvPath);
    end

    opts = detectImportOptions(csvPath, 'Delimiter', ',');
    opts.VariableNamingRule = 'preserve';
    tbl = readtable(csvPath, opts);

    nm = res.newMachine;
    an = res.analog;
    imp = res.improvementPercent;
    corrCols = {'cycle_time_s', 'autonomy_h'};

    for i = 1:numel(corrCols)
        col = corrCols{i};
        if ~ismember(col, tbl.Properties.VariableNames)
            continue;
        end
        vals = nrtkk.NRTKKDesignSystem.toNumeric(tbl.(col));
        vals = vals(~isnan(vals));
        if isempty(vals)
            continue;
        end
        nm.(col) = median(vals, 'omitnan');
        higher = ~strcmp(col, 'cycle_time_s');
        a = nrtkk.LinearExtrapolator.getField(an, col);
        imp.(col) = nrtkk.DesignResult.computeImprovement(a, nm.(col), higher);
    end

    res.newMachine = nm;
    res.improvementPercent = imp;
end