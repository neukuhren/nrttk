function labels = databaseColumnLabelsRu(profile, variableNames)
% databaseColumnLabelsRu — русские подписи столбцов БД/кандидатов для uitable.
%
% profile — MachineProfile; variableNames — cellstr/string (имена столбцов table).

    if nargin < 2 || isempty(variableNames)
        if isa(profile, 'nrtkk.MachineProfile')
            variableNames = profile.data.databaseRequiredColumns;
        else
            variableNames = {};
        end
    end
    if isstring(variableNames)
        variableNames = cellstr(variableNames);
    end

    map = buildLabelMap(profile);
    labels = cell(size(variableNames));
    for i = 1:numel(variableNames)
        key = char(variableNames{i});
        if isKey(map, key)
            labels{i} = map(key);
        else
            labels{i} = key;
        end
    end
end

function map = buildLabelMap(profile)
    map = containers.Map('KeyType', 'char', 'ValueType', 'char');
    map('row_id') = '№';
    map('name') = 'Наименование';
    map('source') = 'Источник';
    map('lift_height_mm') = 'Высота подъёма, мм';
    map('lift_speed_ms') = 'Скорость подъёма, м/с';
    map('power_kw') = 'Мощность, кВт';
    map('mast_height_mm') = 'Высота мачты, мм';
    map('fork_length_mm') = 'Длина вил, мм';
    map('body_length_mm') = 'Длина корпуса, мм';
    map('body_width_mm') = 'Ширина корпуса, мм';

    d = profileData(profile);
    if isfield(d, 'compareMetrics')
        for i = 1:numel(d.compareMetrics)
            col = char(d.compareMetrics(i).column);
            if ~isKey(map, col)
                map(col) = char(d.compareMetrics(i).labelRu);
            end
        end
    end
    if isfield(d, 'targetFields')
        for i = 1:numel(d.targetFields)
            col = char(d.targetFields(i).column);
            if strcmp(col, 'budget_mln_rub')
                lbl = sprintf('%s, %s', d.targetFields(i).labelRu, d.targetFields(i).unitRu);
            else
                lbl = sprintf('%s, %s', d.targetFields(i).labelRu, d.targetFields(i).unitRu);
            end
            if ~isKey(map, col)
                map(col) = lbl;
            end
        end
    end
    if isfield(d, 'databaseRequiredColumns')
        for i = 1:numel(d.databaseRequiredColumns)
            col = char(d.databaseRequiredColumns{i});
            if strcmp(col, 'cost_mln_rub') && ~isKey(map, col)
                map(col) = 'Стоимость, млн руб.';
            end
        end
    end
end

function d = profileData(profile)
    if isa(profile, 'nrtkk.MachineProfile')
        d = profile.data;
    elseif isstruct(profile) && isfield(profile, 'data')
        d = profile.data;
    else
        d = profile;
    end
end