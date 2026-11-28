function targets = parseGuiTargets(profile, values)
% parseGuiTargets — сбор struct целей из профиля и числовых полей GUI.
% values — struct с полями column из targetFields или cell {cap, aut, bud, cyc}.

    targets = profile.defaultTargets();
    tf = profile.data.targetFields;

    if iscell(values)
        if numel(values) ~= numel(tf)
            error('NRTKK:GuiTargets', 'Ожидается %d значений целей.', numel(tf));
        end
        for i = 1:numel(tf)
            col = tf(i).column;
            v = values{i};
            if ischar(v) || isstring(v)
                v = str2double(string(v));
            end
            if isnan(v)
                error('NRTKK:GuiTargets', 'Некорректное значение: %s', col);
            end
            targets.(col) = v;
        end
        return;
    end

    if ~isstruct(values)
        error('NRTKK:GuiTargets', 'values должны быть struct или cell.');
    end

    for i = 1:numel(tf)
        col = tf(i).column;
        if isfield(values, col)
            v = values.(col);
            if ischar(v) || isstring(v)
                v = str2double(string(v));
            end
            if isnan(v)
                error('NRTKK:GuiTargets', 'Некорректное значение: %s', col);
            end
            targets.(col) = v;
        end
    end
end